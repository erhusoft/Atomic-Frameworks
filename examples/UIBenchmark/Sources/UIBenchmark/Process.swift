import Foundation
#if os(Windows)
import WinSDK
#else
import Darwin
#endif

/// What the process has used: its processor time and its memory.
enum ProcessUsage {
    /// Seconds of processor time of the process, user and system.
    static var processorSeconds: Double {
        #if os(Windows)
        var creation = FILETIME(), exit = FILETIME(), kernel = FILETIME(), user = FILETIME()
        guard GetProcessTimes(GetCurrentProcess(), &creation, &exit, &kernel, &user) else { return 0 }
        func seconds(_ time: FILETIME) -> Double {
            Double(UInt64(time.dwHighDateTime) << 32 | UInt64(time.dwLowDateTime)) / 10_000_000
        }
        return seconds(kernel) + seconds(user)
        #else
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ time: timeval) -> Double { Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
        #endif
    }

    /// Megabytes of memory of the process: its footprint on the Mac, its private bytes on Windows.
    static var memoryMB: Double {
        #if os(Windows)
        let length = DWORD(MemoryLayout<PROCESS_MEMORY_COUNTERS_EX>.size)
        var counters = PROCESS_MEMORY_COUNTERS_EX()
        counters.cb = length
        let taken = withUnsafeMutablePointer(to: &counters) {
            $0.withMemoryRebound(to: PROCESS_MEMORY_COUNTERS.self, capacity: 1) {
                K32GetProcessMemoryInfo(GetCurrentProcess(), $0, length)
            }
        }
        return taken ? Double(counters.PrivateUsage) / 1_048_576 : 0
        #else
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
        #endif
    }

    /// Seconds since some moment, for timing.
    static var now: Double { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000_000 }
}
