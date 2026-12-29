// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "Fantastic",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "CSMC", linkerSettings: [.linkedFramework("IOKit")]),
    .target(name: "FanCore"),
    .target(name: "FanHardware", dependencies: ["CSMC", "FanCore"]),
    .executableTarget(name: "FantasticHelper", dependencies: ["FanCore", "FanHardware"]),
    .executableTarget(name: "Fantastic", dependencies: ["FanCore", "FanHardware"]),
    .testTarget(name: "FanCoreTests", dependencies: ["FanCore"]),
  ]
)
