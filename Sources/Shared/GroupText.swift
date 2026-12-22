import Foundation

func photoCount(_ n: Int) -> String { "\(n.formatted()) photo\(n == 1 ? "" : "s")" }
func groupCount(_ n: Int) -> String { "\(n.formatted()) group\(n == 1 ? "" : "s")" }

/// What the groups waiting for review could free up.
struct PotentialSavings: Equatable {
    var photoCount = 0
    var byteCount: Int64 = 0
    /// False while the scan is running or sizes are still being read.
    var isComplete = false

    /// "23 likely extras, about 87 MB"
    var text: String {
        let count = "\(photoCount.formatted()) likely extra\(photoCount == 1 ? "" : "s")"
        guard byteCount > 0 else { return count }
        let size = byteCount.formatted(.byteCount(style: .file))
        return isComplete ? "\(count), about \(size)" : "\(count), \(size) so far"
    }
}

struct DaySection: Identifiable {
    let day: Date
    var groups: [SimilarGroup]
    var id: Date { day }

    var title: String {
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(date: .abbreviated, time: .omitted)
    }

    /// Expects date-sorted groups, so consecutive runs are whole days.
    static func sections(_ groups: [SimilarGroup]) -> [DaySection] {
        var result: [DaySection] = []
        for group in groups {
            let day = Calendar.current.startOfDay(for: group.photos[0].creationDate)
            if result.last?.day == day {
                result[result.count - 1].groups.append(group)
            } else {
                result.append(DaySection(day: day, groups: [group]))
            }
        }
        return result
    }
}

extension SimilarGroup {
    var isBurst: Bool { reason == "Burst" }

    func timeText(showsDate: Bool) -> String {
        let when = photos[0].creationDate.formatted(date: showsDate ? .abbreviated : .omitted, time: .shortened)
        return isBurst ? "\(when), burst" : when
    }

    /// What to keep unless the user says otherwise: the photo with the highest resolution.
    var suggestedKeep: Set<String> {
        Set([photos.max { $0.pixelArea < $1.pixelArea }?.id].compactMap { $0 })
    }

    func ignoredText(until: Date?) -> String {
        let count = photoCount(photos.count)
        guard let until else { return "\(count), forever" }
        return "\(count), until \(until.formatted(.dateTime.day().month(.abbreviated)))"
    }
}
