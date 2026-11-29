// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel

extension batch.v1.CronJob {
  /// Whether any field the controller owns differs from `desired`.
  ///
  /// Only those fields are compared. The API server fills in many defaults (concurrency
  /// policy, history limits, DNS policy, ...) and other actors may add their own labels, so
  /// comparing whole specs would report drift on every event.
  func isDrifted(from desired: batch.v1.CronJob) -> Bool {
    let job = spec?.jobTemplate.spec
    let desiredJob = desired.spec?.jobTemplate.spec
    let containers = job?.template.spec?.containers ?? []
    let desiredContainers = desiredJob?.template.spec?.containers ?? []

    let hasOwner = desired.metadata?.ownerReferences?.allSatisfy { desiredOwner in
      metadata?.ownerReferences?.contains { $0.uid == desiredOwner.uid } == true
    }

    let hasLabels = CronTab.managedByLabels.allSatisfy { key, value in
      metadata?.labels?[key] == value
    }

    return spec?.schedule != desired.spec?.schedule
      || spec?.concurrencyPolicy != desired.spec?.concurrencyPolicy
      || job?.completions != desiredJob?.completions
      || job?.parallelism != desiredJob?.parallelism
      || containers.map(\.name) != desiredContainers.map(\.name)
      || containers.map(\.image) != desiredContainers.map(\.image)
      || hasOwner != true
      || !hasLabels
  }
}
