// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import Foundation

extension CronTab {
  /// The observed state of a ``CronTab``, mirrored from its owned CronJob.
  ///
  /// The controller is the only writer. It updates the status only when it differs from what
  /// the CronJob reports, which keeps a status write from triggering another one.
  struct CronTabStatus: Codable, Hashable, Sendable {
    /// The `metadata.generation` of the CronTab the controller last reconciled. When it
    /// trails `metadata.generation`, a newer spec has not been applied yet.
    var observedGeneration: Int64?

    /// How many jobs the owned CronJob is running right now. This counts jobs, not pods.
    var active: Int?

    /// When the owned CronJob last started a job, or `nil` if it has not fired yet.
    var lastScheduleTime: Date?
  }
}
