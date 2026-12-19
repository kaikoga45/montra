// swift-tools-version: 5.9
// Integration-owned manifest. Module layout and dependencies mirror Docs/Architecture.md;
// change them only with an Architecture.md update.
import PackageDescription

let package = Package(
    name: "MontraKit",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "MontraDomain", targets: ["MontraDomain"]),
        .library(name: "MontraData", targets: ["MontraData"]),
        .library(name: "MontraLibrary", targets: ["MontraLibrary"]),
        .library(name: "MontraDesignSystem", targets: ["MontraDesignSystem"]),
        .library(name: "MontraFeatures", targets: ["MontraFeatures"]),
    ],
    targets: [
        .target(name: "MontraDomain"),
        .target(
            name: "MontraData",
            dependencies: ["MontraDomain"]
        ),
        .target(
            name: "MontraLibrary",
            dependencies: ["MontraDomain", "MontraData"]
        ),
        .target(
            name: "MontraDesignSystem",
            dependencies: ["MontraDomain"]
        ),
        .target(
            name: "MontraFeatures",
            dependencies: ["MontraDomain", "MontraLibrary", "MontraDesignSystem"]
        ),
        .testTarget(
            name: "MontraDomainTests",
            dependencies: ["MontraDomain"]
        ),
        .testTarget(
            name: "MontraLibraryTests",
            dependencies: ["MontraDomain", "MontraData", "MontraLibrary"]
        ),
    ]
)
