// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel

@testable import crontab

extension CronTab {
  /// A CronTab as the API server would hand it to the controller; pass `nil` to leave out a
  /// field the server assigns (`name`, `uid`).
  static func fixture(
    name: String? = "new-cron",
    namespace: String? = "default",
    uid: String? = "uid-1234",
    generation: Int64? = 2,
    spec: CronTabSpec = .init(cronSpec: "*/5 * * * *", image: "busybox:1.37", replicas: 2),
  ) -> CronTab {
    CronTab(
      metadata: .init(generation: generation, name: name, namespace: namespace, uid: uid),
      spec: spec,
    )
  }
}
