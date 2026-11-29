// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel

typealias GVK = GroupVersionKind

/// A `labsonline.ca/v1alpha1` CronTab: a schedule, a container image, and how many pods to
/// run each time it fires.
///
/// The controller turns every CronTab into one owned `batch/v1` CronJob (see
/// ``CronTab/ownedCronJob()``) and reports what that CronJob is doing in ``status``.
///
/// ```yaml
/// apiVersion: labsonline.ca/v1alpha1
/// kind: CronTab
/// metadata:
///   name: new-cron
/// spec:
///   cronSpec: "*/5 * * * *"
///   image: busybox:1.37
///   replicas: 2
/// ```
struct CronTab: KubernetesAPIResource,
  NamespacedResource,
  MetadataHavingResource,
  ReadableResource,
  CreatableResource,
  ListableResource,
  StatusHavingResource
{
  typealias List = CronTabList

  var apiVersion = GVK.apiVersion
  var kind = GVK.kind
  var metadata: meta.v1.ObjectMeta?

  /// The desired state, written by the user.
  var spec: CronTabSpec

  /// The observed state, written only by the controller through the `/status` subresource.
  /// `nil` until the controller has reconciled the CronTab once.
  var status: CronTabStatus?
}
