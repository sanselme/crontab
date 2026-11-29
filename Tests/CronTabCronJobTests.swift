// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel
import Testing

@testable import crontab

@Suite("CronTab to CronJob mapping")
struct CronTabCronJobTests {
  @Test("maps the CronTab spec onto the CronJob")
  func mapsSpec() throws {
    let cronJob = try #require(CronTab.fixture().ownedCronJob())

    #expect(cronJob.metadata?.name == "new-cron")
    #expect(cronJob.metadata?.namespace == "default")
    #expect(cronJob.spec?.schedule == "*/5 * * * *")

    let job = cronJob.spec?.jobTemplate.spec
    #expect(job?.completions == 2)
    #expect(job?.parallelism == 2)

    let containers = try #require(job?.template.spec?.containers)
    #expect(containers.count == 1)
    #expect(containers.first?.image == "busybox:1.37")
  }

  @Test("forbids overlapping runs so stuck jobs do not pile up")
  func forbidsConcurrency() throws {
    let cronJob = try #require(CronTab.fixture().ownedCronJob())

    #expect(cronJob.spec?.concurrencyPolicy == "Forbid")
  }

  @Test("labels the CronJob so the controller's watch can select it")
  func labelsCronJob() throws {
    let cronJob = try #require(CronTab.fixture().ownedCronJob())

    #expect(cronJob.metadata?.labels == CronTab.managedByLabels)
  }

  @Test("points a controller ownerReference back at the CronTab")
  func ownsCronJob() throws {
    let cronJob = try #require(CronTab.fixture().ownedCronJob())

    let owners = try #require(cronJob.metadata?.ownerReferences)
    #expect(owners.count == 1)

    let owner = try #require(owners.first)
    #expect(owner.uid == "uid-1234")
    #expect(owner.name == "new-cron")
    #expect(owner.kind == GVK.kind)
    #expect(owner.apiVersion == GVK.apiVersion)
    #expect(owner.controller == true)
    #expect(owner.blockOwnerDeletion == true)
  }

  @Test("returns nil until the API server has assigned a name and uid")
  func requiresNameAndUID() {
    #expect(CronTab.fixture(name: nil).ownedCronJob() == nil)
    #expect(CronTab.fixture(uid: nil).ownedCronJob() == nil)
  }

  @Test("clamps replicas that do not fit in Int32 instead of trapping")
  func clampsReplicas() throws {
    let spec = CronTab.CronTabSpec(cronSpec: "* * * * *", image: "busybox", replicas: .max)
    let cronJob = try #require(CronTab.fixture(spec: spec).ownedCronJob())

    let job = cronJob.spec?.jobTemplate.spec
    #expect(job?.completions == .max)
    #expect(job?.parallelism == .max)
  }
}
