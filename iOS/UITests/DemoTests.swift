import XCTest

/// Drives the app through sample data so it can be screen-recorded for the README.
/// Not a real test: skipped unless `TEST_RUNNER_RECORD_DEMO=1` is set. See scripts/record_demo.sh.
final class DemoTests: XCTestCase {
    func testRecordDemo() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Simulator only.")
        #else
        guard ProcessInfo.processInfo.environment["RECORD_DEMO"] != nil else { throw XCTSkip("Only runs from scripts/record_demo.sh.") }
        let app = XCUIApplication()
        app.launchEnvironment["RECLAIM_SAMPLE"] = "results"
        app.launch()

        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS 'photos'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 20))
        pause(1.8)
        // Glance down the list like a person would, then come back up.
        app.swipeUp(velocity: .slow)
        pause(0.5)
        app.swipeDown(velocity: .slow)
        pause(0.6)

        let burst = app.buttons.matching(NSPredicate(format: "label CONTAINS '5 photos'")).firstMatch
        (burst.exists ? burst : rows.firstMatch).tap()

        let mark = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark '")).firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 10))
        pause(1.2)
        // Flick through the near-identical shots, then change which one stays.
        let photo = app.buttons["photo"].firstMatch
        for _ in 0..<2 { photo.swipeLeft(velocity: .default); pause(0.7) }
        if photo.exists { photo.tap(); pause(1) }
        for _ in 0..<2 { photo.swipeRight(velocity: .default); pause(0.6) }
        if photo.exists { photo.tap(); pause(0.9) }

        for _ in 0..<3 {
            guard mark.waitForExistence(timeout: 3) else { break }
            mark.tap()
            pause(1.4)
            if photo.exists { photo.swipeLeft(velocity: .default); pause(0.5) }
        }
        pause(2)
        #endif
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }
}
