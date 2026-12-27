import AppKit
import Darwin

struct Tile: Encodable {
    let id: Int
    let name: String
    let age: TimeInterval?
    let front: Bool
    let away: TimeInterval?
    let min: TimeInterval
    let icon: String?
}

struct Snapshot: Encodable {
    let days: Double?
    let apps: [Tile]
    let reduce: Bool
}

@MainActor
final class Inventory: NSObject {
    private let workspace = NSWorkspace.shared
    private var sessions: [NSRunningApplication: Int] = [:]
    private var dates: [Int: Date] = [:]
    private var counter = 0
    private var visits = Visits()
    private var sent = Set<Int>()
    var changed: () -> Void = {}

    static func bootTime() -> Date? {
        var value = timeval()
        var n = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &value, &n, nil, 0) == 0, value.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: Double(value.tv_sec))
    }

    private func birthday(_ app: NSRunningApplication) -> Date? {
        if let launched = app.launchDate { return launched }
        // LaunchServices may not have started this executable.
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard app.processIdentifier > 0,
              proc_pidinfo(app.processIdentifier, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_start_tvsec > 0 else { return nil }
        return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec)/1e6)
    }

    private func observe(_ app: NSRunningApplication, _ now: Date) -> Int? {
        guard app.activationPolicy == .regular, !app.isTerminated,
              app != NSRunningApplication.current else { return nil }
        if let id = sessions[app] { return id }
        counter += 1
        sessions[app] = counter
        dates[counter] = birthday(app)
        visits.start(counter, at: now)
        return counter
    }

    private func forget(_ app: NSRunningApplication) {
        if let id = sessions.removeValue(forKey: app) {
            dates[id] = nil
            visits.end(id)
            sent.remove(id)
        }
    }

    func begin() {
        let center = workspace.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification,
                     NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(event(_:)), name: name, object: nil)
        }
        reconcile(Date())
    }

    @objc private func event(_ n: Notification) {
        let now = Date()
        if let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
            switch n.name {
            case NSWorkspace.didTerminateApplicationNotification: forget(app)
            case NSWorkspace.didDeactivateApplicationNotification:
                if let id = sessions[app] { visits.leave(id, at: now) }
            case NSWorkspace.didActivateApplicationNotification:
                visits.focus(observe(app, now), at: now)
            default: _ = observe(app, now)
            }
        } else { reconcile(now) }
        changed()
    }

    private func reconcile(_ now: Date) {
        let current = Set(workspace.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated })
        for app in sessions.keys where !current.contains(app) { forget(app) }
        for app in current { _ = observe(app, now) }
        visits.focus(workspace.frontmostApplication.flatMap { observe($0, now) }, at: now)
    }

    func app(for id: Int) -> NSRunningApplication? {
        sessions.first { $0.value == id && !$0.key.isTerminated }?.key
    }

    private func bitmap(_ app: NSRunningApplication) -> String? {
        guard let image = app.icon ?? NSImage(named: NSImage.applicationIconName),
              let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 144, pixelsHigh: 144,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        image.draw(in: NSRect(x: 0, y: 0, width: 144, height: 144))
        NSGraphicsContext.restoreGraphicsState()
        guard let data = bitmap.representation(using: .png, properties: [:]) else { return nil }
        return "data:image/png;base64," + data.base64EncodedString()
    }

    func resetIcons() { sent.removeAll() }
    func snapshot() -> Snapshot {
        let now = Date()
        reconcile(now)
        let apps = sessions.map { app, id in
            let t = visits.times(id, at: now)
            let icon = sent.contains(id) ? nil : bitmap(app)
            if icon != nil { sent.insert(id) }
            return Tile(id: id, name: app.localizedName ?? "Application",
                        age: dates[id].map { max(0, now.timeIntervalSince($0)) },
                        front: visits.inFront == id, away: t.away, min: t.minimum, icon: icon)
        }
        return Snapshot(days: Self.bootTime().map { max(0, now.timeIntervalSince($0)/86400) },
                        apps: apps, reduce: workspace.accessibilityDisplayShouldReduceMotion)
    }
}

