import Foundation

struct Reminder {
    private(set) var changes: [String: Date] = [:]
    private(set) var fallback: Date?
    private var announced = 0

    var oldest: Date? { fallback ?? changes.values.min() }

    mutating func observe(_ documents: [String: Bool]?, at now: Date) {
        let previous = oldest
        if let documents {
            var dirty: [String: Date] = [:]
            for (id, edited) in documents where edited {
                dirty[id] = changes[id] ?? now
            }
            changes = dirty
            fallback = nil
        } else {
            fallback = previous ?? now
        }
        if oldest != previous { announced = 0 }
    }

    mutating func acknowledge(at now: Date) {
        guard fallback != nil else { return }
        fallback = now
        changes = changes.mapValues { _ in now }
        announced = 0
    }

    func minutes(at now: Date) -> Int {
        max(0, Int(now.timeIntervalSince(oldest ?? now) / 60))
    }

    func stage(at now: Date) -> Int {
        let elapsed = minutes(at: now)
        return elapsed >= 60 ? 60 : elapsed >= 30 ? 30 : elapsed >= 20 ? 20 : elapsed >= 10 ? 10 : 0
    }

    mutating func due(at now: Date) -> Int? {
        let level = stage(at: now)
        guard level > announced else { return nil }
        announced = level
        return level
    }
}
