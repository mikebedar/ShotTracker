import Foundation
import Testing
@testable import ShotTracker

/// The guided Add flow's model (`AddMedicationPlan`): which screens each answer leads to, the defaults each branch
/// suggests, and that an answer the person set stops following the others.
@MainActor
@Suite struct AddMedicationPlanTests {
    /// Sunday 2026-12-06, New York.
    private static let newYork = TimeZone(identifier: "America/New_York")!
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = newYork
        return calendar
    }

    private static let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 10))!

    private func plan() -> AddMedicationPlan {
        AddMedicationPlan(today: Self.today, calendar: Self.calendar, homeTimeZone: Self.newYork)
    }

    private func result(route: String, variants: [String]) -> MedicationLookupResult {
        MedicationLookupResult(
            displayName: "Xyosted",
            canonicalName: "XYOSTED",
            routeSummary: route,
            rxNormCode: "100",
            variants: variants.enumerated().map { MedicationVariant(strengthAndForm: $1, rxcui: "10\($0 + 1)") }
        )
    }

    // MARK: - Forks

    @Test func aPillStartsAsOnceADayInTheMorning() {
        let plan = plan()
        #expect(plan.steps == [.name, .kind, .often, .timesADay, .when, .late, .reminders, .supply, .review])
        #expect(plan.rhythm == .daily)
        #expect(plan.draft.frequency == .daily)
        #expect(plan.draft.timings.map(\.kind) == [.morning])
        #expect(plan.draft.missedDosePolicy == .keepToSchedule)
    }

    @Test func anInjectionStartsAsOnceAWeekAnyTimeThatDay() {
        var plan = plan()
        plan.setKind(.injection)
        #expect(plan.rhythm == .weekly)
        #expect(plan.steps == [.name, .kind, .often, .weekdays, .when, .late, .reminders, .supply, .review])
        #expect(plan.draft.frequency == .weekly)
        #expect(plan.draft.weekdays == [1], "today, a Sunday")
        #expect(plan.draft.timings.map(\.kind) == [.anytime])
        #expect(plan.draft.missedDosePolicy == .rescheduleFromLastDose)
        #expect(plan.draft.minimumIntervalDays == 3)
        #expect(plan.lateOptions == [.rescheduleFromLastDose, .keepToSchedule])
        #expect(plan.singleSlotOptions.first == .anytime)
    }

    @Test(arguments: [
        (AddMedicationPlan.Rhythm.daily, AddMedicationPlan.Step.timesADay),
        (.weekly, .weekdays),
        (.everyFewDays, .interval),
        (.monthly, .monthDay),
        (.cycle, .cycle),
    ])
    func eachRhythmHasItsOwnNextScreen(rhythm: AddMedicationPlan.Rhythm, next: AddMedicationPlan.Step) {
        var plan = plan()
        plan.setRhythm(rhythm)
        let often = plan.steps.firstIndex(of: .often)!
        #expect(plan.steps[often + 1] == next)
        let others = AddMedicationPlan.Rhythm.allCases.map(\.detailStep).filter { $0 != next }
        #expect(plan.steps.allSatisfy { !others.contains($0) }, "only this rhythm's screen")
        #expect(plan.draft.frequency == rhythm.frequency)
    }

    @Test func trackingSupplyAddsTheAmountScreen() {
        var plan = plan()
        #expect(!plan.steps.contains(.supplyAmount))
        plan.setTracksSupply(true)
        #expect(plan.steps.suffix(3) == [.supply, .supplyAmount, .review])
        plan.setTracksSupply(false)
        #expect(!plan.steps.contains(.supplyAmount))
    }

    @Test func aMatchWithSeveralStrengthsAsksWhichOne() {
        var plan = plan()
        plan.setName("Xyosted")
        plan.setLookupResult(result(route: "Injectable", variants: ["10 mg/ml Sol", "150 mg/ml Auto-Injector 0.5 ml"]))
        #expect(plan.steps[1] == .strength)
        #expect(plan.blocker(for: .strength) != nil)
        #expect(plan.draft.kind == .injection, "the route suggests the kind")
        #expect(plan.rhythm == .weekly, "and the kind the rhythm")

        let pen = plan.lookupResult!.variants[1]
        plan.chooseStrength(pen, boxText: "75 mg/0.5 mL")
        #expect(plan.blocker(for: .strength) == nil)
        #expect(plan.draft.selectedStrengthAndForm == "75 mg/0.5 mL (150 mg/ml Auto-Injector 0.5 ml)")
        #expect(plan.draft.normalizedMedicationCode == "102")
        #expect(plan.draft.canonicalName == "XYOSTED")
    }

    @Test func aMatchWithOneStrengthSkipsTheStrengthScreen() {
        var plan = plan()
        plan.setName("Lisinopril")
        plan.setLookupResult(result(route: "Oral Pill", variants: ["10 mg Tab"]))
        #expect(!plan.steps.contains(.strength))
        #expect(plan.draft.selectedStrengthAndForm == "10 mg Tab")
        #expect(plan.draft.kind == .oral)
    }

    @Test func notListedAddsItWithoutAStrength() {
        var plan = plan()
        plan.setLookupResult(result(route: "Oral Pill", variants: ["20 mg Tab", "40 mg Tab"]))
        plan.chooseStrength(nil, boxText: nil)
        #expect(plan.blocker(for: .strength) == nil)
        #expect(plan.draft.selectedStrengthAndForm == nil)
        #expect(plan.draft.normalizedMedicationCode == "100")
    }

    @Test func goingBackToTheTypedNameDropsTheMatch() {
        var plan = plan()
        plan.setLookupResult(result(route: "Injectable", variants: ["a", "b"]))
        plan.setLookupResult(nil)
        #expect(!plan.steps.contains(.strength))
        #expect(plan.draft.canonicalName.isEmpty)
        #expect(plan.draft.normalizedMedicationCode.isEmpty)
    }

    // MARK: - Defaults per branch

    @Test(arguments: [
        (2, [TimingAnchorKind.morning, .evening]),
        (3, [.morning, .noon, .evening]),
        (4, [.morning, .noon, .evening, .bedtime]),
    ])
    func severalADaySuggestsTimesAndSkipsAMissedDose(count: Int, kinds: [TimingAnchorKind]) {
        var plan = plan()
        plan.setTimesADay(count)
        #expect(plan.isSeveralADay)
        #expect(plan.draft.timings.map(\.kind) == kinds)
        #expect(plan.draft.missedDosePolicy == .skipIfLate)
        #expect(plan.draft.supplyLowThreshold == 7 * count)
        #expect(plan.blocker(for: .when) == nil)
    }

    @Test func pickingTheWrongNumberOfTimesHoldsContinue() {
        var plan = plan()
        plan.setTimesADay(2)
        plan.setSlots([.morning])
        #expect(plan.blocker(for: .when) != nil)
        plan.setSlots([.noon, .morning])
        #expect(plan.blocker(for: .when) == nil)
        #expect(plan.draft.timings.map(\.kind) == [.morning, .noon], "in the day's order")
    }

    @Test func aNewCountStartsTheTimesAgain() {
        var plan = plan()
        plan.setTimesADay(2)
        plan.setSlots([.noon, .bedtime])
        plan.setTimesADay(3)
        #expect(plan.draft.timings.map(\.kind) == [.morning, .noon, .evening])
    }

    @Test func everyFewDaysDefaultsByKind() {
        var pill = plan()
        pill.setRhythm(.everyFewDays)
        #expect(pill.draft.intervalDays == 2)
        #expect(pill.draft.missedDosePolicy == .keepToSchedule)
        #expect(pill.draft.minimumIntervalDays == 1)

        var shot = plan()
        shot.setKind(.injection)
        shot.setRhythm(.everyFewDays)
        #expect(shot.draft.intervalDays == 14)
        #expect(shot.draft.missedDosePolicy == .rescheduleFromLastDose)
        #expect(shot.draft.minimumIntervalDays == 7)
        #expect(shot.draft.unitsPerContainer == 2)
    }

    @Test func aCycleStartsAt21On7Off() {
        var plan = plan()
        plan.setRhythm(.cycle)
        #expect(plan.draft.cycleOnDays == 21)
        #expect(plan.draft.cycleOffDays == 7)
        #expect(plan.lateOptions == [.keepToSchedule, .skipIfLate])
    }

    @Test func monthlyIsOnTodaysDate() {
        var plan = plan()
        plan.setKind(.injection)
        plan.setRhythm(.monthly)
        #expect(plan.draft.dayOfMonth == 6)
        #expect(plan.draft.minimumIntervalDays == 14)
        #expect(plan.draft.recurrenceRule.frequency == .monthly)
    }

    @Test func aSpecificTimeStartsAtNine() {
        var plan = plan()
        plan.setSlot(.exactTime)
        #expect(plan.draft.timings.first?.exactTime == ClockTime(hour: 9, minute: 0))
        plan.setExactTime(ClockTime(hour: 7, minute: 30))
        plan.setSlot(.exactTime)
        #expect(plan.draft.timings.first?.exactTime == ClockTime(hour: 7, minute: 30), "picking it again keeps the time")
    }

    @Test func injectionsStayOnHomeTimeWhenTravelling() {
        var plan = plan()
        plan.setKind(.injection)
        #expect(plan.draft.travelPolicy == .staysOnHome)
    }

    // MARK: - Answers the person set stop following

    @Test func aChosenRhythmSurvivesAChangeOfKind() {
        var plan = plan()
        plan.setRhythm(.monthly)
        plan.setKind(.injection)
        #expect(plan.rhythm == .monthly)
        plan.setKind(.oral)
        #expect(plan.rhythm == .monthly)
    }

    @Test func aChosenTimeSurvivesAChangeOfKind() {
        var plan = plan()
        plan.setSlot(.evening)
        plan.setKind(.injection)
        #expect(plan.draft.timings.map(\.kind) == [.evening])
    }

    @Test func aChosenLatePolicyStaysWhileItIsOffered() {
        var plan = plan()
        plan.setRhythm(.weekly)
        plan.setMissedDosePolicy(.rescheduleFromLastDose)
        plan.setKind(.injection)
        plan.setKind(.oral)
        #expect(plan.draft.missedDosePolicy == .rescheduleFromLastDose)
        plan.setRhythm(.daily)
        #expect(plan.draft.missedDosePolicy == .keepToSchedule, "daily doesn't offer it: back to the suggestion")
    }

    @Test func chosenAmountsSurviveAChangeOfRhythm() {
        var plan = plan()
        plan.setTracksSupply(true)
        plan.setSupply(perContainer: 90, onHand: 120)
        plan.setRhythm(.weekly)
        #expect(plan.draft.unitsPerContainer == 90)
        #expect(plan.draft.onHandUnits == 120)
    }

    @Test func untouchedAmountsFollowTheSchedule() {
        var plan = plan()
        plan.setKind(.injection)
        #expect(plan.draft.unitsPerContainer == 4)
        #expect(plan.supplyUnit == "doses")
        plan.setRhythm(.daily)
        #expect(plan.draft.unitsPerContainer == 10)
    }

    // MARK: - Blockers

    @Test func continueNeedsANameAndADay() {
        var plan = plan()
        #expect(plan.blocker(for: .name) != nil)
        plan.setName("   ")
        #expect(plan.blocker(for: .name) != nil)
        plan.setName("Metformin")
        #expect(plan.blocker(for: .name) == nil)

        plan.setRhythm(.weekly)
        plan.setWeekdays([])
        #expect(plan.blocker(for: .weekdays) != nil)
        plan.setWeekdays([2, 5])
        #expect(plan.blocker(for: .weekdays) == nil)
        #expect(plan.draft.recurrenceRule.weekdays == [2, 5])
    }

    // MARK: - What it saves

    @Test func theWeeklyShotDosesOnceEachWednesdayAllDay() throws {
        var plan = plan()
        plan.setName("Xyosted")
        plan.setKind(.injection)
        plan.setWeekdays([4])
        let draft = plan.draft

        let context = try TestSupport.makeContext()
        let medication = try TestSupport.medication(
            "Xyosted",
            kind: draft.kind,
            rule: draft.recurrenceRule,
            timings: draft.timings,
            policy: draft.missedDosePolicy,
            anchor: draft.anchorDate,
            timeZone: draft.homeTimeZoneIdentifier,
            context: context
        )
        try TestSupport.refresh(context, at: Self.today)

        let next = medication.scheduledDoses
            .filter { $0.scheduledAt >= Self.today }
            .sorted { $0.scheduledAt < $1.scheduledAt }
            .prefix(2)
        #expect(next.count == 2)
        for dose in next {
            #expect(Self.calendar.component(.weekday, from: dose.scheduledAt) == 4)
            #expect(dose.isAnyTime)
        }
        #expect(Self.calendar.component(.day, from: next.first!.scheduledAt) == 9)
    }
}
