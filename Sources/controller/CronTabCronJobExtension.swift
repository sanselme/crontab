// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel

extension CronTab {
  /// Labels stamped on every CronJob this controller owns. The CronJob watch selects on
  /// them, so the controller only receives events for its own CronJobs.
  static let managedByLabels = ["app.kubernetes.io/managed-by": "crontab"]

  /// The `batch/v1` CronJob that realizes this CronTab, or `nil` until the API server has
  /// assigned a name and uid.
  ///
  /// The CronJob shares the CronTab's name and namespace and carries a controller
  /// `ownerReference` back to it, so Kubernetes garbage-collects the CronJob when the
  /// CronTab is deleted. `replicas` becomes the number of pods per run.
  func ownedCronJob() -> batch.v1.CronJob? {
    guard let name = metadata?.name, let uid = metadata?.uid else { return nil }

    let owner = meta.v1.OwnerReference(
      apiVersion: apiVersion,
      kind: kind,
      blockOwnerDeletion: true,
      controller: true,
      name: name,
      uid: uid,
    )

    // Clamp rather than trap if a CR asks for more replicas than Int32 can hold.
    let replicas = Int32(clamping: spec.replicas)

    return batch.v1.CronJob(
      metadata: .init(
        labels: Self.managedByLabels,
        name: name,
        namespace: metadata?.namespace,
        ownerReferences: [owner],
      ),
      spec: .init(
        // Skip a run while the previous one is still active, so stuck jobs don't pile up.
        concurrencyPolicy: "Forbid",
        jobTemplate: .init(
          spec: .init(
            completions: replicas,
            parallelism: replicas,
            template: .init(
              spec: .init(
                containers: [.init(image: spec.image, name: "cron")],
                restartPolicy: "OnFailure",
              )
            ),
          )
        ),
        schedule: spec.cronSpec,
      ),
    )
  }

  /// The status this CronTab should report given the state of its owned CronJob.
  func status(from cronJob: batch.v1.CronJob) -> CronTabStatus {
    CronTabStatus(
      observedGeneration: metadata?.generation,
      active: cronJob.status?.active?.count ?? 0,
      lastScheduleTime: cronJob.status?.lastScheduleTime,
    )
  }
}
