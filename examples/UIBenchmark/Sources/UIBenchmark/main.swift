#if USE_ATOMIC_UI
import AtomicUI
let backend = "AtomicUI"
#else
import SwiftUI
import AppKit
let backend = "SwiftUI"
#endif
import Foundation

#if os(Windows)
let system = "Windows"
#else
let system = "macOS"
#endif

/// The numbers of a scene.
struct SceneResult: Codable {
    var scene: String
    var what: String
    /// Milliseconds to make the hosting view of the scene and lay it out the first time.
    var buildMs: Double
    /// Milliseconds of an update: the root view changes and the hosting view lays it out again.
    var updateMedianMs: Double
    var updateP95Ms: Double
    /// Milliseconds of a whole image of 800 x 600 points: made, laid out and drawn.
    var frameMedianMs: Double
    /// Processor time over the wall time of the updates, in percent.
    var updateCPUPercent: Double
    var memoryMB: Double
}

struct Report: Codable {
    var backend: String
    var system: String
    var date: String
    var updates: Int
    var frames: Int
    var scenes: [SceneResult]
}

func median(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    return sorted.isEmpty ? 0 : sorted[sorted.count / 2]
}

func percentile95(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    return sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
}

let arguments = CommandLine.arguments
func option(_ name: String, _ fallback: Int) -> Int {
    guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count, let value = Int(arguments[index + 1]) else {
        return fallback
    }
    return value
}
let updates = option("--updates", 200)
let frames = option("--frames", 30)
let only = arguments.firstIndex(of: "--scene").flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil }
let size = CGSize(width: 800, height: 600)

/// Runs `body` with its autoreleased objects freed at the end, as a run loop does on the Mac after each event.
func drained<T>(_ body: () -> T) -> T {
    #if canImport(ObjectiveC)
    return autoreleasepool(invoking: body)
    #else
    return body()
    #endif
}

@MainActor
func measure(_ scene: BenchScene) -> SceneResult {
    // Build: the hosting view made and laid out once.
    let buildStart = ProcessUsage.now
    let hosting = NSHostingView(rootView: scene.make(0))
    hosting.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
    hosting.layoutSubtreeIfNeeded()
    let buildMs = (ProcessUsage.now - buildStart) * 1000

    // Updates: a new root view for each tick, laid out at once.
    for tick in 1...10 {
        drained {
            hosting.rootView = scene.make(tick)
            hosting.needsLayout = true
            hosting.layoutSubtreeIfNeeded()
        }
    }
    var times: [Double] = []
    let cpuStart = ProcessUsage.processorSeconds, wallStart = ProcessUsage.now
    for tick in 11..<(11 + updates) {
        drained {
            let start = ProcessUsage.now
            hosting.rootView = scene.make(tick)
            hosting.needsLayout = true
            hosting.layoutSubtreeIfNeeded()
            times.append((ProcessUsage.now - start) * 1000)
        }
    }
    let cpu = (ProcessUsage.processorSeconds - cpuStart) / max(0.000_001, ProcessUsage.now - wallStart) * 100

    // Frames: whole images, each made from nothing.
    var frameTimes: [Double] = []
    for tick in 0..<(frames + 3) {
        drained {
            let start = ProcessUsage.now
            let renderer = ImageRenderer(content: scene.make(tick).frame(width: size.width, height: size.height))
            renderer.scale = 1
            let image = renderer.nsImage
            let elapsed = (ProcessUsage.now - start) * 1000
            if image == nil { FileHandle.standardError.write("no image for \(scene.name)\n".data(using: .utf8)!) }
            if tick >= 3 { frameTimes.append(elapsed) }
        }
    }

    return SceneResult(scene: scene.name, what: scene.what, buildMs: buildMs,
                       updateMedianMs: median(times), updateP95Ms: percentile95(times),
                       frameMedianMs: median(frameTimes), updateCPUPercent: cpu, memoryMB: ProcessUsage.memoryMB)
}

MainActor.assumeIsolated {
    _ = NSApplication.shared
    var results: [SceneResult] = []
    for scene in scenes where only == nil || scene.name == only {
        let result = measure(scene)
        results.append(result)
        let numbers = String(format: "build %7.1f ms  update %7.2f ms (p95 %7.2f)  frame %7.1f ms  cpu %3.0f%%  mem %5.0f MB",
                             result.buildMs, result.updateMedianMs, result.updateP95Ms, result.frameMedianMs,
                             result.updateCPUPercent, result.memoryMB)
        let name = scene.name.padding(toLength: 9, withPad: " ", startingAt: 0)
        FileHandle.standardError.write("\(backend) \(name) \(numbers)\n".data(using: .utf8)!)
    }
    let formatter = ISO8601DateFormatter()
    let report = Report(backend: backend, system: system, date: formatter.string(from: Date()), updates: updates, frames: frames,
                        scenes: results)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    print(String(data: try! encoder.encode(report), encoding: .utf8)!)
}
