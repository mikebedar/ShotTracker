import AtelierTheme
import SwiftUI
import WidgetKit

// MARK: - Entry view

struct TodayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: TodayEntry

    var body: some View {
        let theme = WidgetLook.theme(entry.theme)
        TodayWidgetContent(family: family, snapshot: entry.snapshot, date: entry.date)
            .widgetURL(WidgetShared.todayDeepLink)
            // The ground is the container background, full bleed (WidgetKit drops it in the tinted and clear styles).
            // It gets the theme itself: the container background doesn't read the environment set around the content,
            // so `.surfaceRaised` there used to resolve against Atelier's default theme (a grey rim).
            .containerBackground(for: .widget) { WidgetGround().atelierTheme(theme) }
            // The app's theme (AtelierTheme only): tones, text roles, spacing, the Apothecary's Iowan titles.
            .atelierTheme(theme)
    }
}

/// The widget's layout for a family, apart from WidgetKit's container (so it can be rendered on its own).
struct TodayWidgetContent: View {
    let family: WidgetFamily
    let snapshot: TodayWidgetSnapshot
    let date: Date

    var body: some View {
        let sections = snapshot.resolvedSections(at: date)
        let style = WidgetRowStyle(showNames: snapshot.showMedicationNames, dayParts: snapshot.dayParts ?? .standard)
        Group {
            switch family {
            case .systemSmall: SmallWidgetView(sections: sections, style: style)
            case .systemLarge: LargeWidgetView(sections: sections, style: style, date: date)
            default: MediumWidgetView(sections: sections, style: style)
            }
        }
        // Past xLarge the rows can't hold a name and a time; widgets cap Dynamic Type as Apple's own do.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// How the widget dresses the person's theme.
enum WidgetLook {
    /// The theme without its window ground: a theme that paints containers lays `surface.base` behind its root, which
    /// in a widget sat inside the content margins as a dark box. `WidgetGround` is the ground instead.
    static func theme(_ theme: AtelierTheme.Theme) -> AtelierTheme.Theme {
        var theme = theme
        theme.surfaces.containers = .native
        return theme
    }

    static func isApothecary(_ theme: AtelierTheme.Theme) -> Bool {
        theme.id == ShotTrackerTheme.apothecaryID
    }
}

/// The widget's ground: the Apothecary's painted linen (day) or felt (night), else the theme's raised surface.
struct WidgetGround: View {
    @Environment(\.atelierTheme) private var theme

    var body: some View {
        if WidgetLook.isApothecary(theme) {
            Image("Apothecary/page-ground")
                .resizable(resizingMode: .tile)
        } else {
            Rectangle().fill(.surfaceRaised)
        }
    }
}

/// What every row needs to word a dose.
struct WidgetRowStyle {
    let showNames: Bool
    let dayParts: DayParts

    /// The name, or in discreet mode when the dose falls ("Morning", "8:00 AM").
    func title(_ item: WidgetDoseItem) -> String {
        showNames ? item.displayName : item.slotOrTimeText(dayParts: dayParts)
    }
}

// MARK: - Small: the most urgent dose, else the next one

struct SmallWidgetView: View {
    let sections: ResolvedWidgetSections
    let style: WidgetRowStyle
    /// "+2 more today" under the dose; off beside the medium widget's list, which shows them.
    var showsMore = true

    var body: some View {
        if let top = sections.today.first {
            HeroDose(
                item: top.item,
                badge: StatusBadge(status: top.status),
                eyebrow: nil,
                title: style.title(top.item),
                line: top.item.timeText(dayParts: style.dayParts),
                detail: top.item.detailText(dayParts: style.dayParts),
                more: showsMore ? sections.today.count - 1 : 0
            )
        } else if let next = sections.next {
            HeroDose(
                item: next.item,
                badge: nil,
                isDoneToday: true,
                eyebrow: String(localized: "Next", comment: "Widget: the next dose, after today's are done"),
                title: style.title(next.item),
                line: WidgetTimeLine.dated(next, dayParts: style.dayParts, slot: false),
                detail: nil,
                more: 0
            )
        } else {
            AllDoneView()
        }
    }
}

/// One dose, large: its vessel or mark with the status beside it, then name and time at the foot.
struct HeroDose: View {
    let item: WidgetDoseItem
    let badge: StatusBadge?
    /// Today's doses are all logged and this is the next one: "All done today" heads it (a badge beside the
    /// vessel would read as that dose's own status).
    var isDoneToday = false
    let eyebrow: String?
    let title: String
    let line: String
    let detail: String?
    let more: Int

    var body: some View {
        Column(spacing: .xxs) {
            if isDoneToday {
                DoneTodayLabel()
                    .padding(.bottom, .xs)
            }
            HStack(alignment: .top, spacing: 4) { // ds-allow: the least gap between vessel and badge
                DoseArtwork(item: item, size: isDoneToday ? 36 : 44)
                Spacer(minLength: 0)
                if let badge { badge }
            }
            Spacer(minLength: 0)
            if let eyebrow {
                Eyebrow(text: eyebrow)
            }
            Text(title)
                .textRole(.widgetName)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(line)
                .textRole(.widgetTime)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            // Away from home: the other clock, "Home: Night · by 6:00 AM".
            if let detail {
                Text(detail)
                    .textRole(.meta)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            if more > 0 {
                Text(String(localized: "+\(more) more today", comment: "Widget: further doses today beyond the one shown"))
                    .textRole(.meta)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Medium: the most urgent dose beside what comes after it

struct MediumWidgetView: View {
    let sections: ResolvedWidgetSections
    let style: WidgetRowStyle

    static let listRows = 3

    var body: some View {
        if sections.isEmpty {
            AllDoneView()
        } else {
            HStack(spacing: 0) {
                SmallWidgetView(sections: sections, style: style, showsMore: false)
                    .frame(width: 124) // ds-allow: the hero column, a small widget's content width
                Rule(vertical: true)
                    .padding(.horizontal, .m)
                list
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    /// Everything after the hero dose, one line each, its time or day at the end.
    private var list: some View {
        let rest = WidgetLaterList(sections: sections)
        let hidden = rest.items.count - Self.listRows
        return Column(spacing: .xs) {
            Row(alignment: .firstTextBaseline, spacing: .s) {
                Eyebrow(text: String(localized: "Coming up", comment: "Widget: the doses after the one shown large"))
                Spacer(minLength: 0)
                if hidden > 0 {
                    Text(String(localized: "+\(hidden) more", comment: "Widget: rows that didn't fit"))
                        .textRole(.meta)
                }
            }
            if rest.items.isEmpty {
                Text(String(localized: "Nothing else scheduled", comment: "Widget: no doses after the one shown"))
                    .textRole(.helper)
            }
            ForEach(rest.items.prefix(Self.listRows)) { resolved in
                CompactDoseRow(resolved: resolved, style: style)
            }
            Spacer(minLength: 0)
        }
    }
}

/// The doses after the one a small widget (or the medium's hero) shows: the rest of today, then tomorrow, then the
/// next dose of each other medication. When today is done the hero is the first of the later doses, so it's left out.
struct WidgetLaterList {
    let items: [ResolvedWidgetItem]

    init(sections: ResolvedWidgetSections) {
        if sections.today.isEmpty {
            items = Array((sections.tomorrow + sections.upcoming).dropFirst())
        } else {
            items = Array(sections.today.dropFirst()) + sections.tomorrow + sections.upcoming
        }
    }
}

/// The vessel beside two short lines: the name across the column's whole width (beside a time on one line, names
/// were cut to "Prednis…" on a phone), then its time today ("by 3:00 PM", in the status's tone when it's due or late)
/// or its day ("Tomorrow", "Saturday").
struct CompactDoseRow: View {
    let resolved: ResolvedWidgetItem
    let style: WidgetRowStyle

    var body: some View {
        Row(spacing: .s) {
            DoseArtwork(item: resolved.item, size: 26)
            Column(spacing: .none) {
                Text(style.title(resolved.item))
                    .textRole(.widgetCompactTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                trailing
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if let day = resolved.dayText {
            Text(day).textRole(.widgetCompactLine.colored(.secondary))
        } else if resolved.status == .overdue {
            // "Overdue · Before bed": late, and which dose.
            Text("\(WidgetStatusStyle.title(.overdue)) · \(resolved.item.slotOrTimeText(dayParts: style.dayParts))")
                .textRole(.widgetCompactLine.weighted(.semibold))
                .foregroundStyle(.tone(.danger))
                .widgetAccentable()
        } else {
            Text(resolved.item.slotOrTimeText(dayParts: style.dayParts))
                .textRole(.widgetCompactLine.weighted(.medium))
                .foregroundStyle(resolved.status == .upcoming ? .contentSecondary : .tone(resolved.status.tone))
        }
    }
}

// MARK: - Large: Today, Tomorrow, Upcoming, every part always shown

struct LargeWidgetView: View {
    let sections: ResolvedWidgetSections
    let style: WidgetRowStyle
    let date: Date

    /// Five rows beside three labels; two "Nothing …" lines leave room for a sixth.
    private var maxRows: Int {
        let emptyParts = [sections.tomorrow.isEmpty, sections.upcoming.isEmpty].filter { $0 }.count
        return emptyParts == 2 ? 6 : 5
    }

    var body: some View {
        let rows = WidgetRows(sections: sections, rows: maxRows)
        Column(spacing: .s) {
            header
            if sections.today.isEmpty {
                DoneTodayLabel()
            }
            ForEach(rows.today) { resolved in
                DoseRow(resolved: resolved, style: style, timing: resolved.item.timeText(dayParts: style.dayParts), showsStatus: true)
            }
            moreLine(rows.hiddenToday)

            sectionLabel(String(localized: "Tomorrow", comment: "Widget section"))
            if sections.tomorrow.isEmpty {
                emptyLine(String(localized: "Nothing tomorrow", comment: "Widget: no doses tomorrow"))
            }
            ForEach(rows.tomorrow) { resolved in
                DoseRow(resolved: resolved, style: style, timing: resolved.item.slotOrTimeText(dayParts: style.dayParts), showsStatus: false)
            }
            moreLine(rows.hiddenTomorrow)

            sectionLabel(String(localized: "Upcoming", comment: "Widget section"))
            if sections.upcoming.isEmpty {
                emptyLine(String(localized: "Nothing else scheduled", comment: "Widget: no doses after tomorrow"))
            }
            ForEach(rows.upcoming) { resolved in
                DoseRow(resolved: resolved, style: style, timing: WidgetTimeLine.dated(resolved, dayParts: style.dayParts), showsStatus: false)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// "Today" in the theme's display face, the date at the end, a rule under both.
    private var header: some View {
        Column(spacing: .xs) {
            Row(alignment: .firstTextBaseline, spacing: .s) {
                Text(String(localized: "Today", comment: "Widget heading"))
                    .textRole(.widgetHeading)
                Spacer(minLength: 0)
                // ds-allow: the widget links only AtelierTheme (no AtelierFormat); the heading's day, "Tue, Dec 8"
                Text(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    .textRole(.helper)
            }
            Rule()
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Row(spacing: .s) {
            Eyebrow(text: title)
            Rule()
        }
        .padding(.top, .xs)
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text)
            .textRole(.helper)
    }

    @ViewBuilder
    private func moreLine(_ hidden: Int) -> some View {
        if hidden > 0 {
            Text(String(localized: "+\(hidden) more", comment: "Widget: rows that didn't fit"))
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

/// Timing lines for doses after today.
enum WidgetTimeLine {
    /// "Tomorrow · Morning", "Friday · in 4 days · Evening"; `slot: false` drops the slot
    /// after "in N days" where a row is short of room.
    static func dated(_ resolved: ResolvedWidgetItem, dayParts: DayParts, slot: Bool = true) -> String {
        let slotText = resolved.item.slotOrTimeText(dayParts: dayParts)
        let parts = [resolved.dayText, resolved.inDaysText, (slot || resolved.inDaysText == nil) ? slotText : nil]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}

// MARK: - Row

/// Two lines beside the vessel: the name, then when; today's rows end in their status.
struct DoseRow: View {
    let resolved: ResolvedWidgetItem
    let style: WidgetRowStyle
    /// "by 12:00 PM", "Morning", "Friday · in 4 days · Evening".
    let timing: String
    let showsStatus: Bool

    private var item: WidgetDoseItem { resolved.item }

    var body: some View {
        Row(spacing: .m) {
            DoseArtwork(item: item, size: 32)

            Column(spacing: .none) {
                Text(style.title(item))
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
                // "by 12:00 PM home · 6:00 PM here" or "Morning (Paris) · by 12:00 PM · Home: Night" away from home.
                .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 4) // ds-allow: the least gap before the status

            // Due, overdue and snoozed; "Upcoming" on every later row was noise.
            if showsStatus, resolved.status != .upcoming {
                StatusBadge(status: resolved.status)
            }
        }
    }
}

// MARK: - Pieces

/// A dose's status as a word on its tone's quiet fill, like the app's badges (the word carries it, no icon).
struct StatusBadge: View {
    let title: String
    let tone: Tone

    init(title: String, tone: Tone) {
        self.title = title
        self.tone = tone
    }

    init(status: WidgetDoseStatus) {
        self.init(title: WidgetStatusStyle.title(status), tone: status.tone)
    }

    var body: some View {
        // ds-allow: Atelier's Badge isn't in AtelierTheme, the only product a widget links
        Text(title)
            .textRole(.widgetBadge)
            .foregroundStyle(.tone(tone))
            .lineLimit(1)
            .padding(.horizontal, .s)
            .padding(.vertical, .xxs)
            .background(Capsule().fill(.tone(tone, .subtleFill)))
            .widgetAccentable()
    }
}

/// Small engraved capitals naming a part of the widget ("COMING UP", "TOMORROW").
struct Eyebrow: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .textRole(.widgetEyebrow)
            .tracking(0.8)
            .lineLimit(1)
    }
}

/// A hairline: brass under the Apothecary (its strong border), the theme's subtle border otherwise.
struct Rule: View {
    var vertical = false
    @Environment(\.atelierTheme) private var theme

    var body: some View {
        let colour: ThemeColor = WidgetLook.isApothecary(theme) ? .borderStrong : .borderSubtle
        if vertical {
            Rectangle().fill(colour).frame(width: 1) // ds-allow: a hairline
        } else {
            Rectangle().fill(colour).frame(height: 1) // ds-allow: a hairline
        }
    }
}

struct DoneTodayLabel: View {
    var body: some View {
        Label {
            Text(String(localized: "All done today", comment: "Widget: every dose today is logged"))
                .textRole(.caption.weighted(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } icon: {
            Image(systemName: "checkmark.circle.fill")
        }
        .labelStyle(.titleAndIcon)
        .foregroundStyle(.tone(.success))
        .widgetAccentable()
    }
}

// MARK: - Artwork

/// Under the Apothecary the medication's painted vessel in its glass colour, as in the app; otherwise (or for a
/// snapshot written before vessels) its kind on its hue.
struct DoseArtwork: View {
    let item: WidgetDoseItem
    let size: CGFloat
    @Environment(\.atelierTheme) private var theme

    var body: some View {
        if WidgetLook.isApothecary(theme), let name = item.vesselImageName {
            Image("Apothecary/\(name)")
                .resizable()
                // Tinted and clear home screens: the glass in greys, which the system then tints.
                .widgetAccentedRenderingMode(.desaturated)
                .scaledToFit()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            MedicationMark(item: item, size: size * 0.8)
                .frame(width: size, height: size)
        }
    }
}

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
    var body: some View {
        // ds-allow: Atelier's EmptyState isn't in AtelierTheme, the only product a widget links
        Column(alignment: .center, spacing: .s) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.tone(.success))
                .widgetAccentable()
            Text(String(localized: "All clear", comment: "Widget: nothing scheduled at all"))
                .textRole(.widgetName)
            Text(String(localized: "Nothing coming up", comment: "Widget: nothing scheduled at all"))
                .textRole(.helper)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The widget's text roles (Dynamic Type styles; the theme's display face for names and headings).
extension TextRole {
    static let widgetHeading = TextRole("widgetHeading", style: .title3, usesHeadingWeight: true, usesDisplayDesign: true)
    static let widgetName = TextRole("widgetName", style: .headline, usesDisplayDesign: true)
    static let widgetTime = TextRole("widgetTime", style: .subheadline, color: .secondary)
    static let widgetRowTitle = TextRole("widgetRowTitle", style: .subheadline, weight: .medium)
    static let widgetCompactTitle = TextRole("widgetCompactTitle", style: .footnote, weight: .semibold)
    static let widgetCompactLine = TextRole("widgetCompactLine", style: .caption2)
    static let widgetBadge = TextRole("widgetBadge", style: .caption2, weight: .semibold)
    static let widgetEyebrow = TextRole("widgetEyebrow", style: .caption2, weight: .semibold, usesDisplayDesign: true, color: .secondary)
}
