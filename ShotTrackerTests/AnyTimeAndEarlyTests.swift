import Foundation
import SwiftData
import Testing
@testable import ShotTracker

/// "Any time" doses (due all day) and taking a later day's dose early (2026-11-27: "i need a
/// way to just say sometime today, and i should have a way to mark that i'm taking it early").
@MainActor
struct AnyTimeAndEarlyTests {
    private let calendar = TestSupport.utc
    private let evaluator = DoseStatusEvaluator()

    private func date(_ d: Int, _ h: Int = 9, _ m: Int = 0) -> Date {
        TestSupport.date(2026, 12, d, h, m)
    }

    /// A weekly shot on Tuesdays (Dec 1, 8, 15 …).
    private func weeklyShot(timing: DailyTiming, policy: MissedDosePolicy, context: ModelContext) throws -> Medication {
        try TestSupport.medication(
            "Xyosted",
            kind: .injection,
            rule: RecurrenceRule(frequency: .weekly, weekdays: [3]),
            timings: [timing],
            policy: policy,
            anchor: TestSupport.date(2026, 12, 1, 0),
            context: context
        )
    }

    @Test func anyTimeIsDueAllDay() throws {
        let context = try TestSupport.makeContext()
        let medication = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .keepToSchedule, context: context)
        try TestSupport.refresh(context, at: date(1, 0, 30))

        let dose = try #require(TestSupport.doses(of: medication, onDayOf: date(1)).first)
        #expect(dose.scheduledAt == date(1, 0, 0))
        #expect(dose.windowEnd == date(1, 23, 59))
        #expect(dose.isAnyTime)
        #expect(evaluator.effectiveStatus(for: dose, now: date(1, 0, 30)) == .due)
        #expect(evaluator.effectiveStatus(for: dose, now: date(1, 17, 48)) == .due)
        #expect(evaluator.effectiveStatus(for: dose, now: date(2, 0, 1)) == .overdue)

        try DoseRepository.applyAction(.taken, to: dose, now: date(1, 23, 0), context: context)
        #expect(dose.status == .takenOnTime)
    }

    @Test func anyTimeReadsAsAnyTimeNotMidnight() throws {
        let context = try TestSupport.makeContext()
        let medication = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .keepToSchedule, context: context)
        try TestSupport.refresh(context, at: date(1, 0, 30))
        let dose = try #require(TestSupport.doses(of: medication, onDayOf: date(8)).first)

        let clock = DoseClockText(dose: dose, dayParts: .standard, device: TimeZone(identifier: "UTC")!)
        #expect(clock.point(dose.scheduledAt) == "Any time")
        #expect(clock.spokenPoint(dose.scheduledAt) == "any time")
        #expect(dose.slotTitle == "Any time")
        #expect(AppPreferences.default.defaultSlotWindows[TimingAnchorKind.anytime.rawValue]?.isWholeDay == true)
    }

    @Test func oldPreferencesWithoutAnAnyTimeWindowStillGetTheWholeDay() throws {
        var preferences = AppPreferences.default
        preferences.defaultSlotWindows[TimingAnchorKind.anytime.rawValue] = nil
        let context = try TestSupport.makeContext()
        let medication = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .keepToSchedule, context: context)
        try TestSupport.refresh(context, at: date(1, 0, 30), preferences: preferences)
        let dose = try #require(TestSupport.doses(of: medication, onDayOf: date(1)).first)
        #expect(dose.scheduledAt == date(1, 0, 0) && dose.windowEnd == date(1, 23, 59))
    }

    /// Next Tuesday's shot taken on Monday: the rolling series follows the real dose.
    @Test func rollingShotTakenADayEarlyMovesTheSeries() throws {
        let context = try TestSupport.makeContext()
        let medication = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .rescheduleFromLastDose, context: context)
        try TestSupport.refresh(context, at: date(1, 8))
        let tuesdayDose = try #require(TestSupport.doses(of: medication, onDayOf: date(1)).first)
        try DoseRepository.applyAction(.taken, to: tuesdayDose, now: date(1, 8), context: context)
        try TestSupport.refresh(context, at: date(1, 8))

        let monday = date(7, 18)
        let next = try #require(TestSupport.doses(of: medication, onDayOf: date(8)).first)
        #expect(evaluator.effectiveStatus(for: next, now: monday) == .upcoming)

        try DoseRepository.applyAction(.taken, to: next, now: monday, context: context)
        try TestSupport.refresh(context, at: monday)

        #expect(next.status == .takenOnTime, "Early counts as on time")
        let open = medication.scheduledDoses
            .filter { $0.completedAt == nil && $0.scheduledAt > monday }
            .sorted { $0.scheduledAt < $1.scheduledAt }
        let following = try #require(open.first)
        #expect(calendar.isDate(following.scheduledAt, inSameDayAs: date(14)), "Seven days after Monday's dose")
        #expect(TestSupport.doses(of: medication, onDayOf: date(8)).allSatisfy { $0.completedAt != nil },
                "No second dose on the Tuesday already taken")
    }

    /// A keep-to-schedule weekly taken a day early stays on its weekday, without a second dose that week.
    @Test func fixedShotTakenADayEarlyKeepsItsWeekday() throws {
        let context = try TestSupport.makeContext()
        let medication = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .keepToSchedule, context: context)
        let monday = date(7, 18)
        try TestSupport.refresh(context, at: monday)
        let next = try #require(TestSupport.doses(of: medication, onDayOf: date(8)).first)

        try DoseRepository.applyAction(.taken, to: next, now: monday, context: context)
        try TestSupport.refresh(context, at: monday)

        #expect(TestSupport.doses(of: medication, onDayOf: date(8)).count == 1)
        let following = try #require(medication.scheduledDoses
            .filter { $0.completedAt == nil && $0.scheduledAt > date(8, 23, 59) }
            .min { $0.scheduledAt < $1.scheduledAt })
        #expect(calendar.isDate(following.scheduledAt, inSameDayAs: date(15)))
    }

    /// The dose taken early shows in today's Completed, not nowhere.
    @Test func aLaterDoseTakenTodayIsInTodaysCompleted() throws {
        let context = try TestSupport.makeContext()
        let medication = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .keepToSchedule, context: context)
        let monday = date(7, 18)
        try TestSupport.refresh(context, at: monday)
        let next = try #require(TestSupport.doses(of: medication, onDayOf: date(8)).first)
        try DoseRepository.applyAction(.taken, to: next, now: monday, context: context)

        let buckets = TodayBucketing.bucket(
            doses: medication.scheduledDoses,
            statusFor: { evaluator.effectiveStatus(for: $0, now: monday) },
            now: monday,
            calendar: calendar
        )
        #expect(buckets.completed.map(\.id) == [next.id])

        let tuesday = date(8, 9)
        let tuesdayBuckets = TodayBucketing.bucket(
            doses: medication.scheduledDoses,
            statusFor: { evaluator.effectiveStatus(for: $0, now: tuesday) },
            now: tuesday,
            calendar: calendar
        )
        #expect(tuesdayBuckets.completed.map(\.id) == [next.id], "On its day it reads as done")
        #expect(tuesdayBuckets.takeNow.isEmpty)
    }

    @Test func theSummarySaysAnyTimeOfTheDay() {
        let inputs = ScheduleSummary.Inputs(
            timings: [DailyTiming(kind: .anytime)],
            rule: RecurrenceRule(frequency: .weekly, weekdays: [3]),
            graceWindowMinutes: 180, missedDosePolicy: .keepToSchedule, minimumIntervalHours: 72,
            home: TimeZone(identifier: "America/New_York")!, travel: TravelSettings(), remindersEnabled: true, allowSnooze: true
        )
        let lines = ScheduleSummary(inputs, preferences: .default, locale: Locale(identifier: "en_US")).lines
        let timing = lines.first { $0.topic == .timing }?.text ?? ""
        #expect(timing.contains("any time of the day"), "\(timing)")
    }

    /// Coming Up offers Take Early only to a medication with nothing today: tomorrow's
    /// daily pill taken today would be a second dose today.
    @Test func onlyMedicationsWithNothingTodayAreOfferedEarly() throws {
        let context = try TestSupport.makeContext()
        let daily = try TestSupport.medication("Daily", anchor: TestSupport.date(2026, 12, 1, 0), context: context)
        let weekly = try weeklyShot(timing: DailyTiming(kind: .anytime), policy: .keepToSchedule, context: context)
        let monday = date(7, 18)
        try TestSupport.refresh(context, at: monday)

        let doses = daily.scheduledDoses + weekly.scheduledDoses
        let today = TodayBucketing.medicationsWithADoseToday(doses, now: monday, calendar: calendar)
        #expect(today.contains(daily.id))
        #expect(!today.contains(weekly.id))
    }
}
