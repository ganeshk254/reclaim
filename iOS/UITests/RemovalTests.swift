import XCTest

/// Runs against the simulator's own photo library. Add a few near-identical photos first:
/// `xcrun simctl addmedia booted <files>`. Expects a fresh install, so that setup is shown.
final class RemovalTests: XCTestCase {
    func testSetupScanMarkRelaunchAndRemove() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Deletes photos from the library, so it only runs in the simulator.")
        #else
        continueAfterFailure = false
        let app = XCUIApplication()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launch()

        app.buttons["Get Started"].tap()
        app.buttons["Continue"].tap()
        app.buttons["Continue"].tap()
        shot(app, "setup")
        app.buttons["Start Scan"].tap()

        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'photos'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 40), "a group is found")
        shot(app, "list")
        row.tap()
        let mark = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark '")).firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        shot(app, "review")
        // Marking moves straight on to the next group, then back to the list after the last.
        while mark.waitForExistence(timeout: 2) { mark.tap() }
        let remove = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Remove '")).firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))

        app.terminate()
        app.launch()
        XCTAssertTrue(remove.waitForExistence(timeout: 10), "marks survive a relaunch")
        shot(app, "relaunched")

        remove.tap()
        let confirm = springboard.buttons["Delete"]
        if confirm.waitForExistence(timeout: 8) { confirm.tap() } else { app.alerts.buttons["Delete"].tap() }
        XCTAssertTrue(remove.waitForNonExistence(timeout: 10), "marked photos are removed")
        shot(app, "removed")
        #endif
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
