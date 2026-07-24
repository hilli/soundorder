// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
  name: "IOPrioritizer",
  platforms: [
    .macOS("26.0")
  ],
  products: [
    .library(name: "IOPrioritizerKit", targets: ["IOPrioritizerKit"]),
    .executable(name: "IOPrioritizerApp", targets: ["IOPrioritizerApp"]),
    .executable(name: "io-prioritizer-diagnose", targets: ["IOPrioritizerDiagnose"]),
  ],
  targets: [
    .target(
      name: "IOPrioritizerKit",
      linkerSettings: [
        .linkedFramework("AudioToolbox"),
        .linkedFramework("CoreAudio"),
        .linkedFramework("ServiceManagement"),
      ]
    ),
    .executableTarget(
      name: "IOPrioritizerApp",
      dependencies: ["IOPrioritizerKit"]
    ),
    .executableTarget(
      name: "IOPrioritizerDiagnose",
      dependencies: ["IOPrioritizerKit"]
    ),
    .testTarget(
      name: "IOPrioritizerKitTests",
      dependencies: ["IOPrioritizerKit"]
    ),
  ],
  swiftLanguageModes: [.v6]
)
