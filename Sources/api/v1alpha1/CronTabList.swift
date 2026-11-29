// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel

extension CronTab {
  /// The result of listing ``CronTab`` resources, as the Kubernetes client expects it.
  struct CronTabList: KubernetesResourceList {
    let metadata: meta.v1.ListMeta?

    var apiVersion = GVK.apiVersion
    var kind = GVK.resource
    var items: [CronTab]
  }
}
