import Foundation

// Inventory assigns a distinct id to each launch, including two copies of one app.
// A request lives for that launch. Only protection follows the app across launches.
@MainActor final class Requests {
    struct Request {
        let tile:Tile
        let started:TimeInterval
        var slow:Bool {ProcessInfo.processInfo.systemUptime-started >= Double(Cord.patience)}
    }
    enum Result {case exited(Tile),background(Tile)}
    private(set) var pending=[Int:Request]()
    // Offered again for an hour. After that it is only clutter.
    static let memory:TimeInterval=3600
    private var left=[(tile:Tile,at:TimeInterval)]()
    var recent:[Tile] {left.filter{Self.now-$0.at<Self.memory}.map(\.tile)}
    private static var now:TimeInterval {ProcessInfo.processInfo.systemUptime}
    private(set) var background=[Int:Tile]()
    private let defaults:UserDefaults?
    private var locks:Set<String>
    private static let key="ProtectedApplications"

    init(defaults:UserDefaults?=nil) {
        self.defaults=defaults
        locks=Set(defaults?.stringArray(forKey:Self.key) ?? [])
    }
    func locked(_ a:Tile)->Bool {locks.contains(a.key)}
    func toggle(_ a:Tile) {
        if !locks.insert(a.key).inserted {locks.remove(a.key)}
        defaults?.set(locks.sorted(),forKey:Self.key)
    }
    func begin(_ a:Tile) {
        pending[a.id]=Request(tile:a,started:ProcessInfo.processInfo.systemUptime)
    }
    func failed(_ id:Int) {pending[id]=nil}
    func reopened(_ id:Int) {left.removeAll{$0.tile.id==id}}

    // This must be the entire session snapshot, before Dock, user and wall limits.
    @discardableResult func observe(_ apps:[Tile])->[Result] {
        guard !pending.isEmpty || !background.isEmpty || !left.isEmpty else{return []}
        let live=Dictionary(uniqueKeysWithValues:apps.map{($0.id,$0)})
        var results=[Result]()
        let keys=Set(apps.map(\.key))
        left.removeAll{keys.contains($0.tile.key) || Self.now-$0.at>=Self.memory}
        for (id,a) in background {
            if let now=live[id] {
                if now.docked {background[id]=nil}
            }else{
                background[id]=nil
                results.append(.exited(a))
            }
        }
        for request in pending.values.sorted(by:{$0.started<$1.started}) {
            let a=request.tile
            if let now=live[a.id] {
                if now.docked {continue}
                background[a.id]=a
                results.append(.background(a))
            }else{results.append(.exited(a))}
            pending[a.id]=nil
        }
        for case let .exited(a) in results where !keys.contains(a.key) {
            left.removeAll{$0.tile.key==a.key}
            left.insert((a,Self.now),at:0)
        }
        left=Array(left.prefix(4))
        return results
    }
}
