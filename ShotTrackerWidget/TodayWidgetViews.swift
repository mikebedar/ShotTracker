import AtelierTheme
import SwiftUI
import WidgetKit

// MARK: - Entry view (family switch)

struct TodayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: TodayEntry

    var body: some View {
        let sections = entry.snapshot.resolvedSections(at: entry.date)
        let showNames = entry.snapshot.showMedicationNames
        let dayParts = entry.snapshot.dayParts ?? .standard

        Group {
            switch family {
            case .systemSmall:
                SmallWidgetView(sections: sections, showNames: showNames, dayParts: dayParts)
            case .systemLarge:
                LargeWidgetView(sections: sections, showNames: showNames, dayParts: dayParts)
            default:
                MediumWidgetView(sections: sections, showNames: showNames, dayParts: dayParts)
            }
        }
        .widgetURL(WidgetShared.todayDeepLink)
        .containerBackground(for: .widget) { Rectangle().fill(.surfaceRaised) }
        // The app's theme (AtelierTheme only): tones, text roles, spacing.
        .atelierTheme(entry.theme)
    }
}

// MARK: - Small: most-urgent dose, else the next one

struct SmallWidgetView: View {
    let sections: ResolvedWidgetSections
    let showNames: Bool
    var dayParts: DayParts = .standard

    var body: some View {
        if let top = sections.today.first {
            Column(spacing: .xs) {
                HStack {
                    Label {
                        Text(WidgetStatusStyle.title(top.status))
                            .textRole(.caption.weighted(.semibold))
                    } icon: {
                        Image(systemName: WidgetStatusStyle.symbol(top.status))
                    }
                    .foregroundStyle(WidgetStatusStyle.color(top.status))
                    .widgetAccentable()
                    Spacer()
                    if sections.today.count > 1 {
                        Text("+\(sections.today.count - 1)")
                            .textRole(.meta)
                    }
                }
                Spacer(minLength: 0)
                MedicationMark(item: top.item, size: 36)
                Spacer(minLength: 0)
                if showNames {
                    Text(top.item.displayName)
                        .textRole(.widgetName)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Text(top.item.timeText(dayParts: dayParts))
                    .textRole(.widgetTime)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                // Away from home: the other clock's time, "Home: Night · by 6:00 AM".
                if let detail = top.item.detailText(dayParts: dayParts) {
                    Text(detail)
                        .textRole(.meta.colored(.secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else if let next = sections.next {
            // Today is done: say so, and show what's next, its day first.
            Column(spacing: .xs) {
                DoneTodayLabel()
                Spacer(minLength: 0)
                MedicationMark(item: next.item, size: 36)
                Spacer(minLength: 0)
                if showNames {
                    Text(next.item.displayName)
                        .textRole(.widgetRowTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Text(next.dayText ?? "")
                    .textRole(.widgetName)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(WidgetTimeLine.after(next, dayParts: dayParts))
                    .textRole(.helper)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            AllDoneView(compact: true)
        }
    }
}

// MARK: - Medium: the next few doses, each part getting a row

struct MediumWidgetView: View {
    let sections: ResolvedWidgetSections
    let showNames: Bool
    var dayParts: DayParts = .standard

    static let maxRows = 3

    var body: some View {
        if sections.isEmpty {
            AllDoneView(compact: false)
        } else {
            let rows = WidgetRows(sections: sections, rows: Self.maxRows)
            Column(spacing: .s) {
                HStack {
                    if sections.today.isEmpty {
                        DoneTodayLabel()
                    } else {
                        Text("Today")
                            .textRole(.widgetName)
                    }
                    Spacer()
                    OverdueBadge(sections: sections)
                }

                // Rows after today lead with their day: "Tomorrow · Morning", "Friday · in 4 days".
                ForEach(rows.today) { resolved in
                    DoseRow(resolved: resolved, showNames: showNames, timing: resolved.item.timeText(dayParts: dayParts))
                }
                ForEach(rows.tomorrow) { resolved in
                    DoseRow(resolved: resolved, showNames: showNames, timing: WidgetTimeLine.dated(resolved, dayParts: dayParts))
                }
                ForEach(rows.upcoming) { resolved in
                    DoseRow(resolved: resolved, showNames: showNames, timing: WidgetTimeLine.dated(resolved, dayParts: dayParts, slot: false))
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

// MARK: - Large: Today, Tomorrow, Upcoming, every part always shown

struct LargeWidgetView: View {
    let sections: ResolvedWidgetSections
    let showNames: Bool
    var dayParts: DayParts = .standard

    /// Five rows beside three labels; two "Nothing …" lines leave room for a sixth.
    private var maxRows: Int {
        let emptyParts = [sections.tomorrow.isEmpty, sections.upcoming.isEmpty].filter { $0 }.count
        return emptyParts == 2 ? 6 : 5
    }

    var body: some View {
        let rows = WidgetRows(sections: sections, rows: maxRows)
        Column(spacing: .s) {
            HStack {
                Text("Today")
                    .textRole(.widgetName)
                Spacer()
                OverdueBadge(sections: sections)
            }
            if sections.today.isEmpty {
                DoneTodayLabel()
            }
            ForEach(rows.today) { resolved in
                DoseRow(resolved: resolved, showNames: showNames, timing: resolved.item.timeText(dayParts: dayParts))
            }
            moreLine(rows.hiddenToday)

            sectionLabel("Tomorrow")
            if sections.tomorrow.isEmpty {
                emptyLine("Nothing tomorrow")
            }
            ForEach(rows.tomorrow) { resolved in
                DoseRow(resolved: resolved, showNames: showNames, timing: resolved.item.slotOrTimeText(dayParts: dayParts))
            }
            moreLine(rows.hiddenTomorrow)

            sectionLabel("Upcoming")
            if sections.upcoming.isEmpty {
                emptyLine("Nothing else scheduled")
            }
            ForEach(rows.upcoming) { resolved in
                DoseRow(resolved: resolved, showNames: showNames, timing: WidgetTimeLine.dated(resolved, dayParts: dayParts))
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func sectionLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textRole(.sectionLabel)
            .padding(.top, .xs)
    }

    private func emptyLine(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .textRole(.helper)
    }

    @ViewBuilder
    private func moreLine(_ hidden: Int) -> some View {
        if hidden > 0 {
            Text("+\(hidden) more")
                .textRole(.meta)
        }
    }
}

/// The rows that fit, shared out by `TodayWidgetSnapshot.Sections.rowCounts`.
struct WidgetRows {
    var today: [ResolvedWidgetItem]
    var tomorrow: [ResolvedWidgetItem]
    var upcoming: [ResolvedWidgetItem]
    var hiddenToday: Int
    var hiddenTomorrow: Int

    init(sections: ResolvedWidgetSections, rows: Int) {
        let counts = TodayWidgetSnapshot.Sections.rowCounts(
            available: [sections.today.count, sections.tomorrow.count, sections.upcoming.count], rows: rows
        )
        today = Array(sections.today.prefix(counts[0]))
        tomorrow = Array(sections.tomorrow.prefix(counts[1]))
        upcoming = Array(sections.upcoming.prefix(counts[2]))
        hiddenToday = sections.today.count - counts[0]
        hiddenTomorrow = sections.tomorrow.count - counts[1]
    }
}

struct OverdueBadge: View {
    let sections: ResolvedWidgetSections

    var body: some View {
        let count = sections.today.filter { $0.status == .overdue }.count
        if count > 0 {
            Text("\(count) overdue")
                .textRole(.caption.weighted(.semibold))
                .foregroundStyle(.tone(.danger, .onFill))
                .padding(.horizontal, .s)
                .padding(.vertical, .xxs)
                .background(Capsule().fill(.tone(.danger, .fill)))
                .widgetAccentable()
        }
    }
}

struct DoneTodayLabel: View {
    var body: some View {
        Label {
            Text("All done today")
                .textRole(.caption.weighted(.semibold))
        } icon: {
            Image(systemName: "checkmark.circle.fill")
        }
        .foregroundStyle(.tone(.success))
        .widgetAccentable()
    }
}

/// Timing lines for doses after today.
enum WidgetTimeLine {
    /// "in 4 days · Evening", or just "Evening" tomorrow: the small widget's line under the day.
    static func after(_ resolved: ResolvedWidgetItem, dayParts: DayParts) -> String {
        let slot = resolved.item.slotOrTimeText(dayParts: dayParts)
        return resolved.inDaysText.map { "\($0) · \(slot)" } ?? slot
    }

    /// "Tomorrow · Morning", "Friday · in 4 days · Evening"; `slot: false` drops the slot
    /// after "in N days" where a row is short of room.
    static func dated(_ resolved: ResolvedWidgetItem, dayParts: DayParts, slot: Bool = true) -> String {
        let slotText = resolved.item.slotOrTimeText(dayParts: dayParts)
        let parts = [resolved.dayText, resolved.inDaysText, (slot || resolved.inDaysText == nil) ? slotText : nil]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}

// MARK: - Row

struct DoseRow: View {
    let resolved: ResolvedWidgetItem
    let showNames: Bool
    /// "by 12:00 PM", "Tomorrow · Morning", "Friday · in 4 days · Evening".
    let timing: String

    private var item: WidgetDoseItem { resolved.item }
    private var color: ThemeColor { WidgetStatusStyle.color(resolved.status) }

    var body: some View {
        Row(spacing: .m) {
            MedicationMark(item: item, size: 28)

            Column(spacing: .none) {
                Text(showNames ? item.displayName : WidgetStatusStyle.title(resolved.status))
                    .textRole(.widgetRowTitle)
                    .lineLimit(1)
                Row(spacing: .xs) {
                    Text(timing)
                    if item.takeWithFood {
                        Image(systemName: "fork.knife")
                    }
                }
                .textRole(.helper)
                .lineLimit(1)
                // "by 12:00 PM home · 6:00 PM here" or "Morning (Paris) · by 12:00 PM ·
                // Home: Night" away from the home zone.
                .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 4) // ds-allow: the least gap before the status mark

            Image(systemName: WidgetStatusStyle.symbol(resolved.status))
                .font(.footnote)
                .foregroundStyle(color)
                .widgetAccentable()
        }
    }
}

// MARK: - Medication mark

/// The medication's kind (pill, syringe, …) on its own hue, as its avatar is tinted in the
/// app. Carries no name, so it shows in discreet mode too.
struct MedicationMark: View {
    let item: WidgetDoseItem
    let size: CGFloat

    var body: some View {
        Image(systemName: item.kindSymbol)
            .font(.system(size: size * 0.45, weight: .semibold)) // ds-allow: the symbol scales with its circle
            .foregroundStyle(.white) // ds-allow: on the per-medication hue, as the app's avatar draws it
            .frame(width: size, height: size)
            .background(Circle().fill(Color(hue: item.avatarHue / 360, saturation: 0.55, brightness: 0.75))) // ds-allow: per-medication hue
            .widgetAccentable()
            .accessibilityHidden(true)
    }
}

// MARK: - Empty state

struct AllDoneView: View {
    let compact: Bool

    var body: some View {
        Column(alignment: .center, spacing: compact ? .s : .m) {
            Image(systemName: "checkmark.circle.fill")
                .font(compact ? .title : .largeTitle)
                .foregroundStyle(.tone(.success))
                .widgetAccentable()
            Text("Nothing coming up")
                .textRole(compact ? .helper : .widgetName.colored(.secondary))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The widget's text roles (Dynamic Type styles, the theme's design).
extension TextRole {
    static let widgetName = TextRole("widgetName", style: .headline, usesDisplayDesign: true)
    static let widgetTime = TextRole("widgetTime", style: .subheadline, color: .secondary)
    static let widgetRowTitle = TextRole("widgetRowTitle", style: .subheadline, weight: .medium)
}
