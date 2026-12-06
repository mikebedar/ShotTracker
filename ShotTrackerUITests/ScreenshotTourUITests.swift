import XCTest

/// Walks every screen over the demo data and writes one PNG per screen to the folder in
/// `TEST_RUNNER_SCREENSHOT_DIR` (set it in the environment of `xcodebuild test`). Skipped
/// when the variable isn't set, so the normal suite never writes files.
final class ScreenshotTourUITests: XCTestCase {
    private var directory: URL?

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard let path = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("SCREENSHOT_DIR not set")
        }
        directory = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: directory!, withIntermediateDirectories: true)
    }

    /// XCUITest's own screenshots come back rotated and cropped on the iOS 27 simulator,
    /// so the host takes them: the test drops a request file and waits for the PNG that
    /// a `simctl io … screenshot` loop on the Mac writes in reply.
    private func shoot(_ app: XCUIApplication, _ name: String) {
        guard let directory else { return }
        let png = directory.appendingPathComponent("\(name).png")
        let request = directory.appendingPathComponent("\(name).request")
        try? FileManager.default.removeItem(at: png)
        FileManager.default.createFile(atPath: request.path, contents: nil)
        let deadline = Date().addingTimeInterval(30)
        while !FileManager.default.fileExists(atPath: png.path), Date() < deadline {
            Thread.sleep(forTimeInterval: 0.25)
        }
        Thread.sleep(forTimeInterval: 0.3)
    }

    @MainActor
    func testTour() throws {
        // SCREENSHOT_APPEARANCE=light|dark shoots the tour in one appearance (Atelier's transient override).
        let appearance = ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"].map { ["-atelierAppearance", $0] } ?? []
        let app = XCUIApplication.launchedForTesting(seedDemoData: true, arguments: appearance)
        let suffix = ProcessInfo.processInfo.environment["SCREENSHOT_SUFFIX"] ?? ""
        func shot(_ name: String) { shoot(app, name + suffix) }

        XCTAssertTrue(app.tab("tab.today").waitForExistence(timeout: 15))
        sleep(1)
        shot("01-today-top")
        app.swipeUp()
        shot("02-today-middle")
        app.swipeUp()
        app.swipeUp()
        shot("03-today-bottom")

        app.segmentedControls["button.todayViewModeSwitcher"].buttons["Calendar"].tap()
        sleep(1)
        shot("04-today-calendar")
        app.segmentedControls["button.todayViewModeSwitcher"].buttons["List"].tap()

        app.tab("tab.medications").tap()
        sleep(1)
        shot("05-medications")
        let metformin = app.staticTexts["Metformin"].firstMatch
        _ = app.scrollUntilHittable(metformin)
        metformin.tap()
        sleep(1)
        shot("06-medication-detail")
        let scheduled = app.staticTexts["Scheduled doses"].firstMatch
        _ = app.scrollUntilHittable(scheduled)
        scheduled.tap()
        sleep(1)
        shot("07-scheduled-doses")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let history = app.staticTexts["History"].firstMatch
        _ = app.scrollUntilHittable(history)
        history.tap()
        sleep(1)
        shot("08-medication-history")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Edit"].tap()
        sleep(1)
        shot("09-edit-top")
        app.swipeUp()
        shot("10-edit-schedule")
        app.swipeUp()
        app.swipeUp()
        shot("11-edit-reminders")
        app.buttons["Cancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let prednisone = app.staticTexts["Prednisone"].firstMatch
        _ = app.scrollUntilHittable(prednisone)
        prednisone.tap()
        sleep(1)
        shot("12-phased-detail")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.openFullAddForm()
        sleep(1)
        let search = app.textFields["field.medicationSearch"]
        if search.waitForExistence(timeout: 5) {
            search.tap()
            search.typeText("furosemide")
            _ = app.buttons.matching(identifier: "row.medicationLookupResult").firstMatch.waitForExistence(timeout: 5)
            shot("13-add-lookup")
        }
        app.buttons["Cancel"].tap()

        // The guided Add flow, one shot a step: a looked-up oral match (stubbed), then Continue with each
        // step's defaults (picking the first option where a step waits for one) up to the review.
        app.buttons["button.addMedication"].tap()
        let wizardName = app.textFields.firstMatch
        if wizardName.waitForExistence(timeout: 10) {
            wizardName.tap()
            wizardName.typeText("Metformin")
            _ = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Oral'")).firstMatch.waitForExistence(timeout: 10)
            shot("13b-wizard-01")
            app.buttons.matching(NSPredicate(format: "label CONTAINS 'Oral'")).firstMatch.tap()
            let next = app.buttons["button.wizardContinue"]
            for step in 2...12 {
                guard next.waitForExistence(timeout: 5) else { break }
                if !next.isEnabled {
                    let option = app.buttons.matching(NSPredicate(format: "identifier CONTAINS '.option.'")).firstMatch
                    if option.exists { option.tap() }
                }
                let wasReview = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'How this schedule works'")).firstMatch.exists
                if wasReview { break }
                next.tap()
                sleep(1)
                shot(String(format: "13b-wizard-%02d", step))
            }
            app.buttons["Cancel"].firstMatch.tap()
        }

        app.tab("tab.history").tap()
        sleep(1)
        shot("14-history")

        app.tab("tab.settings").tap()
        sleep(1)
        shot("15-settings")
        app.swipeUp()
        shot("16-settings-bottom")
    }

    /// The screens the 2026-10-23 decisions changed, with the device in Paris over demo
    /// schedules written in New York, and a snooze on Metformin.
    @MainActor
    func testDecisionsTour() throws {
        let app = XCUIApplication.launchedForTesting(seedDemoData: true, twoZones: true)
        let suffix = ProcessInfo.processInfo.environment["SCREENSHOT_SUFFIX"] ?? ""
        func shot(_ name: String) { shoot(app, name + suffix) }

        XCTAssertTrue(app.tab("tab.today").waitForExistence(timeout: 15))
        sleep(1)
        shot("d01-today-two-zones")
        app.swipeUp()
        shot("d02-today-two-zones-more")
        for _ in 0..<4 { app.swipeDown() }

        let snooze = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'button.snoozeDose.'")).firstMatch
        if app.scrollUntilHittable(snooze) {
            snooze.tap()
            sleep(3)  // let the toast go
            for _ in 0..<4 { app.swipeDown() }
            let footer = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Snoozed 20 min'")).firstMatch
            _ = app.scrollUntilHittable(footer)
            shot("d03-today-snoozed")
        }

        app.segmentedControls["button.todayViewModeSwitcher"].buttons["Calendar"].tap()
        sleep(1)
        shot("d04-calendar-two-zones")
        app.segmentedControls["button.todayViewModeSwitcher"].buttons["List"].tap()

        app.tab("tab.medications").tap()
        sleep(1)
        shot("d05-medications-two-zones")
        let metformin = app.staticTexts["Metformin"].firstMatch
        _ = app.scrollUntilHittable(metformin)
        metformin.tap()
        sleep(1)
        shot("d06-detail-home-zone")
        let scheduled = app.staticTexts["Scheduled doses"].firstMatch
        _ = app.scrollUntilHittable(scheduled)
        scheduled.tap()
        sleep(1)
        shot("d07-scheduled-snoozed")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let history = app.staticTexts["History"].firstMatch
        _ = app.scrollUntilHittable(history)
        history.tap()
        sleep(1)
        shot("d08-medication-history-snoozed")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["Edit"].tap()
        let zoneRow = app.descendants(matching: .any).matching(identifier: "row.homeTimeZone").firstMatch
        _ = app.scrollUntilHittable(zoneRow)
        shot("d09-edit-home-zone")
        zoneRow.tap()
        sleep(1)
        shot("d10-time-zone-picker")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Cancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.tab("tab.history").tap()
        sleep(1)
        shot("d11-history-snoozed")

        app.tab("tab.settings").tap()
        let zones = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Paris (Central European Time)'")).firstMatch
        _ = app.scrollUntilHittable(zones)
        app.swipeUp()
        sleep(1)
        shot("d12-settings-time-zones")
    }

    /// Atelier's presenter toasts: Take with Undo where ShotTracker puts them (above the tab bar) and at the top
    /// (Atelier's iPhone default, `-toastPlacement top`), and the canary theme (what ignores the theme stands out).
    @MainActor
    func testAtelierTour() throws {
        let suffix = ProcessInfo.processInfo.environment["SCREENSHOT_SUFFIX"] ?? ""
        for (name, arguments) in [("a01-toast-bottom", [String]()), ("a02-toast-top", ["-toastPlacement", "top"])] {
            let app = XCUIApplication.launchedForTesting(seedDemoData: true, arguments: arguments)
            let take = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'button.takeDose.'")).firstMatch
            XCTAssertTrue(take.waitForExistence(timeout: 15))
            take.tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Marked '")).firstMatch.waitForExistence(timeout: 5))
            shoot(app, name + suffix)
            app.terminate()
        }
        let canary = XCUIApplication.launchedForTesting(seedDemoData: true, arguments: ["-atelierTheme", "canary"])
        XCTAssertTrue(canary.tab("tab.today").waitForExistence(timeout: 15))
        sleep(1)
        shoot(canary, "a03-canary-today" + suffix)
        canary.tab("tab.medications").tap()
        sleep(1)
        shoot(canary, "a04-canary-medications" + suffix)
        canary.tab("tab.history").tap()
        sleep(1)
        shoot(canary, "a05-canary-history" + suffix)
        canary.tab("tab.settings").tap()
        sleep(1)
        shoot(canary, "a06-canary-settings" + suffix)
        canary.terminate()

        // ShotTracker's theme: Settings → Appearance, the refill sheet, a card's swipe actions.
        let app = XCUIApplication.launchedForTesting(seedDemoData: true)
        let take = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'button.takeDose.'")).firstMatch
        XCTAssertTrue(take.waitForExistence(timeout: 15))
        print("TAKE-TRAITS selected=\(take.isSelected) label=\(take.label)")
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'row.scheduledDose.'")).firstMatch
        card.swipeLeft()
        sleep(1)
        shoot(app, "a07-swipe-skip" + suffix)
        app.swipeDown()
        sleep(1)
        card.swipeRight()
        sleep(1)
        shoot(app, "a08-swipe-take" + suffix)
        app.tab("tab.settings").tap()
        let appearance = app.staticTexts["Appearance"].firstMatch
        _ = app.scrollUntilHittable(appearance, maxSwipes: 15)
        sleep(1)
        shoot(app, "a09-settings-appearance" + suffix)
        app.swipeUp()
        sleep(1)
        shoot(app, "a10-settings-appearance-more" + suffix)
        app.tab("tab.medications").tap()
        app.staticTexts["Lisinopril"].firstMatch.tap()
        let refill = app.buttons["Log refill"]
        if app.scrollUntilHittable(refill) {
            refill.tap()
            sleep(1)
            shoot(app, "a11-refill-sheet" + suffix)
        }
    }
}
