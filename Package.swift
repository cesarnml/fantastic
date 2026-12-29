// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "Fantastic",
  platforms: [.macOS(.v14)],
  dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0")],
  targets: [
    .target(name: "CSMC", linkerSettings: [.linkedFramework("IOKit")]),
    .target(name: "FanCore"),
    .target(name: "FanHardware", dependencies: ["CSMC", "FanCore"]),
    .executableTarget(name: "FantasticHelper", dependencies: ["FanCore", "FanHardware"]),
    .executableTarget(
      name: "Fantastic", dependencies: ["FanCore", "FanHardware", .product(name: "Sparkle", package: "Sparkle")],
      linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]),
    .testTarget(name: "FanCoreTests", dependencies: ["FanCore"]),
  ]
)
