// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FillCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FillCore", targets: ["FillCore"])
    ],
    targets: [
        .target(name: "FillCore"),
        .testTarget(name: "FillCoreTests", dependencies: ["FillCore"])
    ],
    swiftLanguageModes: [.v6]
)
