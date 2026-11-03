import Foundation
import SwiftData
import Testing
@testable import ShotTracker

/// Guards the widget's value-type `WidgetDoseItem.resolvedStatus` against drift from the
/// app's `DoseStatusEvaluator.effectiveStatus` — the widget re-resolves status in its own
/// process from a snapshot, so the two must agree for the same dose at the same instant.
@MainActor
struct WidgetStatusParityTests {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private static func date(_ h: Int, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: 14, hour: h, minute: min))!
    }

    /// Every kind of dose the evaluator distinguishes.
    private static func fixtures() -> [ScheduledDose] {
        // Flexible window 6:00–12:00.
        let window = ScheduledDose(
            occurrenceKey: "window", regimenVersion: 1,
            scheduledAt: date(6), timingLabel: "morning",
            reminderWindowMinutes: 60, graceWindowMinutes: 180,
            windowEndAt: date(12)
        )
        // Exact-time 8:00 with 3h grace → overdue after 11:00.
        let exact = ScheduledDose(
            occurrenceKey: "exact", regimenVersion: 1,
            scheduledAt: date(8), timingLabel: "8:00-am",
            reminderWindowMinutes: 60, graceWindowMinutes: 180
        )
        let snoozed = ScheduledDose(
            occurrenceKey: "snoozed", regimenVersion: 1,
            scheduledAt: date(6), timingLabel: "morning",
            reminderWindowMinutes: 60, graceWindowMinutes: 180,
            windowEndAt: date(12)
        )
        snoozed.snoozedUntil = date(15)

        let takenOnTime = ScheduledDose(
            occurrenceKey: "taken-on", regimenVersion: 1,
            scheduledAt: date(6), timingLabel: "morning",
            reminderWindowMinutes: 60, graceWindowMinutes: 180,
            windowEndAt: date(12), status: .takenOnTime, lastAction: .taken
        )
        let takenLate = ScheduledDose(
            occurrenceKey: "taken-late", regimenVersion: 1,
            scheduledAt: date(6), timingLabel: "morning",
            reminderWindowMinutes: 60, graceWindowMinutes: 180,
            windowEndAt: date(12), status: .takenLate, lastAction: .taken
        )
        let skipped = ScheduledDose(
            occurrenceKey: "skipped", regimenVersion: 1,
            scheduledAt: date(6), timingLabel: "morning",
            reminderWindowMinutes: 60, graceWindowMinutes: 180,
            windowEndAt: date(12), status: .skipped, lastAction: .skipped
        )
        return [window, exact, snoozed, takenOnTime, takenLate, skipped]
    }

    @Test func resolvedStatusMatchesEvaluatorAcrossTheDay() {
        let evaluator = DoseStatusEvaluator()
        let probes = [Self.date(5), Self.date(6), Self.date(9), Self.date(11), Self.date(12), Self.date(12, 1), Self.date(14), Self.date(16), Self.date(23)]

        for dose in Self.fixtures() {
            let item = WidgetSnapshotWriter.makeItem(dose)
            for now in probes {
                let expected = evaluator.effectiveStatus(for: dose, now: now)
                let actual = item.resolvedStatus(now: now)
                #expect(
                    actual.rawValue == expected.rawValue,
                    "dose \(dose.occurrenceKey) at \(now): widget=\(actual.rawValue) evaluator=\(expected.rawValue)"
                )
            }
        }
    }
}

/// Verifies the writer's projection: overdue first, then upcoming-today; completed doses
/// excluded; item cap respected.
@MainActor
struct WidgetSnapshotWriterTests {
    private func makeContext() throws -> ModelContext {
        let schema = Schema([
            Medication.self, MedicationRegimen.self, RegimenPhase.self,
            ReminderPolicy.self, ScheduledDose.self, DoseEvent.self, RefillEvent.self,
        ])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: configuration)
        return ModelContext(container)
    }

    private func dose(_ key: String, start: Date, end: Date, status: DoseStatus = .upcoming, lastAction: DoseActionType = .pending) -> ScheduledDose {
        ScheduledDose(
            occurrenceKey: key, regimenVersion: 1,
            scheduledAt: start, timingLabel: "slot",
            reminderWindowMinutes: 60, graceWindowMinutes: 60,
            windowEndAt: end, status: status, lastAction: lastAction
        )
    }

    @Test func ordersOverdueFirstAndExcludesCompleted() throws {
        let context = try makeContext()
        let cal = Calendar.current
        let base = cal.startOfDay(for: .now)
        func at(_ h: Int) -> Date { cal.date(byAdding: .hour, value: h, to: base)! }
        let now = at(12)

        // overdue (window closed 08:00), due (11–13), upcoming tonight (20–22), completed today.
        let overdue = dose("overdue", start: at(7), end: at(8))
        let due = dose("due", start: at(11), end: at(13))
        let upcoming = dose("upcoming", start: at(20), end: at(22))
        let completed = dose("completed", start: at(9), end: at(10), status: .takenOnTime, lastAction: .taken)

        for d in [upcoming, completed, overdue, due] { context.insert(d) }
        try context.save()

        let snapshot = WidgetSnapshotWriter.buildSnapshot(
            context: context,
            evaluator: DoseStatusEvaluator(),
            preferences: .default,
            now: now
        )

        let keys = snapshot.items.map(\.occurrenceKey)
        #expect(keys == ["overdue", "due", "upcoming"])
        #expect(!keys.contains("completed"))
        #expect(snapshot.showMedicationNames == true)
    }

    @Test func respectsItemLimit() throws {
        let context = try makeContext()
        let cal = Calendar.current
        let base = cal.startOfDay(for: .now)
        func at(_ h: Int, _ m: Int) -> Date { cal.date(byAdding: .minute, value: h * 60 + m, to: base)! }
        let now = at(12, 0)

        // 15 overdue doses (all windows closed before noon).
        for i in 0..<15 {
            context.insert(dose("od-\(i)", start: at(1, i), end: at(2, i)))
        }
        try context.save()

        let snapshot = WidgetSnapshotWriter.buildSnapshot(
            context: context,
            evaluator: DoseStatusEvaluator(),
            preferences: .default,
            now: now
        )
        #expect(snapshot.items.count == WidgetSnapshotWriter.itemLimit)
    }
}

/// Today / Tomorrow / Upcoming (2026-11-02): the widget always shows what's coming.
@MainActor
struct WidgetSectionsTests {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private static func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    private func item(_ key: String, medication: String, day: Int, hour: Int, taken: Bool = false) -> WidgetDoseItem {
        WidgetDoseItem(
            occurrenceKey: key, medicationID: medication, displayName: medication, kindSymbol: "pills.fill",
            avatarHue: 0, takeWithFood: false, timingLabel: "morning",
            scheduledAt: Self.date(day, hour), windowEnd: Self.date(day, hour + 2), isFlexibleWindow: true,
            snoozedUntil: nil, isTaken: taken, isSkipped: false,
            storedStatus: taken ? "takenOnTime" : "upcoming"
        )
    }

    @Test func splitsTodayTomorrowAndUpcoming() {
        // Nov 2 (Mon): Daily taken this morning, due again tonight; tomorrow and the day after.
        // Weekly: Friday. Monthly: the 20th.
        let snapshot = TodayWidgetSnapshot(generatedAt: Self.date(2, 9), showMedicationNames: true, items: [
            item("daily-am", medication: "Daily", day: 2, hour: 6, taken: true),
            item("daily-pm", medication: "Daily", day: 2, hour: 20),
            item("daily-3", medication: "Daily", day: 3, hour: 6),
            item("daily-4", medication: "Daily", day: 4, hour: 6),
            item("weekly", medication: "Weekly", day: 6, hour: 8),
            item("monthly", medication: "Monthly", day: 20, hour: 8),
        ])

        let monday = snapshot.sections(at: Self.date(2, 9), calendar: Self.calendar)
        #expect(monday.today.map(\.occurrenceKey) == ["daily-pm"])
        #expect(monday.tomorrow.map(\.occurrenceKey) == ["daily-3"])
        #expect(monday.upcoming.map(\.occurrenceKey) == ["weekly", "monthly"], "Daily's later doses aren't 'upcoming'")

        // Once tonight's dose is taken (the app rewrites), today is empty but the rest stays.
        var done = snapshot
        done.items = done.items.map { $0.occurrenceKey == "daily-pm" ? item("daily-pm", medication: "Daily", day: 2, hour: 20, taken: true) : $0 }
        let evening = done.sections(at: Self.date(2, 22), calendar: Self.calendar)
        #expect(evening.today.isEmpty)
        #expect(evening.tomorrow.map(\.occurrenceKey) == ["daily-3"])
        #expect(evening.upcoming.map(\.occurrenceKey) == ["weekly", "monthly"])

        // After midnight without a rewrite, everything moves up a day.
        let tuesday = done.sections(at: Self.date(3, 1), calendar: Self.calendar)
        #expect(tuesday.today.map(\.occurrenceKey) == ["daily-3"])
        #expect(tuesday.tomorrow.map(\.occurrenceKey) == ["daily-4"])
        #expect(tuesday.upcoming.map(\.occurrenceKey) == ["weekly", "monthly"])
    }

    @Test func namesTheDay() {
        let now = Self.date(2, 9)
        func day(_ d: Int) -> String? { item("x", medication: "A", day: d, hour: 8).dayText(relativeTo: now, calendar: Self.calendar) }
        #expect(day(2) == nil)
        #expect(day(3) == "Tomorrow")
        #expect(day(6) == Date.FormatStyle(timeZone: Self.calendar.timeZone).weekday(.wide).format(Self.date(6, 8)))
        #expect(day(20) == Date.FormatStyle(timeZone: Self.calendar.timeZone).month(.abbreviated).day().format(Self.date(20, 8)))
    }

    @Test func laterDosesSayHowFarAndWhen() {
        let now = Self.date(2, 9)
        let friday = item("x", medication: "A", day: 6, hour: 18)
        #expect(friday.inDaysText(relativeTo: now, calendar: Self.calendar) == "in 4 days")
        #expect(item("y", medication: "A", day: 3, hour: 8).inDaysText(relativeTo: now, calendar: Self.calendar) == nil)
        // A named slot reads as its slot, not a deadline days away.
        var evening = friday
        evening.slotTitle = "Evening"
        #expect(evening.slotOrTimeText(localTimeZone: Self.calendar.timeZone) == "Evening")
        var exact = friday
        exact.isFlexibleWindow = false
        exact.homeTimeZoneIdentifier = "UTC"
        #expect(exact.slotOrTimeText(localTimeZone: Self.calendar.timeZone) == ZonedTimeFormatter(home: Self.calendar.timeZone, local: Self.calendar.timeZone).time(Self.date(6, 18)))
    }

    @Test func everyPartGetsARowFirst() {
        typealias S = TodayWidgetSnapshot.Sections
        #expect(S.rowCounts(available: [5, 2, 3], rows: 3) == [1, 1, 1])
        #expect(S.rowCounts(available: [5, 2, 3], rows: 5) == [3, 1, 1])
        #expect(S.rowCounts(available: [0, 2, 3], rows: 3) == [0, 2, 1])
        #expect(S.rowCounts(available: [1, 0, 0], rows: 3) == [1, 0, 0])
        #expect(S.rowCounts(available: [0, 0, 4], rows: 2) == [0, 0, 2])
    }

    @Test func writerCarriesTwoDaysAndEachMedicationsNextDose() throws {
        let context = try TestSupport.makeContext()
        let cal = Calendar.current
        let base = cal.startOfDay(for: .now)
        func at(day: Int, hour: Int) -> Date { cal.date(byAdding: .hour, value: day * 24 + hour, to: base)! }

        let daily = Medication(displayName: "Daily")
        let weekly = Medication(displayName: "Weekly")
        let archived = Medication(displayName: "Archived")
        archived.isActive = false
        for medication in [daily, weekly, archived] { context.insert(medication) }
        func dose(_ key: String, _ medication: Medication, day: Int) {
            context.insert(ScheduledDose(
                occurrenceKey: key, regimenVersion: 1, scheduledAt: at(day: day, hour: 8), timingLabel: "morning",
                reminderWindowMinutes: 60, graceWindowMinutes: 60, windowEndAt: at(day: day, hour: 10), medication: medication
            ))
        }
        for day in 1...10 { dose("daily-\(day)", daily, day: day) }
        dose("weekly-5", weekly, day: 5)
        dose("weekly-12", weekly, day: 12)
        dose("archived-4", archived, day: 4)
        try context.save()

        let snapshot = WidgetSnapshotWriter.buildSnapshot(
            context: context, evaluator: DoseStatusEvaluator(), preferences: .default, now: at(day: 0, hour: 12)
        )
        #expect(snapshot.items.map(\.occurrenceKey) == ["daily-1", "daily-2", "weekly-5"])

        // Switched off in Settings → Medications on the widget: gone from every part.
        weekly.isShownOnWidget = false
        let withoutWeekly = WidgetSnapshotWriter.buildSnapshot(
            context: context, evaluator: DoseStatusEvaluator(), preferences: .default, now: at(day: 0, hour: 12)
        )
        #expect(withoutWeekly.items.map(\.occurrenceKey) == ["daily-1", "daily-2"])
        #expect(daily.showOnWidget == nil && daily.isShownOnWidget, "On unless switched off")
    }
}
