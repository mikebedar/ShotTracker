import Foundation
import SwiftData
import WidgetKit

/// Writes the App Group snapshot the home-screen widget renders from. The widget runs in a
/// separate process and can't read the SwiftData store, so the app publishes a small
/// Codable projection of today's doses (overdue first, then upcoming-today), the next two
/// days' and each medication's next dose after that whenever
/// schedules or dose state change, then asks WidgetKit to reload.
@MainActor
enum WidgetSnapshotWriter {
    /// Cap on how many doses ride in the snapshot — the largest widget shows far fewer,
    /// and it bounds the payload size.
    static let itemLimit = 10

    static func write(context: ModelContext, evaluator: DoseStatusEvaluator, preferences: AppPreferences) {
        guard let url = WidgetShared.snapshotURL() else { return }

        let snapshot = buildSnapshot(context: context, evaluator: evaluator, preferences: preferences)
        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: url, options: .atomic)
        } catch {
            // A failed snapshot write must never affect the app; the widget just shows
            // its last good state (or an empty state) until the next successful write.
            return
        }

        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Pure(ish) projection: fetch → bucket (reusing `TodayBucketing`) → order → map.
    /// Split out so it can be exercised by tests without touching the file system.
    static func buildSnapshot(
        context: ModelContext,
        evaluator: DoseStatusEvaluator,
        preferences: AppPreferences,
        now: Date = .now
    ) -> TodayWidgetSnapshot {
        let doses = fetchDoses(context: context)
        let buckets = TodayBucketing.bucket(
            doses: doses,
            statusFor: { evaluator.effectiveStatus(for: $0, now: now) },
            now: now
        )

        // Overdue first, then the actionable/upcoming buckets in urgency order. Completed
        // doses and the long-range list are intentionally excluded from the widget.
        let ordered = buckets.overdue
            + buckets.takeNow
            + buckets.comingUpSoon
            + buckets.laterToday
            + buckets.tonight

        // The next two days' doses ride along: the widget's Tomorrow, and after midnight
        // (without the app being opened) its new Today and Tomorrow. Then the next dose of
        // each medication with nothing in those two days, for Upcoming (the weekly shot).
        let calendar = Calendar.current
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let endOfLookahead = calendar.date(byAdding: .day, value: 2, to: startOfTomorrow) ?? startOfTomorrow
        let later = doses.filter {
            $0.scheduledAt >= startOfTomorrow
                && $0.medication?.isActive != false
                && $0.completedAt == nil && $0.lastAction != .skipped
        }

        var perDay: [Date: Int] = [:]
        var lookahead: [ScheduledDose] = []
        for dose in later where dose.scheduledAt < endOfLookahead {
            let day = calendar.startOfDay(for: dose.scheduledAt)
            guard perDay[day, default: 0] < itemLimit else { continue }
            perDay[day, default: 0] += 1
            lookahead.append(dose)
        }
        var shown = Set(lookahead.map(medicationKey))
        let upcoming = later
            .filter { $0.scheduledAt >= endOfLookahead && shown.insert(medicationKey($0)).inserted }
            .prefix(itemLimit)

        let items = ordered.prefix(itemLimit).map(makeItem) + lookahead.map(makeItem) + upcoming.map(makeItem)

        return TodayWidgetSnapshot(
            generatedAt: now,
            showMedicationNames: preferences.showMedicationNamesInWidget,
            items: Array(items),
            dayParts: preferences.dayParts
        )
    }

    /// Every dose of a medication the widget features (all of them unless switched off in
    /// Settings → Medications on the Widget).
    private static func fetchDoses(context: ModelContext) -> [ScheduledDose] {
        var descriptor = FetchDescriptor<ScheduledDose>(sortBy: [SortDescriptor(\ScheduledDose.scheduledAt)])
        descriptor.includePendingChanges = true
        return ((try? context.fetch(descriptor)) ?? []).filter { $0.medication?.isShownOnWidget != false }
    }

    /// `WidgetDoseItem.medicationKey` for a dose.
    private static func medicationKey(_ dose: ScheduledDose) -> String {
        dose.medication?.id.uuidString ?? dose.occurrenceKey
    }

    static func makeItem(_ dose: ScheduledDose) -> WidgetDoseItem {
        let medication = dose.medication
        return WidgetDoseItem(
            occurrenceKey: dose.occurrenceKey,
            medicationID: medication?.id.uuidString,
            displayName: medication?.displayName ?? "Medication",
            kindSymbol: (medication?.kind ?? .oral).symbolName,
            avatarHue: medication?.avatarHue ?? 0,
            takeWithFood: medication?.takeWithFood ?? false,
            timingLabel: dose.timingLabel,
            scheduledAt: dose.scheduledAt,
            windowEnd: dose.windowEnd,
            isFlexibleWindow: dose.isFlexibleWindow,
            snoozedUntil: dose.snoozedUntil,
            isTaken: dose.lastAction == .taken,
            isSkipped: dose.lastAction == .skipped,
            storedStatus: dose.status.rawValue,
            snoozeOffsetMinutes: dose.snoozeOffset > 0 ? dose.snoozeOffset : nil,
            homeTimeZoneIdentifier: dose.homeTimeZone?.identifier,
            slotTitle: dose.isFlexibleWindow ? dose.slotTitle : nil,
            clockTimeZoneIdentifier: dose.clockTimeZoneIdentifier,
            vesselRaw: medication?.vessel.rawValue,
            vesselGlassRaw: medication?.vesselGlassRaw
        )
    }
}
