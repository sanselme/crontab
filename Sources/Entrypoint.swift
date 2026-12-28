// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import ArgumentParser
import Logging
import ServiceLifecycle
import SwiftkubeClient
import UnixSignals

/// The `crontab` command: runs the CronTab controller until it receives SIGINT or SIGTERM.
///
/// The controller connects to the cluster the same way `kubectl` does. Inside a pod it uses
/// the pod's service account; outside a cluster it uses the current kubeconfig context.
@main
struct EntryPoint: AsyncParsableCommand {
  static let configuration = CommandConfiguration(commandName: "crontab", version: "dev")

  /// Log level.
  @OptionGroup var logging: LoggingOptions

  func run() async throws {
    var logger = Logger(label: "crontab")
    logger.logLevel = logging.level
    logger.info("Starting", metadata: ["version": "\(Self.configuration.version)"])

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
