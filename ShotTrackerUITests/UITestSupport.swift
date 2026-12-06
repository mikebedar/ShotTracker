import XCTest

extension XCUIApplication {
    /// A fresh, deterministic launch: in-memory store, throwaway preferences (so Today
    /// starts in list mode), stubbed RxTerms/openFDA, and optionally the demo data set.
    /// `twoZones` runs the device in Paris over demo schedules written in New York
    /// (`-deviceTimeZone`, `-demoHomeTimeZone`), for the "home · here" display.
    /// `trip` (with `twoZones`): the demo is planned on its home clocks as if the phone had
    /// just landed, with two medications on non-default travel options (`-demoTrip`).
    /// `deviceTimeZone` alone pins the device's zone (a deterministic home for new meds).
    static func launchedForTesting(seedDemoData: Bool = false, twoZones: Bool = false, trip: Bool = false, deviceTimeZone: String? = nil, arguments: [String] = []) -> XCUIApplication {
        // A previous run can leave the simulator in landscape, where the tab bar isn't a
        // tab bar any more.
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-uiTestStubNetwork"]
        if seedDemoData {
            app.launchArguments.append("-seedDemoData")
        }
        if twoZones {
            app.launchArguments += ["-deviceTimeZone", "Europe/Paris", "-demoHomeTimeZone", "America/New_York"]
            if trip { app.launchArguments.append("-demoTrip") }
        } else if let deviceTimeZone {
            app.launchArguments += ["-deviceTimeZone", deviceTimeZone]
        }
        app.launchArguments += arguments
        app.launch()
        return app
    }

    /// The tab bar button for one of the `tab.*` identifiers. The system tab bar's buttons
    /// can't carry app identifiers (they report their SF Symbol name), so this maps the
    /// identifier to the tab's title.
    func tab(_ identifier: String) -> XCUIElement {
        let titles = ["tab.today": "Today", "tab.medications": "Medications", "tab.history": "History", "tab.settings": "Settings"]
        return tabBars.buttons[titles[identifier] ?? identifier]
    }

    /// + on Medications opens the guided Add flow; this goes on to the one-page form ("Use the full form instead"),
    /// which opens in Lookup mode as it always did.
    func openFullAddForm() {
        buttons["button.addMedication"].tap()
        let fullForm = buttons["button.addMedicationFullForm"]
        XCTAssertTrue(fullForm.waitForExistence(timeout: 10))
        fullForm.tap()
    }

    /// Adds a daily medication in Manual mode and returns to the Medications list.
    func addManualMedication(named name: String) {
        tab("tab.medications").tap()
        openFullAddForm()
        segmentedControls["button.addMedicationModeSwitcher"].buttons["Manual"].tap()
        let nameField = textFields.matching(identifier: "button.saveMedication.name").firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        nameField.tap()
        nameField.typeText(name)
        saveMedication()
    }

    /// Taps Save in the edit form and, when the schedule is new or changed, Save again in
    /// the "How this schedule works" confirmation.
    func saveMedication() {
        buttons["button.saveMedication"].tap()
        let confirm = buttons["button.confirmSaveMedication"]
        if confirm.waitForExistence(timeout: 5) {
            confirm.tap()
        }
    }

    func scrollUntilHittable(_ element: XCUIElement, maxSwipes: Int = 10) -> Bool {
        for _ in 0..<maxSwipes {
            if isClear(element) { return true }
            // Slow swipes: a fast one flings a Form past rows it never builds.
            swipeUp(velocity: .slow)
        }
        return isClear(element)
    }

    /// Hittable and not under the floating tab bar. XCUITest calls a button hittable while half of it is under the
    /// tab bar and then taps its centre, inside the bar: Today's Snooze at the bottom edge recorded a Take that way
    /// (2026-12-06, Metformin's action bar at y 771–815 under a bar starting at 791).
    private func isClear(_ element: XCUIElement) -> Bool {
        guard element.exists, element.isHittable else { return false }
        // Under a sheet the tab bar still exists but isn't hittable; the sheet's own bottom bar may sit lower.
        let tabBar = tabBars.firstMatch
        guard tabBar.exists, tabBar.isHittable else { return true }
        return element.frame.maxY <= tabBar.frame.minY
    }
}
