// swift-tools-version: 6.0
import Foundation
import PackageDescription

let useAtomicUI = ProcessInfo.processInfo.environment["ATOMIC_UI"] == "1"

var packageDependencies: [Package.Dependency] = [
    .package(url: "https://github.com/swiftlang/swift-syntax.git", exact: "601.0.1"),
    .package(url: "https://github.com/swiftlang/indexstore-db.git", revision: "cf29ef4e5e5243a3b6f518d72c6e527b5290375a"),
]

if useAtomicUI {
    packageDependencies.append(.package(path: "../../../AtomicUI"))
}

var uiDependencies: [Target.Dependency] = ["GraphViewStudioDomain"]
var uiSwiftSettings: [SwiftSetting] = []

if useAtomicUI {
    uiDependencies.append(.product(name: "AtomicUI", package: "AtomicUI"))
    uiSwiftSettings.append(.define("USE_ATOMIC_UI"))
}

let package = Package(
    name: "GraphViewStudioUI",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "GraphViewStudioDomain", targets: ["GraphViewStudioDomain"]),
        .executable(name: "GraphViewStudioUI", targets: ["GraphViewStudioUI"]),
    ],
    dependencies: packageDependencies,
    targets: [
        .target(
            name: "GraphViewStudioDomain",
            dependencies: [
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "IndexStoreDB", package: "indexstore-db"),
            ]
        ),
        .executableTarget(
            name: "GraphViewStudioUI",
            dependencies: uiDependencies,
            swiftSettings: uiSwiftSettings
        ),
        .testTarget(
            name: "GraphViewStudioDomainTests",
            dependencies: ["GraphViewStudioDomain"]
        ),
        .testTarget(
            name: "GraphViewStudioUITests",
            dependencies: useAtomicUI ? ["GraphViewStudioUI", .product(name: "AtomicUI", package: "AtomicUI")] : ["GraphViewStudioUI"],
            swiftSettings: uiSwiftSettings
        ),
    ]
)
