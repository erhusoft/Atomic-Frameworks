import Foundation
import Observation
import Synchronization

/// What the app used over a stretch of time.
struct PerformanceReading: Codable, Equatable {
    /// The frames the main thread served each second. The most there can be is the rate of the screen.
    var framesPerSecond = 0.0
    /// The longest wait between two frames, in milliseconds.
    var worstFrame = 0.0
    /// The times a canvas was drawn each second. Zero while nothing changes.
    var drawsPerSecond = 0.0
    /// The share of one processor core, 100 for a whole one.
    var processor = 0.0
    /// The memory at the end, in megabytes.
    var memory = 0.0
}

/// Counts the frames and the resources between a start and an end.
struct PerformanceTally {
    /// The resources used so far, at some instant.
    struct Usage {
        var time: Double
        var processorTime: Double
        var draws: Int
    }

    private let start: Usage
    private var last: Double
    private var frames = 0
    private var worst = 0.0

    init(start: Usage) {
        self.start = start
        last = start.time
    }

    func elapsed(at time: Double) -> Double { time - start.time }

    mutating func addFrame(at time: Double) {
        frames += 1
        worst = max(worst, time - last)
        last = time
    }

    /// - Parameter memory: The memory in use now, in bytes.
    func reading(until end: Usage, memory: Double) -> PerformanceReading {
        let elapsed = max(0.001, end.time - start.time)
        return PerformanceReading(
            framesPerSecond: Double(frames) / elapsed, worstFrame: worst * 1000,
            drawsPerSecond: Double(end.draws - start.draws) / elapsed,
            processor: (end.processorTime - start.processorTime) / elapsed * 100, memory: memory / 1_048_576)
    }
}

/// A measurement kept to be compared with that of the other variant of the app.
struct PerformanceRecord: Codable, Equatable {
    var reading: PerformanceReading
    var windowSize: String
    var date: Date
}

/// The last measurement of each variant of the app in each scene. Both read and write the same file.
struct PerformanceLog {
    var url: URL

    static var shared: PerformanceLog {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return PerformanceLog(url: folder.appending(path: "GraphViewStudioUI/performance.json"))
    }

    /// Debug and release builds are not compared: the difference would say nothing of the frameworks.
    static func key(backend: String, scene: String) -> String {
        #if DEBUG
        "\(backend) | debug | \(scene)"
        #else
        "\(backend) | release | \(scene)"
        #endif
    }

    func records() -> [String: PerformanceRecord] {
        guard let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: PerformanceRecord].self, from: data)) ?? [:]
    }

    func save(_ record: PerformanceRecord, for key: String) throws {
        var all = records()
        all[key] = record
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(all).write(to: url, options: .atomic)
    }
}

/// Measures the app while it is shown, and on request with the same work in both variants.
@MainActor
@Observable
final class PerformanceMeter {
    /// What was used in the last half second.
    private(set) var current = PerformanceReading()
    private(set) var peakMemory = 0.0
    private(set) var records: [String: PerformanceRecord] = [:]
    private(set) var isMeasuring = false
    private(set) var failure: String?

    /// How long the measured work lasts, after a first moment that is left out.
    static let duration = 5.0
    static let warmUp = 0.5

    @ObservationIgnored private let log: PerformanceLog
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var tally: PerformanceTally?
    @ObservationIgnored private var test: Test?

    private struct Test {
        let key: String
        let began: Double
        /// Does the work of the frame that is this many seconds into the test.
        let work: (Double) -> Void
        let finish: () -> Void
        var tally: PerformanceTally?
    }

    init(log: PerformanceLog = .shared) { self.log = log }

    func start() {
        records = log.records()
        tally = PerformanceTally(start: Self.usage())
        ticker.start { [weak self] time in self?.tick(at: time) }
    }

    func stop() {
        endTest()
        ticker.stop()
    }

    /// Runs `work` at each frame for a while and keeps what it took under `key`.
    func measure(_ key: String, work: @escaping (Double) -> Void, finish: @escaping () -> Void) {
        guard test == nil else { return }
        failure = nil
        isMeasuring = true
        test = Test(key: key, began: ProcessInfo.processInfo.systemUptime, work: work, finish: finish)
    }

    private static func usage() -> PerformanceTally.Usage {
        .init(time: ProcessInfo.processInfo.systemUptime, processorTime: ProcessReadings.processorTime,
              draws: canvasDraws.load(ordering: .relaxed))
    }

    func tick(at time: Double) {
        advanceTest(at: time)
        tally?.addFrame(at: time)
        guard let tally, tally.elapsed(at: time) >= 0.5 else { return }
        let usage = Self.usage()
        self.tally = PerformanceTally(start: usage)
        // Nobody reads the numbers during a test, and showing them is work too.
        guard test == nil else { return }
        current = tally.reading(until: usage, memory: ProcessReadings.memory)
        peakMemory = max(peakMemory, current.memory)
        let saved = log.records()
        if saved != records { records = saved }
    }

    private func advanceTest(at time: Double) {
        guard var test else { return }
        let elapsed = time - test.began
        if elapsed >= Self.warmUp, test.tally == nil { test.tally = PerformanceTally(start: Self.usage()) }
        else { test.tally?.addFrame(at: time) }
        if elapsed >= Self.warmUp + Self.duration, let tally = test.tally {
            let record = PerformanceRecord(reading: tally.reading(until: Self.usage(), memory: ProcessReadings.memory),
                                           windowSize: ProcessReadings.windowSize, date: Date())
            do { try log.save(record, for: test.key) } catch { failure = error.localizedDescription }
            records = log.records()
            endTest()
            return
        }
        self.test = test
        test.work(elapsed)
    }

    private func endTest() {
        let finish = test?.finish
        test = nil
        isMeasuring = false
        finish?()
    }
}

@MainActor
extension StudioWorkspaceStore {
    /// What is on screen, for comparing like with like.
    var performanceScene: String { "\(projectName) · \(mode.rawValue)" }

    /// Zooms in and out for the length of a measurement, and leaves the canvas as it was.
    func measurePerformance(with meter: PerformanceMeter) {
        let (zoom, x, y) = (zoom, panX, panY)
        func show(_ factor: Double) {
            self.zoom = zoom * factor
            (panX, panY) = (x * factor, y * factor)
        }
        meter.measure(PerformanceLog.key(backend: backendName, scene: performanceScene),
                      work: { show(1 + 0.3 * sin($0 * .pi)) }, finish: { show(1) })
    }
}
