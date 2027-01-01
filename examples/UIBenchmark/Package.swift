// swift-tools-version: 6.0
import Foundation
import PackageDescription

// ATOMIC_UI=1 builds the benchmark with AtomicUI; without it, with the SwiftUI of the system. Windows has only AtomicUI.
#if os(Windows)
let useAtomicUI = true
#else
let useAtomicUI = ProcessInfo.processInfo.environment["ATOMIC_UI"] == "1"
#endif

var packageDependencies: [Package.Dependency] = []
var dependencies: [Target.Dependency] = []
var settings: [SwiftSetting] = [.swiftLanguageMode(.v5)]

if useAtomicUI {
    packageDependencies.append(.package(path: "../../../AtomicUI"))
    dependencies.append(.product(name: "AtomicUI", package: "AtomicUI"))
    settings.append(.define("USE_ATOMIC_UI"))
}

let package = Package(
    name: "UIBenchmark",
    platforms: [.macOS(.v15)],
    dependencies: packageDependencies,
    targets: [
        .executableTarget(name: "UIBenchmark", dependencies: dependencies, swiftSettings: settings),
    ]
)
