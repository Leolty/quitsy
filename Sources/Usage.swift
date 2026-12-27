import Foundation
import Darwin

/// Observations represent a running process, identified by its PID and kernel birth tick.
struct ProcessSample {
    let birth: UInt64
    let footprint: UInt64
    let ticks: UInt64

    static func read(_ pid: pid_t) -> ProcessSample? {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) { p in
            p.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
            }
        }
        guard result == 0 else { return nil }
        return Self(birth: info.ri_proc_start_abstime, footprint: info.ri_phys_footprint,
                    ticks: info.ri_user_time &+ info.ri_system_time)
    }
    static func children(_ pid: pid_t) -> [pid_t] {
        var buffer = [pid_t](repeating: 0, count: 64)
        while true {
            let count = buffer.withUnsafeMutableBytes { bytes in
                Int(proc_listchildpids(pid, bytes.baseAddress, Int32(bytes.count)))
            }
            if count <= 0 { return [] }
            if count < buffer.count || buffer.count >= 8192 {
                return buffer.prefix(count).filter { $0 > 0 }
            }
            buffer = [pid_t](repeating: 0, count: buffer.count*2)
        }
    }
}

struct AppUse: Encodable {
    let id: Int
    let ram: UInt64?
    let cpu: Double?
    let processes: Int
    let incomplete: Bool
}

struct Readings: Encodable {
    let readings: [AppUse]
    let memory: UInt64
    let cores: Int
}

/// Access from one sampling queue only. Registered app roots are boundaries,
/// even when one app launched another.
final class UsageSampler: @unchecked Sendable {
    private var previous: [pid_t: ProcessSample] = [:]
    private var time: UInt64?
    func reset() { previous = [:]; time = nil }

    func collect(_ roots: [Int: pid_t], now: UInt64 = mach_absolute_time(),
                 read: (pid_t) -> ProcessSample? = ProcessSample.read,
                 children: (pid_t) -> [pid_t] = ProcessSample.children) -> Readings {
        let interval = time.flatMap { now > $0 ? now - $0 : nil }
        var current: [pid_t: ProcessSample] = [:]
        let reserved = Set(roots.values)
        var claimed = Set<pid_t>()
        var readings: [AppUse] = []
        for (id, root) in roots.sorted(by: { $0.key < $1.key }) {
            var stack = [root]
            var bytes: UInt64 = 0, ticks: UInt64 = 0
            var count = 0, measured = 0
            var partial = false
            while let pid = stack.popLast() {
                guard pid > 0, claimed.insert(pid).inserted else { continue }
                guard let value = read(pid) else { partial = true; continue }
                current[pid] = value
                count += 1
                bytes += value.footprint
                if let last = previous[pid], last.birth == value.birth, value.ticks >= last.ticks {
                    ticks += value.ticks - last.ticks
                    measured += 1
                } else if let time, value.birth >= time && value.birth <= now {
                    ticks += value.ticks
                    measured += 1
                }
                for child in children(pid) where !reserved.contains(child) { stack.append(child) }
            }
            // Both counters use the same Mach timebase. One busy core reads 100%.
            let cpu: Double? = interval.flatMap { measured == 0 ? nil : Double(ticks)*100/Double($0) }
            readings.append(AppUse(id:id, ram: count > 0 ? bytes : nil, cpu:cpu, processes:count,
                                   incomplete:partial || (interval != nil && measured<count)))
        }
        previous = current
        time = now
        return Readings(readings:readings, memory:ProcessInfo.processInfo.physicalMemory,
                        cores:ProcessInfo.processInfo.activeProcessorCount)
    }
}
