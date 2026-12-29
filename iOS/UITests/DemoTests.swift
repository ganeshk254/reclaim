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

        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'photos'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        pause(2.5)
        row.tap()

        let mark = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark '")).firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 10))
        pause(2)
        // Change your mind on one photo, then mark the group.
        let photo = app.buttons["photo"].firstMatch
        if photo.exists { photo.tap(); pause(1.2); photo.tap(); pause(1) }
        for _ in 0..<3 {
            guard mark.waitForExistence(timeout: 3) else { break }
            mark.tap()
            pause(1.2)
        }
        pause(3)
        #endif
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }
}
