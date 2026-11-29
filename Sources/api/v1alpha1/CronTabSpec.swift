// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

extension CronTab {
  /// The desired state of a ``CronTab``.
  struct CronTabSpec: Codable, Hashable, Sendable {
    /// A standard five-field cron expression (minute, hour, day of month, month, day of
    /// week). It becomes the CronJob's `schedule` unchanged, so `*/5 * * * *` means every
    /// five minutes, while `* * * * */5` means every minute on Sundays and Fridays.
    var cronSpec: String

    /// The container image each job runs.
    var image: String

    /// How many pods run per scheduled job. Maps to the Job's `parallelism` and `completions`.
    var replicas: Int
  }
}
