import Foundation

/// One clock per live process instance. We never infer past use from its launch date.
struct Visits {
    private struct Session {
        var observed: Date
        var left: Date?
    }
    private var sessions: [Int: Session] = [:]
    private(set) var inFront: Int?

    mutating func start(_ id: Int, at now: Date) {
        if sessions[id] == nil { sessions[id] = Session(observed: now) }
    }
    mutating func end(_ id: Int) {
        sessions.removeValue(forKey: id)
        if inFront == id { inFront = nil }
    }
    mutating func leave(_ id: Int, at now: Date) {
        if inFront == id {
            sessions[id]?.left = now
            inFront = nil
        }
    }
    mutating func focus(_ id: Int?, at now: Date) {
        if id == inFront { return }
        if let previous = inFront { leave(previous, at: now) }
        if let id { start(id, at: now) }
        inFront = id
    }

    func times(_ id: Int, at now: Date) -> (away: TimeInterval?, minimum: TimeInterval) {
        if id == inFront { return (0, 0) }
        guard let state = sessions[id] else { return (nil, 0) }
        let duration = max(0, now.timeIntervalSince(state.left ?? state.observed))
        return (state.left == nil ? nil : duration, duration)
    }
}

