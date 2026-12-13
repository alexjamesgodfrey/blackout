import Foundation

enum Choice {
    case cover(DisplayID)
    case restore(DisplayID)
    case keepOnly(DisplayID)
    case replace(Set<DisplayID>)
}

/// Menu entries describe a desired result rather than a toggle. A stale Restore
/// action must never darken a display again after a timer fires.
struct Session {
    private(set) var layout = Layout([])
    private(set) var covered: Set<DisplayID> = []
    private(set) var deadline: Date?

    @discardableResult
    mutating func refresh(_ current: Layout) -> Bool {
        guard layout != current else { return false }
        clear()
        layout = current
        return true
    }

    mutating func clear() {
        covered = []
        deadline = nil
    }

    mutating func apply(_ choice: Choice, from snapshot: Layout, minutes: Int, now: Date) {
        guard layout == snapshot else { return }
        let wasEmpty = covered.isEmpty
        switch choice {
        case .cover(let id):
            guard layout.ids.contains(id) else { return }
            covered.insert(id)
        case .restore(let id):
            covered.remove(id)
        case .keepOnly(let id):
            guard layout.ids.contains(id) else { return }
            covered = layout.ids.subtracting([id])
        case .replace(let ids):
            guard ids.isSubset(of: layout.ids) else { return }
            covered = ids
        }
        if wasEmpty || covered.isEmpty { resetTimer(minutes: minutes, now: now) }
    }

    func pointerChoice(at point: CGPoint) -> Choice? {
        guard let display = layout.displays.first(where: { $0.frame.contains(point) }) else { return nil }
        return covered.contains(display.id) ? .restore(display.id) : .cover(display.id)
    }

    mutating func resetTimer(minutes: Int, now: Date) {
        deadline = covered.isEmpty || minutes <= 0 ? nil : now.addingTimeInterval(Double(minutes) * 60)
    }

    mutating func expire(at now: Date) {
        if let deadline, deadline <= now { clear() }
    }
}

struct Preferences {
    static let durations = [0, 1, 5, 15, 30, 60, 120]
    static let strengths = [100, 90, 75, 50, 25]
    let defaults: UserDefaults

    var pointerShortcut: Bool {
        get { defaults.bool(forKey: "pointerShortcut") }
        nonmutating set { defaults.set(newValue, forKey: "pointerShortcut") }
    }

    var minutes: Int {
        get {
            let value = defaults.integer(forKey: "restoreMinutes")
            return Self.durations.contains(value) ? value : 0
        }
        nonmutating set { defaults.set(newValue, forKey: "restoreMinutes") }
    }

    var strength: Int {
        get {
            let value = defaults.integer(forKey: "blackoutStrength")
            return Self.strengths.contains(value) ? value : 100
        }
        nonmutating set { defaults.set(newValue, forKey: "blackoutStrength") }
    }

    var sets: [SavedSet] {
        get {
            guard let data = defaults.data(forKey: "savedSets") else { return [] }
            return (try? JSONDecoder().decode([SavedSet].self, from: data)) ?? []
        }
        nonmutating set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: "savedSets")
            }
        }
    }
}
