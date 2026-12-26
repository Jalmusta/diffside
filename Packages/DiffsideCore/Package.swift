// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "DiffsideCore",
  platforms: [.macOS(.v15)],
  products: [.library(name: "DiffsideCore", targets: ["DiffsideCore"])],
  targets: [.target(name: "DiffsideCore")]
)
