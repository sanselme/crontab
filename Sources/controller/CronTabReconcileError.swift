// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

extension CronTab {
  /// A failure that stops reconciliation before it starts.
  ///
  /// Problems with a single event are logged and skipped instead, so one bad CronTab cannot
  /// stop the controller.
  enum ReconcileError: Error, Codable, Sendable, CustomStringConvertible {
    /// The CronTab CRD is not installed. The controller does not install it; apply
    /// `config/crd.yaml` first.
    case crdNotInstalled(name: String)

    var description: String {
      switch self {
      case .crdNotInstalled(let name):
        "CRD \(name) is not installed; apply it with `kubectl apply -f config/crd.yaml`"
      }
    }
  }
}
