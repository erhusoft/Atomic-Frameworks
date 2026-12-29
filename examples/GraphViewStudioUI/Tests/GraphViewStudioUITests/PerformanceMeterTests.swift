import Foundation
import Testing
@testable import GraphViewStudioUI

@MainActor
@Suite struct PerformanceMeterTests {
    @Test func aTallyCountsFramesAndResources() {
        var tally = PerformanceTally(start: .init(time: 10, processorTime: 2, draws: 5))
        for time in [10.1, 10.2, 10.5, 10.6] { tally.addFrame(at: time) }
        let reading = tally.reading(until: .init(time: 11, processorTime: 2.5, draws: 25), memory: 3 * 1_048_576)
        #expect(reading.framesPerSecond == 4)
        #expect(abs(reading.worstFrame - 300) < 0.001)
        #expect(reading.drawsPerSecond == 20)
        #expect(abs(reading.processor - 50) < 0.001)
        #expect(reading.memory == 3)
    }

    @Test func eachVariantKeepsItsRecord() throws {
        let log = PerformanceLog(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/log.json"))
        defer { try? FileManager.default.removeItem(at: log.url.deletingLastPathComponent()) }
        #expect(log.records().isEmpty)
        func record(_ fps: Double) -> PerformanceRecord {
            PerformanceRecord(reading: PerformanceReading(framesPerSecond: fps), windowSize: "10×10",
                              date: Date(timeIntervalSinceReferenceDate: 0))
        }
        let keys = ["Native SwiftUI", "AtomicUI"].map { PerformanceLog.key(backend: $0, scene: "map · Global") }
        try log.save(record(1), for: keys[0])
        try log.save(record(2), for: keys[1])
        try log.save(record(3), for: keys[0])
        #expect(log.records() == [keys[0]: record(3), keys[1]: record(2)])
    }

    @Test func theProcessSaysItsMemoryAndTime() {
        #expect(ProcessReadings.memory > 1_048_576)
        #expect(ProcessReadings.processorTime > 0)
    }

    @Test func aMeasurementMovesTheCanvasAndLeavesItAsItWas() {
        let log = PerformanceLog(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/log.json"))
        defer { try? FileManager.default.removeItem(at: log.url.deletingLastPathComponent()) }
        let store = StudioWorkspaceStore()
        (store.zoom, store.panX, store.panY) = (0.8, 30, -20)
        let meter = PerformanceMeter(log: log)
        store.measurePerformance(with: meter)
        let began = ProcessInfo.processInfo.systemUptime
        meter.tick(at: began + 0.25)
        #expect(meter.isMeasuring && store.zoom > 0.9)
        meter.tick(at: began + PerformanceMeter.warmUp + 0.1)
        meter.tick(at: began + PerformanceMeter.warmUp + PerformanceMeter.duration + 0.1)
        #expect(!meter.isMeasuring)
        #expect(store.zoom == 0.8 && store.panX == 30 && store.panY == -20)
        #expect(log.records().count == 1)
    }
}
