// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import Foundation
import SwiftkubeModel
import Testing

@testable import crontab

@Suite("CronTab status")
struct CronTabStatusTests {
  private let scheduledAt = Date(timeIntervalSince1970: 1_700_000_000)

  @Test("mirrors the CronJob's active jobs and last schedule")
  func mirrorsCronJob() throws {
    let cronTab = CronTab.fixture(generation: 7)
    var cronJob = try #require(cronTab.ownedCronJob())
    cronJob.status = .init(active: [.init(name: "job-a"), .init(name: "job-b")], lastScheduleTime: scheduledAt)

    let status = cronTab.status(from: cronJob)

    #expect(status == .init(observedGeneration: 7, active: 2, lastScheduleTime: scheduledAt))
  }

  @Test("reports no active jobs and no schedule for a CronJob that has not run")
  func idleCronJob() throws {
    let cronTab = CronTab.fixture(generation: 1)
    let cronJob = try #require(cronTab.ownedCronJob())

    let status = cronTab.status(from: cronJob)

    #expect(status.active == 0)
    #expect(status.lastScheduleTime == nil)
    #expect(status.observedGeneration == 1)
  }

  @Test("records the generation that was reconciled, so a newer spec is not claimed early")
  func tracksGeneration() throws {
    let cronJob = try #require(CronTab.fixture().ownedCronJob())

    #expect(CronTab.fixture(generation: 3).status(from: cronJob).observedGeneration == 3)
    #expect(CronTab.fixture(generation: 4).status(from: cronJob).observedGeneration == 4)
  }

  @Test("differs from an older status, which is what triggers a write")
  func detectsChange() throws {
    var cronTab = CronTab.fixture()
    let cronJob = try #require(cronTab.ownedCronJob())

    let current = cronTab.status(from: cronJob)
    #expect(cronTab.status != current)

    cronTab.status = current
    #expect(cronTab.status == cronTab.status(from: cronJob))
  }
}
