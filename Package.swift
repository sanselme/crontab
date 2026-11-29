// swift-tools-version: 6.4

import PackageDescription

let settings: [SwiftSetting] = [
  .strictMemorySafety(),
  .enableUpcomingFeature("ExistentialAny"),
  .enableUpcomingFeature("InternalImportsByDefault"),
  .enableUpcomingFeature("MemberImportVisibility"),
  .treatWarning("StrictMemorySafety", as: .error),
]

let package = Package(
  name: "CronTab",
  platforms: [.macOS(.v15)],
  dependencies: [
    .package(url: "https://github.com/anselmes/swift-service-kit.git", branch: "docs/per-target-catalogs"),
    .package(url: "https://github.com/swift-server/swift-service-lifecycle.git", from: "2.13.0"),
    .package(url: "https://github.com/swiftkube/client.git", from: "0.26.0"),
  ],
  targets: [
    .executableTarget(
      name: "crontab",
      dependencies: [
        .product(name: "ServiceKitConfiguration", package: "swift-service-kit"),
        .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
        .product(name: "SwiftkubeClient", package: "client"),
        .product(name: "UnixSignals", package: "swift-service-lifecycle"),
      ],
      swiftSettings: settings,
      plugins: [
        .plugin(name: "VersionGenerator", package: "swift-service-kit")
      ],
    ),
    .testTarget(
      name: "CronTabTests",
      dependencies: [
        .product(name: "SwiftkubeClient", package: "client"),
        .target(name: "crontab"),
      ],
      swiftSettings: settings,
    ),
  ],
  swiftLanguageModes: [.v6],
)
