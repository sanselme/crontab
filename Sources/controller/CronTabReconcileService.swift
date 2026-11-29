// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import Logging
import ServiceLifecycle
import SwiftkubeClient
import SwiftkubeModel

extension CronTab {
  /// Checks that the CronTab CRD is installed, then watches CronTabs and the CronJobs they
  /// own. It keeps one CronJob per CronTab in sync (including repairing drift when someone
  /// edits or deletes the CronJob) and mirrors the CronJob's state into the CronTab's
  /// `status`, until the surrounding `ServiceGroup` asks it to shut down.
  struct ReconcileService: Service {
    let client: KubernetesClient?
    let logger: Logger

    func run() async throws {
      do {
        // The watches never finish on their own; turn a graceful shutdown (SIGINT/SIGTERM)
        // into cancellation so the task group below unwinds and `run()` returns normally.
        try await cancelWhenGracefulShutdown {
          try await reconcile()
        }
      } catch is CancellationError {
        // Cancellation surfaced as an error; nothing to handle, it is logged below.
      }

      // Cancelling a watch can end its stream without throwing, so log on both paths.
      logger.info("shutting down")
    }
  }
}

private extension CronTab.ReconcileService {
  typealias CronTabs = GenericKubernetesClient<CronTab>
  typealias CronJobs = NamespacedGenericKubernetesClient<batch.v1.CronJob>

  // MARK: - Watches

  /// Watches CronTabs in every namespace and converges each added or modified one onto its
  /// CronJob. Deletions need no work here: the CronJob's ownerReference lets Kubernetes
  /// garbage-collect it. Runs until cancelled.
  static func watchCronTabs(cronTabs: CronTabs?, cronJobs: CronJobs?, logger: Logger) async throws {
    let task = try await cronTabs?.watch(in: .allNamespaces)
    guard let stream = await task?.start() else { return }
    for try await event in stream {
      let cronTab = event.resource
      logger.info("CronTab event", metadata: describe(cronTab.metadata, type: event.type))

      try await isolating(cronTab.metadata, logger: logger) {
        switch event.type {
        case .added, .modified:
          try await converge(cronTab, observed: nil, cronTabs: cronTabs, cronJobs: cronJobs, logger: logger)
        case .deleted:
          // The CronJob carries an ownerReference to the CronTab, so Kubernetes
          // garbage-collects it; there is nothing to delete here.
          logger.info("owned CronJob is garbage-collected", metadata: describe(cronTab.metadata))
        case .error:
          logger.error("watch reported an error event")
        }
      }
    }
  }

  /// Watches the CronJobs this controller owns so manual edits and deletions are repaired
  /// and CronJob state (active jobs, last schedule) reaches the CronTab's `status`.
  static func watchCronJobs(cronTabs: CronTabs?, cronJobs: CronJobs?, logger: Logger) async throws {
    let options: [ListOption] = [.labelSelector(.eq(CronTab.managedByLabels))]
    let task = try await cronJobs?.watch(in: .allNamespaces, options: options)
    guard let stream = await task?.start() else { return }
    for try await event in stream {
      let cronJob = event.resource
      let isOwner = { (reference: meta.v1.OwnerReference) in
        reference.controller == true && reference.kind == GVK.kind && reference.apiVersion == GVK.apiVersion
      }
      guard
        let owner = cronJob.metadata?.ownerReferences?.first(where: isOwner),
        let namespace = cronJob.metadata?.namespace
      else { continue }
      logger.info("CronJob event", metadata: describe(cronJob.metadata, type: event.type))

      try await isolating(cronJob.metadata, logger: logger) {
        let fetched: CronTab?
        do {
          fetched = try await cronTabs?.get(in: .namespace(namespace), name: owner.name)
        } catch SwiftkubeClientError.statusError(let status) where status.code == 404 {
          // The owner is already gone; garbage collection removes the CronJob.
          return
        }
        // A different uid means the CronTab was recreated under the same name, so this
        // CronJob is stale and garbage collection removes it.
        guard let cronTab = fetched, cronTab.metadata?.uid == owner.uid else { return }

        switch event.type {
        case .added, .modified:
          try await converge(cronTab, observed: cronJob, cronTabs: cronTabs, cronJobs: cronJobs, logger: logger)
        case .deleted:
          // Drift: someone deleted the CronJob while its CronTab still exists.
          try await converge(cronTab, observed: nil, cronTabs: cronTabs, cronJobs: cronJobs, logger: logger)
        case .error:
          logger.error("watch reported an error event")
        }
      }
    }
  }

  // MARK: - Reconcile

  /// Brings the CronJob owned by `cronTab` in line with the CronTab's spec, then mirrors
  /// its state into the CronTab's status.
  ///
  /// `observed` is the CronJob as seen in a watch event; pass `nil` to look it up (creating
  /// it when missing). Replayed events and status-only events are safe: nothing is written
  /// unless a field the controller owns differs.
  static func converge(
    _ cronTab: CronTab,
    observed: batch.v1.CronJob?,
    cronTabs: CronTabs?,
    cronJobs: CronJobs?,
    logger: Logger,
  ) async throws {
    // A CronTab being torn down (e.g. foregroundDeletion) must not recreate its child.
    guard cronTab.metadata?.deletionTimestamp == nil else { return }

    guard let desired = cronTab.ownedCronJob(), let name = desired.metadata?.name else {
      logger.warning("CronTab has no name or uid yet; skipping")
      return
    }

    let namespace = NamespaceSelector.namespace(cronTab.metadata?.namespace ?? "default")
    var current = observed
    if current == nil {
      do {
        current = try await cronJobs?.create(inNamespace: namespace, desired)
        logger.info("created CronJob", metadata: ["name": "\(name)"])
      } catch SwiftkubeClientError.statusError(let status) where status.code == 409 {
        // The CronJob already exists (AlreadyExists); inspect it below.
        current = try await cronJobs?.get(in: namespace, name: name)
      }
    }

    if let existing = current, existing.isDrifted(from: desired) {
      current = try await cronJobs?.update(inNamespace: namespace, desired)
      logger.info("updated CronJob", metadata: ["name": "\(name)"])
    }

    if let current {
      try await syncStatus(of: cronTab, from: current, using: cronTabs, logger: logger)
    }
  }

  /// Writes the CronTab's status when it differs from what the CronJob reports. Skipping
  /// equal statuses is what stops the status write from echoing back as another event
  /// that writes again.
  static func syncStatus(
    of cronTab: CronTab,
    from cronJob: batch.v1.CronJob,
    using cronTabs: CronTabs?,
    logger: Logger,
  ) async throws {
    let status = cronTab.status(from: cronJob)
    guard status != cronTab.status, let name = cronTab.metadata?.name else { return }

    // Custom resources reject updates that carry no resourceVersion, so the write is
    // optimistic. The event may be stale; on a conflict re-read the CronTab for its latest
    // resourceVersion and try again. The status itself stays the one computed from the
    // CronTab (and generation) that was actually reconciled.
    let namespace = NamespaceSelector.namespace(cronTab.metadata?.namespace ?? "default")
    let attempts = 3
    var latest = cronTab
    for attempt in 1...attempts {
      guard latest.status != status, latest.metadata?.deletionTimestamp == nil else { return }
      latest.status = status
      do {
        _ = try await cronTabs?.updateStatus(in: namespace, name: name, latest)
        logger.info("updated CronTab status", metadata: ["name": "\(name)"])
        return
      } catch SwiftkubeClientError.statusError(let failure) where failure.code == 409 && attempt < attempts {
        guard let fetched = try await cronTabs?.get(in: namespace, name: name) else { return }
        latest = fetched
      }
    }
  }

  // MARK: - Helpers

  /// Runs `body`, logging and swallowing any error except cancellation, so one bad event
  /// cannot end a watch. Events are handled one at a time to keep per-resource ordering.
  static func isolating(
    _ object: meta.v1.ObjectMeta?,
    logger: Logger,
    _ body: () async throws -> Void,
  ) async throws {
    do {
      try await body()
    } catch let error as CancellationError {
      throw error
    } catch {
      var metadata = describe(object)
      metadata["error"] = "\(error)"
      logger.error("failed to handle event", metadata: metadata)
    }
  }

  /// Compact log metadata for an event, instead of dumping the whole resource.
  static func describe(_ object: meta.v1.ObjectMeta?, type: EventType? = nil) -> Logger.Metadata {
    var metadata: Logger.Metadata = [
      "name": "\(object?.name ?? "")",
      "namespace": "\(object?.namespace ?? "")",
    ]
    if let type {
      metadata["type"] = "\(type.rawValue)"
    }
    return metadata
  }

  /// Checks that the CRD exists, then runs both watches as child tasks until cancelled.
  ///
  /// - Throws: ``CronTab/ReconcileError/crdNotInstalled(name:)`` when the CRD is missing, or
  ///   whatever error ends either watch. An error from one watch cancels the other.
  func reconcile() async throws {
    // Reference for installing the CRD from client code. The CRD is applied with
    // `kubectl apply -f config/crd.yaml` instead, and only checked for below.
    //
    // guard let crdFile = Bundle.module.url(forResource: "crd_crontab", withExtension: "yaml") else {
    //   throw ResourceError.missing(name: "crd_crontab")
    // }
    // let crd = try apiextensions.v1.CustomResourceDefinition.load(contentsOf: crdFile)
    // do {
    //   _ = try await client?.apiExtensionsV1.customResourceDefinitions.create(crd)
    // } catch SwiftkubeClientError.statusError(let status) where status.code == 409 {
    //   // The CRD is already installed (AlreadyExists); keep going so re-runs are idempotent.
    //   logger.info("CRD already exists", metadata: ["name": "\(crd.metadata?.name ?? "")"])
    // }

    let crdName = "\(GVK.resource).\(GVK.group)"
    do {
      _ = try await client?.apiExtensionsV1.customResourceDefinitions.get(name: crdName)
      logger.info("CRD found", metadata: ["name": "\(crdName)"])
    } catch SwiftkubeClientError.statusError(let status) where status.code == 404 {
      throw CronTab.ReconcileError.crdNotInstalled(name: crdName)
    }

    let gvr = GroupVersionResource(
      group: GVK.group,
      version: GVK.version,
      resource: GVK.resource,
    )

    let cronTabClient = client?.for(CronTab.self, gvr: gvr)
    let cronJobs = await client?.batchV1.cronJobs
    let logger = logger

    // Reference for creating a CR from client code. CRs are applied from YAML
    // (`kubectl apply -f hack/crontab.yaml`) instead.
    //
    // let cronTab = CronTab(
    //   metadata: .init(name: "new-cron"),
    //   spec: .init(cronSpec: "* * * * */5", image: "some-cron-image", replicas: 2),
    // )
    //
    // do {
    //   let new = try await cronTabClient?.create(in: .default, cronTab)
    //   logger.info("create: \(String(describing: new))")
    // } catch SwiftkubeClientError.statusError(let status) where status.code == 409 {
    //   // The CronTab already exists (AlreadyExists); keep going so re-runs are idempotent.
    //   logger.info("CronTab already exists", metadata: ["name": "\(cronTab.metadata?.name ?? "")"])
    // }

    // The watches run until cancelled, so they live in child tasks while list proceeds.
    // The group awaits them, and an error from any one cancels the others.
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask {
        try await Self.watchCronTabs(cronTabs: cronTabClient, cronJobs: cronJobs, logger: logger)
      }
      group.addTask {
        try await Self.watchCronJobs(cronTabs: cronTabClient, cronJobs: cronJobs, logger: logger)
      }

      let cronTabs = try await cronTabClient?.list(in: .allNamespaces)
      logger.info("listed CronTabs", metadata: ["count": "\(cronTabs?.items.count ?? 0)"])

      try await group.waitForAll()
    }
  }
}
