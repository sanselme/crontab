// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import Foundation
import SwiftkubeModel
import Testing

@testable import crontab

@Suite("CronTab coding")
struct CronTabCodingTests {
  private var decoder: JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
  }

  private var encoder: JSONEncoder {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    return encoder
  }

  @Test("decodes a CronTab with status as the API server returns it")
  func decodesWithStatus() throws {
    let json = """
      {
        "apiVersion": "labsonline.ca/v1alpha1",
        "kind": "CronTab",
        "metadata": {"name": "new-cron", "namespace": "default", "generation": 3},
        "spec": {"cronSpec": "*/5 * * * *", "image": "busybox", "replicas": 2},
        "status": {"observedGeneration": 3, "active": 1, "lastScheduleTime": "2026-11-28T21:50:00Z"}
      }
      """

    let cronTab = try decoder.decode(CronTab.self, from: Data(json.utf8))

    #expect(cronTab.metadata?.name == "new-cron")
    #expect(cronTab.spec == .init(cronSpec: "*/5 * * * *", image: "busybox", replicas: 2))
    #expect(cronTab.status?.observedGeneration == 3)
    #expect(cronTab.status?.active == 1)
    #expect(cronTab.status?.lastScheduleTime == Date(timeIntervalSince1970: 1_795_902_600))
  }

  @Test("decodes a CronTab that has no status yet")
  func decodesWithoutStatus() throws {
    let json = """
      {
        "apiVersion": "labsonline.ca/v1alpha1",
        "kind": "CronTab",
        "metadata": {"name": "new-cron"},
        "spec": {"cronSpec": "* * * * *", "image": "busybox", "replicas": 1}
      }
      """

    let cronTab = try decoder.decode(CronTab.self, from: Data(json.utf8))

    #expect(cronTab.status == nil)
  }

  @Test("round-trips status through the date format the client sends")
  func roundTripsStatus() throws {
    var cronTab = CronTab.fixture()
    cronTab.status = .init(observedGeneration: 2, active: 1, lastScheduleTime: Date(timeIntervalSince1970: 1_700_000_000))

    let data = try encoder.encode(cronTab)
    let decoded = try decoder.decode(CronTab.self, from: data)

    #expect(decoded.status == cronTab.status)
  }

  @Test("omits status when there is none, so a create does not send an empty object")
  func omitsAbsentStatus() throws {
    let data = try encoder.encode(CronTab.fixture())
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

    #expect(object["status"] == nil)
  }
}
