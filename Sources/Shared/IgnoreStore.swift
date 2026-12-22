import Foundation

enum IgnoreDuration: CaseIterable, Identifiable {
    case week, month, forever
    var id: Self { self }

    var title: String {
        switch self {
        case .week: "For a Week"
        case .month: "For a Month"
        case .forever: "Forever"
        }
    }

    /// `nil` means the ignore never ends.
    func end(from date: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .week: calendar.date(byAdding: .weekOfYear, value: 1, to: date)
        case .month: calendar.date(byAdding: .month, value: 1, to: date)
        case .forever: nil
        }
    }
}

struct IgnoredEntry: Codable, Equatable {
    let photoIDs: Set<String>
    let until: Date?

    func isActive(at date: Date) -> Bool { until.map { $0 > date } ?? true }
}

/// Remembers ignored groups between launches, by the photos they contained. Groups are rebuilt
/// on every scan, so a group counts as ignored while all of its photos belong to one entry:
/// losing photos keeps it ignored, gaining a new one brings it back for review.
struct IgnoreStore {
    private static let key = "ignoredGroups"
    private let defaults: UserDefaults?
    private(set) var entries: [IgnoredEntry] = []

    /// Pass `nil` to keep entries in memory only.
    init(defaults: UserDefaults?, now: Date = Date()) {
        self.defaults = defaults
        if let data = defaults?.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([IgnoredEntry].self, from: data) {
            entries = saved.filter { $0.isActive(at: now) }
        }
    }

    func entry(covering photoIDs: Set<String>, now: Date = Date()) -> IgnoredEntry? {
        entries.first { $0.isActive(at: now) && photoIDs.isSubset(of: $0.photoIDs) }
    }

    mutating func ignore(_ photoIDs: Set<String>, until: Date?) {
        // The new entry replaces any older one about the same photos.
        entries.removeAll { $0.photoIDs.isSubset(of: photoIDs) }
        entries.append(IgnoredEntry(photoIDs: photoIDs, until: until))
        save()
    }

    mutating func stopIgnoring(_ photoIDs: Set<String>) {
        entries.removeAll { photoIDs.isSubset(of: $0.photoIDs) }
        save()
    }

    private func save() {
        guard let defaults, let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
