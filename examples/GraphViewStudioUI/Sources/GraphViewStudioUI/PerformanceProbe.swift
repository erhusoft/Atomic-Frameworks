// AppKit alone, in a file of its own: AtomicUI has its own types with some of these names.
import AppKit
import Synchronization

/// How many times a canvas has been drawn, in either variant of the app.
let canvasDraws = Atomic<Int>(0)

/// The window that shows the app. An app that is not in front has no main window.
@MainActor private var window: NSWindow? {
    NSApp?.mainWindow ?? NSApp?.windows.first { $0.isVisible && $0.canBecomeMain }
}

/// Ticks with the screen, on the main thread: a tick that comes late is a frame that the app did not serve.
@MainActor
final class FrameTicker: NSObject {
    private var link: CADisplayLink?
    private var action: (Double) -> Void = { _ in }

    /// Calls `action` with the time at each frame of the screen, until `stop`.
    func start(_ action: @escaping @MainActor (Double) -> Void) {
        stop()
        self.action = action
        link = (window?.screen ?? NSScreen.main)?.displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
        action = { _ in }
    }

    @objc private func tick(_ link: CADisplayLink) { action(ProcessInfo.processInfo.systemUptime) }
}

/// What the system says of this process.
enum ProcessReadings {
    /// The memory of the app in bytes, as Activity Monitor counts it.
    static var memory: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) : 0
    }

    /// The seconds of processor used by all the threads since the app started.
    static var processorTime: Double {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return 0 }
        func seconds(_ time: timeval) -> Double { Double(time.tv_sec) + Double(time.tv_usec) / 1e6 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }

    /// The size of the content of the main window, on which the cost of drawing depends.
    @MainActor static var windowSize: String {
        guard let size = window?.contentLayoutRect.size else { return "" }
        return "\(Int(size.width))×\(Int(size.height))"
    }
}
