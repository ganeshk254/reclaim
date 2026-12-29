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
        pause(2.2)
        // The friends' burst: four takes of one moment.
        rows.firstMatch.tap()

        let mark = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark '")).firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 10))
        let photo = app.buttons["photo"].firstMatch
        pause(1.4)
        // Look back at the blink, then at the take where someone's looking away, then settle on the keeper.
        photo.swipeRight(velocity: .default); pause(1.3)
        photo.swipeLeft(velocity: .default); pause(0.5)
        photo.swipeLeft(velocity: .default); pause(1.3)
        photo.swipeRight(velocity: .default); pause(1.5)
        mark.tap()
        pause(0.15)
        // Marking jumps to the next group; head back to the list to show it's queued, not deleted.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        pause(2.2)
        #endif
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }
}
