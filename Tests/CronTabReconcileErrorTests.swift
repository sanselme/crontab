// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import Foundation
import Testing

@testable import crontab

@Suite("CronTab reconcile error")
struct CronTabReconcileErrorTests {
  @Test("tells the user which CRD is missing and how to install it")
  func describesMissingCRD() {
    let error = CronTab.ReconcileError.crdNotInstalled(name: "crontabs.anselm.es")

    #expect(error.description.contains("crontabs.anselm.es"))
    #expect(error.description.contains("kubectl apply -f config/crd.yaml"))
  }

  @Test("survives a Codable round trip, as every error type must")
  func roundTrips() throws {
    let error = CronTab.ReconcileError.crdNotInstalled(name: "crontabs.anselm.es")

    let data = try JSONEncoder().encode(error)
    let decoded = try JSONDecoder().decode(CronTab.ReconcileError.self, from: data)

    #expect(decoded.description == error.description)
  }
}
