// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import ArgumentParser
import Configuration
import Foundation
import Logging
import ServiceKitConfiguration
import ServiceLifecycle
import SwiftkubeClient
import UnixSignals

/// The `crontab` command: runs the CronTab controller until it receives SIGINT or SIGTERM.
///
/// The controller connects to the cluster the same way `kubectl` does. Inside a pod it uses
/// the pod's service account; outside a cluster it uses the current kubeconfig context.
@main
struct EntryPoint: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: VersionInfo.name,
    version: VersionInfo.version,
  )

  /// Optional path to a configuration file, layered under flags and environment variables.
  // @OptionGroup var configFile: ConfigFileOptions

  /// Log level and format.
  @OptionGroup var logging: LoggingOptions

  func run() async throws {
    let config = try await ConfigReader.service(
      named: VersionInfo.name,
      options: [logging],
      // configFile: configFile.filePath,
    )

    LoggingSystem.bootstrap(try .init(config: config.scoped(to: "log")))
    let logger = Logger(label: VersionInfo.name)
    logger.logStartup(name: VersionInfo.name, version: VersionInfo.version)

    let client = KubernetesClient()

    // SIGINT/SIGTERM trigger a graceful shutdown of the group, which cancels the watch
    // and lets `run()` return.
    let group = ServiceGroup(
      services: [CronTab.ReconcileService(client: client, logger: logger)],
      gracefulShutdownSignals: [.sigterm, .sigint],
      logger: logger,
    )

    // AsyncHTTPClient traps in deinit unless the client was shut down first,
    // so shut down on both the success and the error path.
    do {
      try await group.run()
    } catch {
      try? await client?.shutdown()
      throw error
    }

    try await client?.shutdown()
  }
}
