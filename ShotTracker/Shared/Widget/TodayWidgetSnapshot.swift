import Foundation

/// Shared between the app and the widget extension. This file is intentionally
/// self-contained — it must compile into the widget target, which does **not** link
/// SwiftData or the `@Model` types. It therefore does not reference `DoseStatus`,
/// `ScheduledDose`, or any app model; it carries plain values the app writes and the
/// widget reads.

// MARK: - App Group plumbing

enum WidgetShared {
    /// Must match the `com.apple.security.application-groups` entry in both the app's and
    /// the widget's entitlements.
    static let appGroupID = "group.bedar.net.ShotTracker"
    static let snapshotFileName = "today-snapshot.json"
    /// The custom URL a widget tap opens; handled in the app via `.onOpenURL`.
    static let deepLinkScheme = "shottracker"
    static let todayDeepLink = URL(string: "shottracker://today")!

    /// Location of the shared snapshot inside the App Group container. `nil` if the group
    /// container is unavailable (e.g. entitlement not yet provisioned).
    static func snapshotURL() -> URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent(snapshotFileName)
    }
}

// MARK: - Status

/// A value-type mirror of the app's `DoseStatus`, with identical raw values so the two
/// convert 1:1 by `rawValue`. Kept here so the widget can render/resolve status without
/// the app model.
enum WidgetDoseStatus: String, Codable {
    case upcoming, due, overdue, takenOnTime, takenLate, skipped, snoozed

    var isResolved: Bool {
        switch self {
        case .takenOnTime, .takenLate, .skipped: true
        case .upcoming, .due, .overdue, .snoozed: false
        }
    }

    var isOverdue: Bool { self == .overdue }
}

// MARK: - Snapshot

struct TodayWidgetSnapshot: Codable {
    var generatedAt: Date
    var showMedicationNames: Bool
    /// Today's doses (overdue first, then upcoming-today), then the next two days' open
    /// doses, then the next dose of each medication after that. Capped by the writer.
    var items: [WidgetDoseItem]
    /// The routine windows as parts of the day, for "Home: Night" away from home.
    /// Optional so older snapshots decode (nil = the default windows).
    var dayParts: DayParts? = nil

    static let empty = TodayWidgetSnapshot(generatedAt: .distantPast, showMedicationNames: true, items: [])

    /// The items that belong on the widget at `date`: nothing from a later day, nothing
    /// resolved, and no missed dose from an earlier day that a later dose of the same
    /// medication has replaced (mirrors `DoseSupersession` in the app).
    func items(relevantAt date: Date, calendar: Calendar = .current) -> [WidgetDoseItem] {
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? date
        var latestStarted: [String: Date] = [:]
        for item in items where item.scheduledAt < endOfDay {
            guard let id = item.medicationID else { continue }
            latestStarted[id] = max(latestStarted[id] ?? .distantPast, item.scheduledAt)
        }
        return items.filter { item in
            guard item.scheduledAt < endOfDay, !item.resolvedStatus(now: date).isResolved else { return false }
            if item.scheduledAt < startOfDay, item.deadline < date,
               let id = item.medicationID, let latest = latestStarted[id], latest > item.scheduledAt {
                return false
            }
            return true
        }
    }

    /// What the widget shows at `date`, in three parts (decided 2026-11-02: the widget always
    /// shows what's coming, "Today, Tomorrow, Upcoming", not just "All done today").
    struct Sections {
        /// `items(relevantAt:)`: today's open doses and earlier misses still standing.
        var today: [WidgetDoseItem]
        /// Tomorrow's open doses, soonest first.
        var tomorrow: [WidgetDoseItem]
        /// After tomorrow: the next dose of each medication with nothing today or tomorrow
        /// (the weekly shot on Friday), soonest first.
        var upcoming: [WidgetDoseItem]

        var isEmpty: Bool { today.isEmpty && tomorrow.isEmpty && upcoming.isEmpty }

        /// How many rows each part gets when only `rows` fit, for `available` rows per part
        /// (Today, Tomorrow, Upcoming): every part with something in it gets one, in order,
        /// then the rest fill in that order.
        static func rowCounts(available: [Int], rows: Int) -> [Int] {
            var counts = available.map { _ in 0 }
            var left = rows
            for index in available.indices where available[index] > 0 && left > 0 {
                counts[index] = 1
                left -= 1
            }
            for index in available.indices where left > 0 {
                let extra = min(max(0, available[index] - counts[index]), left)
                counts[index] += extra
                left -= extra
            }
            return counts
        }
    }

    func sections(at date: Date, calendar: Calendar = .current) -> Sections {
        let today = items(relevantAt: date, calendar: calendar)
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date
        let endOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfTomorrow) ?? startOfTomorrow
        let later = items
            .filter { $0.scheduledAt >= startOfTomorrow && !$0.resolvedStatus(now: date).isResolved }
            .sorted { $0.scheduledAt < $1.scheduledAt }
        let tomorrow = later.filter { $0.scheduledAt < endOfTomorrow }

        var shown = Set((today + tomorrow).map(\.medicationKey))
        let upcoming = later.filter { $0.scheduledAt >= endOfTomorrow && shown.insert($0.medicationKey).inserted }
        return Sections(today: today, tomorrow: tomorrow, upcoming: upcoming)
    }
}

struct WidgetDoseItem: Codable, Identifiable {
    var occurrenceKey: String
    /// Groups a medication's items (an earlier missed dose is hidden once a later one of
    /// the same medication comes due). Optional so older snapshots still decode.
    var medicationID: String? = nil
    var displayName: String
    /// SF Symbol for the medication kind (used in discreet mode instead of the name/initial).
    var kindSymbol: String
    var avatarHue: Double
    var takeWithFood: Bool
    var timingLabel: String

    // Raw timing/state carried so the widget can re-resolve status between app writes
    // (e.g. a dose flips upcoming → due → overdue as the day advances).
    var scheduledAt: Date      // window start
    var windowEnd: Date        // window end (already grace-adjusted for exact-time doses)
    var isFlexibleWindow: Bool // true = a real range ("anytime by …"); false = a precise time
    var snoozedUntil: Date?
    var isTaken: Bool
    var isSkipped: Bool
    /// `DoseStatus.rawValue` stored on the dose — used for taken-on-time vs taken-late.
    var storedStatus: String
    /// The dose's cumulative snooze (minutes); it moves the deadline. Optional so older
    /// snapshots decode (nil = 0).
    var snoozeOffsetMinutes: Int? = nil
    /// The regimen's home zone, so the widget can show "home · here" times. Optional so
    /// older snapshots decode (nil = the device's zone, one time).
    var homeTimeZoneIdentifier: String? = nil
    /// The slot's display name ("Morning", "Before bed"). Optional for older snapshots
    /// (nil = derived from `timingLabel`).
    var slotTitle: String? = nil
    /// The zone a slot that follows the device was planned on ("Europe/Paris"); nil = the
    /// home zone. Optional for older snapshots.
    var clockTimeZoneIdentifier: String? = nil
    /// The medication's painted vessel (`MedicationVessel.rawValue`: "bottle", "pen", …) for the Apothecary widget.
    /// Optional for older snapshots (nil = the kind's symbol on its hue).
    var vesselRaw: String? = nil
    /// The vessel's colour as picked (`VesselGlass.rawValue`); nil = from `avatarHue`, as for older snapshots.
    var vesselGlassRaw: String? = nil

    var id: String { occurrenceKey }

    /// The vessel's image in the Apothecary art ("pen-cobalt"), nil for a snapshot without one.
    var vesselImageName: String? {
        vesselRaw.map { "\($0)-\(VesselGlass.resolved(vesselGlassRaw, vessel: $0, hue: avatarHue).rawValue)" }
    }

    /// The medication, or the dose itself for a snapshot from before `medicationID`.
    var medicationKey: String { medicationID ?? occurrenceKey }

    /// Whole days from `date`'s day to the dose's day, on `calendar`.
    func daysAway(from date: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: scheduledAt)
        ).day ?? 0
    }

    /// The dose's day seen from `date`: "Tomorrow", a weekday within the week ("Friday"),
    /// else a date ("Nov 20"); nil for today or earlier.
    func dayText(relativeTo date: Date, calendar: Calendar = .current) -> String? {
        let days = daysAway(from: date, calendar: calendar)
        guard days > 0 else { return nil }
        if days == 1 { return String(localized: "Tomorrow", comment: "Widget: a dose's day, the day after today") }
        var style = days < 7
            ? Date.FormatStyle().weekday(.wide)
            : Date.FormatStyle().month(.abbreviated).day()
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return scheduledAt.formatted(style)
    }

    /// "in 4 days" for a dose two or more days after `date`'s day; nil sooner.
    func inDaysText(relativeTo date: Date, calendar: Calendar = .current) -> String? {
        let days = daysAway(from: date, calendar: calendar)
        guard days > 1 else { return nil }
        return String(localized: "in \(days) days", comment: "Widget: how far away an upcoming dose is")
    }

    /// When on its day a later dose falls: its slot ("Evening", "Morning (Paris)") or its
    /// time ("8:00 AM", "8:00 AM home · 2:00 PM here"). A deadline days away read like
    /// one ("Fri · by 11:30 PM").
    func slotOrTimeText(localTimeZone: TimeZone = .current, dayParts: DayParts = .standard) -> String {
        if let slot = slotLabel(localTimeZone: localTimeZone, dayParts: dayParts) {
            return slot.title
        }
        let times = ZonedTimeFormatter(
            home: homeTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)),
            local: localTimeZone
        )
        return times.time(scheduledAt)
    }

    /// `windowEnd` plus the snooze offset — when the dose turns overdue.
    var deadline: Date {
        windowEnd.addingTimeInterval(TimeInterval(max(0, snoozeOffsetMinutes ?? 0) * 60))
    }

    /// The medication's first character, uppercased — for the letter avatar. Empty → "?".
    var avatarLetter: String {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines).first
            .map { String($0).uppercased() } ?? "?"
    }

    /// Glanceable timing phrase: a flexible dose reads "by <deadline>"; a precise dose
    /// shows its exact time. Away from the home zone, both clocks: "by 12:00 PM home ·
    /// 6:00 PM here".
    var timeText: String { timeText() }

    ///
    /// A named slot away from home names its clock and, briefly, the other one (decided
    /// 2026-10-23): "Morning (Paris) · by 12:00 PM · Home: Night" for a slot that follows
    /// the device, "Morning (home) · by 12:00 PM · Here: Afternoon" for one kept home;
    /// `detailText` has the other clock's time for the small widget.
    func timeText(localTimeZone: TimeZone = .current, dayParts: DayParts = .standard) -> String {
        if let slot = slotLabel(localTimeZone: localTimeZone, dayParts: dayParts), !slot.isOneClock {
            let head = String(localized: "\(slot.title) · by \(slot.time(deadline))", comment: "Widget: a slot away from home and its deadline, e.g. Morning (Paris) · by 12:00 PM")
            return slot.shortDetail.map { head + " · " + $0 } ?? head
        }
        let times = ZonedTimeFormatter(
            home: homeTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)),
            local: localTimeZone
        )
        if isFlexibleWindow {
            return "by " + times.time(deadline)
        }
        return times.time(scheduledAt)
    }

    /// The other clock with its time, for a slot away from home: "Home: Night · by 6:00 AM".
    func detailText(localTimeZone: TimeZone = .current, dayParts: DayParts = .standard) -> String? {
        guard let slot = slotLabel(localTimeZone: localTimeZone, dayParts: dayParts), !slot.isOneClock else { return nil }
        return slot.detail(deadline, by: true)
    }

    /// How a flexible (named-slot) dose reads on its clock; nil for a precise dose.
    func slotLabel(localTimeZone: TimeZone = .current, dayParts: DayParts = .standard) -> SlotClockLabel? {
        guard isFlexibleWindow else { return nil }
        let home = homeTimeZoneIdentifier.flatMap(TimeZone.init(identifier:))
        let clock = clockTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? home
        let fallbackTitle = timingLabel.replacingOccurrences(of: "-", with: " ")
        return SlotClockLabel(
            slotTitle: slotTitle ?? (fallbackTitle.prefix(1).uppercased() + fallbackTitle.dropFirst()),
            windowStart: scheduledAt,
            windowEnd: windowEnd,
            clock: clock,
            home: home,
            device: localTimeZone,
            dayParts: dayParts
        )
    }

    /// Mirrors `DoseStatusEvaluator.effectiveStatus(for:now:)` exactly. **Keep in sync with
    /// that method** — the `WidgetStatusParityTests` suite guards the two against drift.
    func resolvedStatus(now: Date = .now) -> WidgetDoseStatus {
        if isSkipped { return .skipped }
        if isTaken { return WidgetDoseStatus(rawValue: storedStatus) ?? .takenOnTime }

        if let snoozedUntil, snoozedUntil > now { return .snoozed }

        // A snooze moves only the deadline, by the snoozed minutes.
        if now < scheduledAt { return .upcoming }
        if now <= deadline { return .due }
        return .overdue
    }
}
