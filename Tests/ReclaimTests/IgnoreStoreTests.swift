import XCTest
@testable import Reclaim

final class IgnoreStoreTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    func testGroupStaysIgnoredWhenPhotosAreRemoved() {
        var store = IgnoreStore(defaults: nil, now: now)
        store.ignore(["a", "b", "c"], until: nil)
        XCTAssertNotNil(store.entry(covering: ["a", "b"], now: now))
    }

    func testGroupReturnsWhenANewPhotoJoins() {
        var store = IgnoreStore(defaults: nil, now: now)
        store.ignore(["a", "b"], until: nil)
        XCTAssertNil(store.entry(covering: ["a", "b", "new"], now: now))
    }

    func testExpiredEntryNoLongerCovers() {
        var store = IgnoreStore(defaults: nil, now: now)
        store.ignore(["a", "b"], until: now.addingTimeInterval(60))
        XCTAssertNotNil(store.entry(covering: ["a"], now: now))
        XCTAssertNil(store.entry(covering: ["a"], now: now.addingTimeInterval(61)))
    }

    func testStopIgnoringClearsEntry() {
        var store = IgnoreStore(defaults: nil, now: now)
        store.ignore(["a", "b"], until: nil)
        store.stopIgnoring(["a", "b"])
        XCTAssertNil(store.entry(covering: ["a", "b"], now: now))
    }

    func testNewIgnoreReplacesOlderEntryAboutSamePhotos() {
        var store = IgnoreStore(defaults: nil, now: now)
        store.ignore(["a"], until: now.addingTimeInterval(10))
        store.ignore(["a", "b"], until: nil)
        XCTAssertEqual(store.entries.count, 1)
    }

    func testEntriesPersistAndExpiredOnesAreDroppedOnLoad() throws {
        let suite = "reclaim.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        var store = IgnoreStore(defaults: defaults, now: now)
        store.ignore(["keep"], until: nil)
        store.ignore(["gone"], until: now.addingTimeInterval(10))

        let later = now.addingTimeInterval(3600)
        let reloaded = IgnoreStore(defaults: defaults, now: later)
        XCTAssertNotNil(reloaded.entry(covering: ["keep"], now: later))
        XCTAssertNil(reloaded.entry(covering: ["gone"], now: later))
    }

    func testIgnoreDurationEnds() throws {
        XCTAssertNil(IgnoreDuration.forever.end(from: now))
        let week = try XCTUnwrap(IgnoreDuration.week.end(from: now))
        XCTAssertEqual(week.timeIntervalSince(now), 7 * 86_400, accuracy: 3_700)
    }
}
