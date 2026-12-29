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
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    .package(url: "https://github.com/apple/swift-log.git", from: "1.17.2"),
    .package(url: "https://github.com/swift-server/swift-service-lifecycle.git", from: "2.13.0"),
    .package(url: "https://github.com/swiftkube/client.git", from: "0.26.0"),
  ],
  targets: [
    .executableTarget(
      name: "crontab",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Logging", package: "swift-log"),
        .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
        .product(name: "SwiftkubeClient", package: "client"),
        .product(name: "UnixSignals", package: "swift-service-lifecycle"),
      ],
      swiftSettings: settings,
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
