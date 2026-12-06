import XCTest

/// The guided Add flow (`AddMedicationWizard`): one question a screen, and the screens fork on the answers — a
/// looked-up injection asks for the strength on the box and goes weekly (which day, any time that day, count from the
/// last dose); a twice-a-day pill asks how many times, suggests morning and evening and skipping a missed dose; keeping
/// count adds "How much". Stubbed lookup (`-uiTestStubNetwork`), so offline and deterministic.
final class AddMedicationWizardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testALookedUpInjectionGoesWeekly() throws {
        let app = XCUIApplication.launchedForTesting(deviceTimeZone: "America/New_York")
        app.tab("tab.medications").tap()
        app.buttons["button.addMedication"].tap()
        XCTAssertTrue(app.step("name").waitForExistence(timeout: 10))

        let name = app.textFields.firstMatch
        name.tap()
        name.typeText("Xyosted")
        let injectable = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Injectable'")).firstMatch
        XCTAssertTrue(injectable.waitForExistence(timeout: 10), "The stub's injectable match")
        injectable.tap()

        app.continueTo("strength")
        XCTAssertTrue(app.wizardContinue.isEnabled == false, "Continue waits for a strength")
        let pen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '75 mg/0.5 mL'")).firstMatch
        XCTAssertTrue(pen.waitForExistence(timeout: 10), "The box strength leads the pen's option")
        pen.tap()

        app.continueTo("kind")
        XCTAssertTrue(app.buttons["wizard.kind.option.injection"].isSelected, "The match's route picked Injection")

        app.continueTo("often")
        XCTAssertTrue(app.buttons["wizard.often.option.weekly"].isSelected, "An injection starts weekly")

        app.continueTo("weekdays")
        app.continueTo("when")
        XCTAssertTrue(app.buttons["wizard.when.option.anytime"].isSelected, "A weekly dose is due any time that day")

        app.continueTo("late")
        XCTAssertTrue(app.buttons["wizard.late.option.rescheduleFromLastDose"].isSelected)
        XCTAssertFalse(app.buttons["wizard.late.option.skipIfLate"].exists, "Skipping is for several a day")

        app.continueTo("reminders")
        app.continueTo("supply")
        app.continueTo("review")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '75 mg/0.5 mL'")).firstMatch.exists)

        app.wizardContinue.tap()
        XCTAssertTrue(app.staticTexts["Added Xyosted"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Xyosted"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testATwiceADayPillAsksForTimesAndSupply() throws {
        let app = XCUIApplication.launchedForTesting(deviceTimeZone: "America/New_York")
        app.tab("tab.medications").tap()
        app.buttons["button.addMedication"].tap()
        XCTAssertTrue(app.step("name").waitForExistence(timeout: 10))
        XCTAssertFalse(app.wizardContinue.isEnabled, "Continue waits for a name")

        let name = app.textFields.firstMatch
        name.tap()
        name.typeText("Zzz Pill")

        app.continueTo("kind")
        XCTAssertTrue(app.buttons["wizard.kind.option.oral"].isSelected)
        app.continueTo("often")
        XCTAssertTrue(app.buttons["wizard.often.option.daily"].isSelected)

        app.continueTo("timesADay")
        app.buttons["wizard.timesADay.option.2"].tap()

        app.continueTo("when")
        XCTAssertTrue(app.buttons["wizard.when.option.morning"].isSelected)
        XCTAssertTrue(app.buttons["wizard.when.option.evening"].isSelected)
        app.buttons["wizard.when.option.evening"].tap()
        XCTAssertFalse(app.wizardContinue.isEnabled, "Twice a day needs two times")
        app.buttons["wizard.when.option.evening"].tap()

        app.continueTo("late")
        XCTAssertTrue(app.buttons["wizard.late.option.skipIfLate"].isSelected, "Several a day skip a missed dose")

        app.continueTo("reminders")
        app.continueTo("supply")
        app.buttons["wizard.supply.option.true"].tap()
        app.continueTo("supplyAmount")
        app.continueTo("review")

        app.wizardContinue.tap()
        XCTAssertTrue(app.staticTexts["Zzz Pill"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Going back and choosing another rhythm swaps the screen after "How often?".
    @MainActor
    func testAnotherRhythmSwapsTheNextScreen() throws {
        let app = XCUIApplication.launchedForTesting(deviceTimeZone: "America/New_York")
        app.tab("tab.medications").tap()
        app.buttons["button.addMedication"].tap()
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Zzz Shot")

        app.continueTo("kind")
        app.buttons["wizard.kind.option.injection"].tap()
        app.continueTo("often")
        app.continueTo("weekdays")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.step("often").waitForExistence(timeout: 5))
        app.buttons["wizard.often.option.everyFewDays"].tap()
        app.continueTo("interval")
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Every 14 days'")).firstMatch.exists,
            "An injection every few days starts at two weeks"
        )

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["wizard.often.option.monthly"].tap()
        app.continueTo("monthDay")

        app.buttons["Cancel"].tap()
        XCTAssertFalse(app.staticTexts["Zzz Shot"].waitForExistence(timeout: 2), "Cancel adds nothing")
    }
}

private extension XCUIApplication {
    var wizardContinue: XCUIElement { buttons["button.wizardContinue"] }

    func step(_ id: String) -> XCUIElement {
        staticTexts["wizard.step.\(id)"]
    }

    /// Continue, then wait for `id`'s screen.
    func continueTo(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        wizardContinue.tap()
        XCTAssertTrue(step(id).waitForExistence(timeout: 5), "Expected the \(id) screen", file: file, line: line)
    }
}
