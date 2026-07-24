// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
  name: "SoundOrder",
  platforms: [
    .macOS("26.0")
  ],
  products: [
    .library(name: "SoundOrderKit", targets: ["SoundOrderKit"]),
    .executable(name: "SoundOrderApp", targets: ["SoundOrderApp"]),
    .executable(name: "soundorder-diagnose", targets: ["SoundOrderDiagnose"]),
  ],
  targets: [
    .target(
      name: "SoundOrderKit",
      linkerSettings: [
        .linkedFramework("AudioToolbox"),
        .linkedFramework("CoreAudio"),
        .linkedFramework("ServiceManagement"),
      ]
    ),
    .executableTarget(
      name: "SoundOrderApp",
      dependencies: ["SoundOrderKit"]
    ),
    .executableTarget(
      name: "SoundOrderDiagnose",
      dependencies: ["SoundOrderKit"]
    ),
    .testTarget(
      name: "SoundOrderKitTests",
      dependencies: ["SoundOrderKit"]
    ),
  ],
  swiftLanguageModes: [.v6]
)
