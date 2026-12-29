import AppKit
import Darwin

struct Tile {
    let id: Int
    let name: String
    let age: TimeInterval?
    let front: Bool
    var away: TimeInterval?
    var min: TimeInterval
    var guess: TimeInterval? = nil   // the likely time since it was last used, if nobody saw it
    let key: String
    let process: pid_t
    var coat = 0
    var asleep = false
    var use: AppUse? = nil
    var kind = 0
    var born: Date?
    var kept = false
    var launch: Date?
    var docked = true                // has a place in the Dock right now
    var colors = [Int]()
    static func protected(_ key:String)->Bool {
        // These system surfaces normally run outside the regular Dock list.
        ["com.apple.finder","com.apple.dock","com.apple.systemuiserver","com.apple.controlcenter","com.apple.windowmanager","com.apple.loginwindow","com.apple.windowserver"].contains(key.lowercased())
    }
    // Time since it was last used, as well as we know.
    var idle:TimeInterval? {front ? 0:away ?? guess.map{Swift.max($0,min)}}
    var guessed:Bool {!front && away==nil && guess != nil}
    var canQuit:Bool { !Self.protected(key) }
}

struct Snapshot {
    let days: Double?
    let apps: [Tile]
    let reduce: Bool
}

@MainActor
final class Inventory: NSObject {
    private let workspace = NSWorkspace.shared
    private var sessions: [NSRunningApplication: Int] = [:]
    // Some apps switch to accessory mode instead of exiting. Workspace
    // notifications alone can miss the subsequent non-Dock termination.
    private var observations=[Int:DispatchSourceProcess]()
    func watchExit(_ id:Int){
        guard observations[id]==nil,let app=app(for:id),app.processIdentifier>0 else{return}
        let source=DispatchSource.makeProcessSource(identifier:app.processIdentifier,eventMask:.exit,queue:.main)
        observations[id]=source
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self,let launch=self.sessions.first(where:{$0.value==id})?.key else{return}
                self.forget(launch)
                self.changed(false)
            }
        }
        source.resume()
    }
    private var dates: [Int: Date] = [:]
    private var counter = 0
    private var visits = Visits()
    var changed: (Bool) -> Void = { _ in }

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
            observations.removeValue(forKey:id)?.cancel()
            dates[id] = nil
            visits.end(id)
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
        changed(n.name == NSWorkspace.didActivateApplicationNotification)
    }

    private func reconcile(_ now: Date) {
        let current = Set(workspace.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated })
        // Dock policy changes and temporary list omissions are not exits.
        for app in sessions.keys where app.isTerminated { forget(app) }
        for app in current.sorted(by: { $0.processIdentifier < $1.processIdentifier }) { _ = observe(app, now) }
        visits.focus(workspace.frontmostApplication.flatMap { observe($0, now) }, at: now)
    }

    var running:[NSRunningApplication] {Array(sessions.keys)}
    func app(for id: Int) -> NSRunningApplication? {
        sessions.first { $0.value == id && !$0.key.isTerminated }?.key
    }

    func snapshot(sync:Bool=true) -> Snapshot {
        let now = Date()
        if sync {reconcile(now)}
        let apps = sessions.map { app, id -> Tile in
            let t = visits.times(id, at: now)
            let name = app.localizedName ?? Words.application
            let key = app.bundleIdentifier ?? app.bundleURL?.path ?? name
            return Tile(id:id, name:name, age:dates[id].map { max(0,now.timeIntervalSince($0)) },
                        front: visits.inFront == id, away:t.away, min:t.minimum,
                        key:key, process:app.processIdentifier, launch:dates[id],
                        docked:app.activationPolicy == .regular)
        }.sorted { $0.id < $1.id }
        return Snapshot(days:Self.bootTime().map { max(0, now.timeIntervalSince($0)/86400) },
                        apps:apps, reduce:workspace.accessibilityDisplayShouldReduceMotion)
    }
}
