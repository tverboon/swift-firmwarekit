// swift-tools-version: 6.2
import PackageDescription

// FirmwareKit is plain Swift, so the Mac can test it. FirmwareKitESP and FirmwareKitMatter are not
// here, because only ESP-IDF can build them. Each folder in Sources is also an ESP-IDF component.
let package = Package(
  name: "swift-firmwarekit",
  products: [.library(name: "FirmwareKit", targets: ["FirmwareKit"])],
  targets: [
    .target(name: "FirmwareKit", exclude: ["CMakeLists.txt", "idf_component.yml", "project_include.cmake"]),
    .testTarget(name: "FirmwareKitTests", dependencies: ["FirmwareKit"]),
  ]
)
