// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LoginSheetUI",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "LoginSheetUI", targets: ["LoginSheetUI"]),
    ],
    dependencies: [
        .package(path: "../DesignSystem"),
    ],
    targets: [
        .target(
            name: "LoginSheetUI",
            dependencies: ["DesignSystem"]
        ),
        .testTarget(
            name: "LoginSheetUITests",
            dependencies: ["LoginSheetUI"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
