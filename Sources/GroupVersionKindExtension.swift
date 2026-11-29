// SPDX-License-Identifier: GPL-3.0
// Copyright (c) 2026 Schubert Anselme <schubert@anselm.es>

import SwiftkubeModel

/// The identity of the CronTab custom resource. These values must match `config/crd.yaml`.
package extension GroupVersionKind {
  /// The API group the CRD is registered under.
  static let group = "labsonline.ca"

  /// The only served version of the API.
  static let version = "v1alpha1"

  /// The resource's kind, as written in a manifest.
  static let kind = "CronTab"

  /// The plural resource name used in API paths (`/apis/labsonline.ca/v1alpha1/crontabs`).
  static let resource = "crontabs"

  /// `group/version`, the value of a manifest's `apiVersion`.
  static var apiVersion: String {
    "\(group)/\(version)"
  }
}
