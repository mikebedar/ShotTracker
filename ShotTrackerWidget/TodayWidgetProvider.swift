import AtelierTheme
import WidgetKit
import Foundation

struct TodayEntry: TimelineEntry {
    let date: Date
    let snapshot: TodayWidgetSnapshot
    /// The person's theme, rebuilt from the `ThemePreferences` the app wrote to the App Group.
    var theme: AtelierTheme.Theme = TodayWidgetProvider.loadTheme()
}

struct TodayWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let snapshot = context.isPreview ? .placeholder : Self.loadSnapshot()
        completion(TodayEntry(date: .now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = Self.loadSnapshot()
        let now = Date()
        let calendar = Calendar.current
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3600)
        let startOfDayAfter = calendar.date(byAdding: .day, value: 1, to: startOfTomorrow) ?? startOfTomorrow
        let endOfLookahead = calendar.date(byAdding: .day, value: 1, to: startOfDayAfter) ?? startOfDayAfter

        // Refresh at each future window boundary over the two days the snapshot carries in
        // full, plus both midnights, so a dose flips upcoming → due → overdue and Today /
        // Tomorrow / Upcoming move along without waiting for the app to write.
        var dates: Set<Date> = [now, startOfTomorrow, startOfDayAfter]
        for item in snapshot.items {
            for boundary in [item.scheduledAt, item.deadline, item.snoozedUntil].compactMap({ $0 }) {
                if boundary > now && boundary < endOfLookahead { dates.insert(boundary) }
            }
        }

        let entries = dates.sorted().map { TodayEntry(date: $0, snapshot: snapshot) }
        // Past that the snapshot no longer has a full Tomorrow; the app rewrites it whenever
        // it's foregrounded, a dose changes or the background refresh runs.
        completion(Timeline(entries: entries, policy: .after(endOfLookahead)))
    }

    static func loadSnapshot() -> TodayWidgetSnapshot {
        guard
            let url = WidgetShared.snapshotURL(),
            let data = try? Data(contentsOf: url),
            let snapshot = try? JSONDecoder().decode(TodayWidgetSnapshot.self, from: data)
        else {
            return .empty
        }
        return snapshot
    }
}

extension TodayWidgetSnapshot {
    /// A representative sample for the widget gallery / placeholder.
    static var placeholder: TodayWidgetSnapshot {
        let now = Date()
        func item(_ key: String, _ name: String, _ hue: Double, start: TimeInterval, end: TimeInterval, flexible: Bool,
                  vessel: String = "bottle", symbol: String = "pills.fill") -> WidgetDoseItem {
            WidgetDoseItem(
                occurrenceKey: key, medicationID: name, displayName: name, kindSymbol: symbol,
                avatarHue: hue, takeWithFood: false, timingLabel: "Morning",
                scheduledAt: now.addingTimeInterval(start), windowEnd: now.addingTimeInterval(end),
                isFlexibleWindow: flexible, snoozedUntil: nil, isTaken: false, isSkipped: false,
                storedStatus: WidgetDoseStatus.upcoming.rawValue, vesselRaw: vessel
            )
        }
        return TodayWidgetSnapshot(
            generatedAt: now,
            showMedicationNames: true,
            items: [
                item("a", "Metformin", 210, start: -7200, end: -3600, flexible: true),
                item("b", "Lisinopril", 20, start: 3600, end: 10800, flexible: true, vessel: "tablets"),
                item("c", "Vitamin D", 90, start: 21600, end: 25200, flexible: false, vessel: "capsules"),
                item("d", "Metformin", 210, start: 86_400, end: 93_600, flexible: true),
                item("e", "Weekly Shot", 280, start: 4 * 86_400, end: 4 * 86_400 + 3600, flexible: false,
                     vessel: "pen", symbol: "syringe.fill"),
            ]
        )
    }
}

extension TodayWidgetProvider {
    /// The app's appearance (`AppAppearance.publishToWidget`), else ShotTracker's theme.
    static func loadTheme() -> AtelierTheme.Theme {
        let data = UserDefaults(suiteName: WidgetShared.appGroupID)?.data(forKey: ShotTrackerTheme.widgetPreferencesKey)
        return ShotTrackerTheme.resolved(from: data)
    }
}
