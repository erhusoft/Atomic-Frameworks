// swift-tools-version: 6.0
import Foundation
import PackageDescription

// ATOMIC_UI=1 builds the app with AtomicUI; without it, with the SwiftUI of the system.
let useAtomicUI = ProcessInfo.processInfo.environment["ATOMIC_UI"] == "1"

var packageDependencies: [Package.Dependency] = []
var dependencies: [Target.Dependency] = []
var settings: [SwiftSetting] = [.swiftLanguageMode(.v5)]

if useAtomicUI {
    packageDependencies.append(.package(path: "../../../AtomicUI"))
    packageDependencies.append(.package(path: "../../../AtomicChart"))
    packageDependencies.append(.package(path: "../../../AtomicData"))
    dependencies.append(.product(name: "AtomicUI", package: "AtomicUI"))
    dependencies.append(.product(name: "AtomicChart", package: "AtomicChart"))
    dependencies.append(.product(name: "AtomicData", package: "AtomicData"))
    settings.append(.define("USE_ATOMIC_UI"))
}

let package = Package(
    name: "Gallery",
    platforms: [.macOS(.v15)],
    dependencies: packageDependencies,
    targets: [
        .executableTarget(name: "Gallery", dependencies: dependencies, swiftSettings: settings),
    ]
)
