import XCTest

final class LetsWalkUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false }

    private func launch(_ arguments: [String]) {
        app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }
    private func text(_ id: String) -> XCUIElement { app.staticTexts[id] }
    private func wait(_ e: XCUIElement, _ label: String, _ timeout: Double = 5, line: UInt = #line) {
        let done = expectation(for: NSPredicate(format: "label CONTAINS %@", label), evaluatedWith: e)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: timeout), .completed, "\(e) never said \(label)", line: line)
    }

    func testFirstWalk() {
        launch(["-uiReset"])
        XCTAssertTrue(app.buttons["begin"].waitForExistence(timeout: 10))
        shot("1-welcome")
        app.swipeUp()
        XCTAssertTrue(app.buttons["ask-fast"].waitForExistence(timeout: 5), "first use must ask for the starting pace")
        sleep(1); shot("2-ask")
        app.buttons["ask-fast"].tap()
        sleep(1); shot("3-home")
        XCTAssertTrue(app.staticTexts["5 rounds, fast first"].exists)
        app.buttons["start"].tap()
        wait(text("pace"), "Fast")
        wait(text("left"), "29:5")
        shot("4-fast")
        app.buttons["pause"].tap()
        wait(app.buttons["pause"], "Resume")
        let held = text("left").label
        sleep(2)
        XCTAssertEqual(text("left").label, held, "pause must hold the timer")
        app.buttons["pause"].tap()
        wait(app.buttons["pause"], "Pause")
        sleep(3)
        XCTAssertNotEqual(text("left").label, held, "resume must run the timer")
        XCUIDevice.shared.press(.home)
        sleep(4); shot("5-background")
        app.activate()
        sleep(1)
        app.buttons["end"].tap()
        XCTAssertTrue(app.alerts.buttons["Keep walking"].waitForExistence(timeout: 3))
        app.alerts.buttons["Keep walking"].tap()
        sleep(1)

        // Closing the app mid-walk must offer to resume, in the original order.
        app.terminate()
        launch([])
        app.buttons["begin"].tap()
        wait(app.buttons["start"], "Resume walk")
        XCTAssertFalse(app.buttons["ask-fast"].exists, "must not ask twice")
        sleep(1); shot("6-resume")
        app.buttons["Settings"].tap()
        sleep(1); shot("7-settings")
        app.buttons["Done"].tap()
        sleep(1)
        app.buttons["start"].tap()
        wait(text("pace"), "Fast")
        wait(text("left"), "29:")
        sleep(1)
        app.buttons["end"].tap()
        app.alerts.buttons["End walk"].tap()
        wait(text("doneTitle"), "Walk ended")
    }

    func testLockScreenCountdown() {
        launch(["-uiReset"])
        app.buttons["begin"].tap()
        XCTAssertTrue(app.buttons["ask-fast"].waitForExistence(timeout: 5))
        sleep(1)
        app.buttons["ask-fast"].tap()
        sleep(1)
        app.buttons["start"].tap()
        wait(text("left"), "29:")
        XCUIDevice.shared.press(.home)
        sleep(5)
        shot("L1-island")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let round = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Round 1 of 5'")).firstMatch
        var shown = false
        for attempt in 1...4 where !shown {
            lockAndWake()
            shown = round.waitForExistence(timeout: 6)
            shot("L2-locked-\(attempt)")
            if !shown {   // a cold simulator can time out on the first drawing; opening the app asks again
                springboard.swipeUp()
                app.activate()
                sleep(8)
                XCUIDevice.shared.press(.home)
                sleep(2)
                shot("L3-island-\(attempt)")
            }
        }
        XCTAssertTrue(shown, "the countdown must show on the lock screen")
    }

    private func lockAndWake() {
        let press = NSSelectorFromString("pressLockButton")
        XCUIDevice.shared.perform(press)
        sleep(2)
        XCUIDevice.shared.perform(press)
        sleep(2)
    }

    /// A whole 30 minute walk at 30 times speed.
    func testWholeWalk() {
        launch(["-uiReset", "-walkSpeed", "30"])
        app.buttons["begin"].tap()
        XCTAssertTrue(app.buttons["ask-slow"].waitForExistence(timeout: 5))
        sleep(1)
        app.buttons["ask-slow"].tap()
        sleep(1)
        app.buttons["start"].tap()
        wait(text("pace"), "Slow", 5)
        shot("8-slow")
        wait(text("pace"), "Fast", 15)
        wait(text("pace"), "Slow", 15)
        wait(text("doneTitle"), "Walk complete", 90)
        XCTAssertTrue(app.staticTexts["That is 1 of 4 days this week."].exists)
        sleep(1); shot("9-done")
        app.buttons["done"].tap()
        wait(text("week"), "1 of 4 days this week")
        wait(app.buttons["start"], "Start walk")
    }
}
