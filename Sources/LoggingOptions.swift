// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

public import ArgumentParser
public import Logging

/// The `--log-level` flag.
struct LoggingOptions: ParsableArguments {
  @Option(name: .customLong("log-level"), help: "trace, debug, info, notice, warning, error or critical.")
  var level = Logger.Level.info
}

// MARK: - ExpressibleByArgument

extension Logger.Level: @retroactive ExpressibleByArgument {}
