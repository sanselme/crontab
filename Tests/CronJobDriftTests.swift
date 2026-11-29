// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import Foundation
import SwiftkubeModel
import Testing

@testable import crontab

@Suite("CronJob drift detection")
struct CronJobDriftTests {
  /// One edit someone could make to a CronJob the controller owns.
  enum Change: CaseIterable, Sendable, CustomTestStringConvertible {
    case schedule
    case concurrencyPolicy
    case completions
    case parallelism
    case image
    case containerName
    case label
    case owner

    var testDescription: String { "\(self)" }

    func apply(to cronJob: inout batch.v1.CronJob) {
      switch self {
      case .schedule:
        cronJob.spec?.schedule = "0 * * * *"
      case .concurrencyPolicy:
        cronJob.spec?.concurrencyPolicy = "Allow"
      case .completions:
        cronJob.spec?.jobTemplate.spec?.completions = 9
      case .parallelism:
        cronJob.spec?.jobTemplate.spec?.parallelism = 9
      case .image:
        cronJob.spec?.jobTemplate.spec?.template.spec?.containers[0].image = "other:latest"
      case .containerName:
        cronJob.spec?.jobTemplate.spec?.template.spec?.containers[0].name = "sidecar"
      case .label:
        cronJob.metadata?.labels = [:]
      case .owner:
        cronJob.metadata?.ownerReferences = []
      }
    }
  }

  @Test("an unchanged CronJob has not drifted")
  func unchangedIsNotDrifted() throws {
    let desired = try #require(CronTab.fixture().ownedCronJob())

    #expect(!desired.isDrifted(from: desired))
  }

  @Test("detects a change to a field the controller owns", arguments: Change.allCases)
  func detectsOwnedFieldChange(change: Change) throws {
    let desired = try #require(CronTab.fixture().ownedCronJob())
    var observed = desired
    change.apply(to: &observed)

    #expect(observed.isDrifted(from: desired))
  }

  @Test("ignores what the API server defaults and what other actors add")
  func ignoresServerDefaults() throws {
    let desired = try #require(CronTab.fixture().ownedCronJob())
    var observed = desired
    observed.metadata?.labels?["team"] = "ops"
    observed.metadata?.annotations = ["note": "added by someone else"]
    observed.metadata?.resourceVersion = "42"
    observed.spec?.successfulJobsHistoryLimit = 3
    observed.spec?.failedJobsHistoryLimit = 1
    observed.spec?.suspend = false
    observed.status = .init(lastScheduleTime: Date(timeIntervalSince1970: 1_700_000_000))

    #expect(!observed.isDrifted(from: desired))
  }
}
