import Atelier
import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(\.appDependencies) private var dependencies
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\ScheduledDose.scheduledAt)]) private var doses: [ScheduledDose]
    @Query(
        filter: #Predicate<Medication> { $0.isActive },
        sort: [SortDescriptor(\Medication.displayName)]
    ) private var medications: [Medication]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.atelierTheme) private var theme
    @AppStorage("todayView.mode") private var viewModeRawValue = TodayViewMode.list.rawValue
    @State private var selectedCalendarDate = Calendar.current.startOfDay(for: .now)
    @Environment(\.presenter) private var presenter
    @Environment(\.undoManager) private var undoManager
    /// The haptic of the last dose action (Take: success, Skip: warning, Snooze/Undo: a light tap).
    @State private var feedbackPulse: FeedbackPulse?

    private var performer: DoseActionPerformer {
        DoseActionPerformer(presenter: presenter, dependencies: dependencies, context: modelContext, undoManager: undoManager)
    }

    /// Roughly one `SimpleDoseRow` (~52pt artwork + text) plus the section's vertical
    /// padding — the floor the calendar-mode day list should never shrink below.
    @ScaledMetric(relativeTo: .body) private var minimumDayListHeight: CGFloat = 140

    private var viewMode: TodayViewMode {
        get { TodayViewMode(rawValue: viewModeRawValue) ?? .list }
        nonmutating set { viewModeRawValue = newValue.rawValue }
    }

    /// Every persisted dose of an active medication — resolved ones included, so the
    /// calendar shows what was taken, skipped or missed on past days (and today's taken
    /// doses don't vanish from the selected day's list).
    private var calendarDoses: [ScheduledDose] {
        doses.filter { $0.medication?.isActive != false }
    }

    private var calendar: Calendar {
        Calendar.current
    }

    /// The calendar page bound also set on `DoseCalendarView`'s `availableDateRange` —
    /// forecast generation only needs to cover what the user can actually scroll to.
    private var forecastRange: ClosedRange<Date>? {
        guard
            let start = calendar.date(byAdding: .day, value: DoseRepository.materializationLookaheadDays + 1, to: .now),
            let end = calendar.date(byAdding: .year, value: 2, to: .now),
            start <= end
        else { return nil }
        return start...end
    }

    /// Occurrences beyond the persisted materialization window, computed live — see
    /// `DoseForecastService`. Never persisted; read-only, dimmed in the UI.
    private var forecastItems: [DisplayDoseItem] {
        guard let forecastRange else { return [] }
        return DoseForecastService.occurrences(
            for: medications,
            engine: dependencies.scheduleEngine,
            in: forecastRange,
            preferences: dependencies.preferencesStore.preferences
        )
    }

    /// Persisted + forecasted doses combined, for calendar display only.
    private var calendarDisplayItems: [DisplayDoseItem] {
        let persisted = calendarDoses.map { dose in
            DisplayDoseItem(dose: dose, status: dependencies.statusEvaluator.effectiveStatus(for: dose))
        }
        return persisted + forecastItems
    }

    private var selectedDayDoses: [DisplayDoseItem] {
        let dayStart = calendar.startOfDay(for: selectedCalendarDate)
        let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart

        return calendarDisplayItems
            .filter { $0.dose.scheduledAt >= dayStart && $0.dose.scheduledAt < nextDay }
            .sorted { $0.dose.scheduledAt < $1.dose.scheduledAt }
    }

    private var calendarSummaries: [CalendarDaySummary] {
        Dictionary(grouping: calendarDisplayItems, by: { calendar.startOfDay(for: $0.dose.scheduledAt) })
            .map { day, items in
                CalendarDaySummary(
                    date: day,
                    count: items.count,
                    primaryStatus: items.map(\.status).min(by: { $0.priority < $1.priority }) ?? .upcoming,
                    isForecasted: items.allSatisfy(\.isForecasted)
                )
            }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        NavigationStack {
            // Re-render every minute so a dose flips upcoming → due → overdue on screen
            // as its window opens and closes, not only when something else changes.
            TimelineView(.everyMinute) { _ in
                if viewMode == .list {
                    listModeContent
                } else {
                    calendarModeContent
                }
            }
            .navigationTitle(navigationTitle)
            // Under the Apothecary the list draws its own title with the engraved sprig beside it (`listTitle`); the
            // bar stays inline, holding the List/Calendar switch, and still names the screen "Today".
            .navigationBarTitleDisplayMode(viewMode == .list && !drawsOwnTitle ? .large : .inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("View Mode", selection: Binding(
                        get: { viewMode },
                        set: { viewMode = $0 }
                    )) {
                        ForEach(TodayViewMode.allCases) { mode in
                            Image(systemName: mode.symbolName)
                                .accessibilityLabel(mode.title)
                                .tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 120) // ds-allow: two icon segments in the principal toolbar slot
                    .accessibilityIdentifier(AccessibilityID.todayViewModeSwitcher)
                }
            }
        }
        .feedback(feedbackPulse)
    }

    private var drawsOwnTitle: Bool { ApothecaryArt.isActive(theme) }

    /// "Today" in the display face with the sprig beside it, where the large title sat (the storyboard).
    private var listTitle: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) { // ds-allow: the sprig sits close to the title (storyboard)
            Text("Today")
                .textRole(.display)
                .accessibilityAddTraits(.isHeader)
            TitleSprig()
        }
    }

    private var navigationTitle: String {
        switch viewMode {
        case .list: "Today"
        case .calendar: selectedCalendarDate.formatted(.dateTime.month(.wide).year())
        }
    }

    private var listModeContent: some View {
        let buckets = TodayBucketing.bucket(
            doses: doses,
            statusFor: { dependencies.statusEvaluator.effectiveStatus(for: $0) }
        )
        let comingUpGroups = TodayBucketing.longRangeComingUp(
            medications: medications,
            statusFor: { dependencies.statusEvaluator.effectiveStatus(for: $0) },
            engine: dependencies.scheduleEngine,
            preferences: dependencies.preferencesStore.preferences,
            forecastLimit: forecastRange?.upperBound ?? calendar.date(byAdding: .year, value: 2, to: .now) ?? .now
        )

        let pendingEmpty = pendingBucketsEmpty(buckets)
        let hasAnything = !allBucketsEmpty(buckets) || !comingUpGroups.isEmpty

        return ScrollView {
            if !hasAnything {
                ContentUnavailableView(
                    "Nothing due right now",
                    systemImage: "checkmark.circle",
                    description: Text("Add a medication to start tracking doses and reminders.")
                )
                .padding(.top, Theme.Spacing.s7)
            } else {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.s6) {
                    if drawsOwnTitle { listTitle }
                    if pendingEmpty {
                        if buckets.completed.isEmpty {
                            EmptyStateBanner(
                                title: "Nothing scheduled today",
                                systemImage: "sparkles",
                                subtitle: "Enjoy your day — upcoming doses are below.",
                                tone: .accent
                            )
                        } else {
                            EmptyStateBanner(
                                title: "You're all caught up",
                                systemImage: "checkmark.circle.fill",
                                subtitle: "Every dose scheduled for today is handled."
                            )
                        }
                    }
                    bucketSection(title: "Overdue", doses: buckets.overdue, isAttention: true)
                    bucketSection(title: "Take Now", doses: buckets.takeNow)
                    bucketSection(title: "Coming Up Soon", doses: buckets.comingUpSoon)
                    bucketSection(title: "Later Today", doses: buckets.laterToday)
                    bucketSection(title: "Tonight", doses: buckets.tonight)
                    bucketSection(title: "Completed", doses: buckets.completed)
                    comingUpSection(groups: comingUpGroups)
                }
                // A dose that changes bucket (taken, skipped, undone, or due as the minute turns) leaves one section and
                // arrives in the other; ids are stable, so a re-render that moves nothing plays nothing.
                .motion(.standard, value: [buckets.overdue, buckets.takeNow, buckets.comingUpSoon, buckets.laterToday,
                                           buckets.tonight, buckets.completed].map { $0.map(\.id) })
                .padding(.l)
                // iOS 27: the cards' swipe actions (Take on the leading edge, Skip trailing) outside a List.
                .swipeActionsContainer()
            }
        }
        .apothecaryPage()
        .accessibilityElement(children: .contain)
        .refreshable {
            dependencies.refreshSchedules(context: modelContext)
        }
    }

    /// True when nothing needs action today (ignores the Completed bucket).
    private func pendingBucketsEmpty(_ buckets: TodayBuckets) -> Bool {
        buckets.overdue.isEmpty && buckets.takeNow.isEmpty && buckets.comingUpSoon.isEmpty
            && buckets.laterToday.isEmpty && buckets.tonight.isEmpty
    }

    private func allBucketsEmpty(_ buckets: TodayBuckets) -> Bool {
        pendingBucketsEmpty(buckets) && buckets.completed.isEmpty
    }

    @ViewBuilder
    private func bucketSection(title: String, doses: [ScheduledDose], isAttention: Bool = false) -> some View {
        if !doses.isEmpty {
            Column(spacing: .m) {
                bucketHeader(title, count: doses.count, isAttention: isAttention)
                ForEach(doses) { dose in
                    let status = dependencies.statusEvaluator.effectiveStatus(for: dose)
                    DoseCard(
                        dose: dose,
                        status: status,
                        onTake: { takeDose(dose) },
                        onSnooze: DoseActions.canSnooze(dose, status: status) ? { snoozeDose(dose) } : nil,
                        onSkip: { skipDose(dose) },
                        onUndo: { undoDose(dose) },
                        // Only the first card of a section carries the tab: the header and badge say it too.
                        sectionTab: dose.id == doses.first?.id ? title : nil
                    )
                    .rowSwipeActions(swipeActions(for: dose, status: status))
                    // A taken dose pops into Completed (the haptic is `feedbackPulse`'s); elsewhere a card arrives as a row.
                    .motionTransition(title == "Completed" ? .pop : .row)
                }
            }
        }
    }

    /// Atelier's section header, prominent; Overdue in the danger tone with its triangle.
    private func bucketHeader(_ title: String, count: Int? = nil, isAttention: Bool = false) -> some View {
        let text = isAttention
            ? Text("\(Image(systemName: "exclamationmark.triangle.fill")) \(title)").foregroundStyle(.tone(.danger))
            : Text(title)
        return SectionHeader(title: text, count: count) { EmptyView() }
            .sectionHeaderStyle(.prominent)
    }

    /// Take on the leading edge (a full swipe takes); Skip on the trailing edge, destructive: red, and a full swipe
    /// never skips. Taken and skipped cards have none (their Undo is on the card).
    private func swipeActions(for dose: ScheduledDose, status: DoseStatus) -> [RowAction] {
        guard status != .takenOnTime, status != .takenLate, status != .skipped else { return [] }
        return [
            RowAction(id: "take", verbatim: "Take", systemImage: "checkmark",
                      identifier: AccessibilityID.swipeTakeDose(dose.id), edge: .leading, tone: .success) {
                takeDose(dose)
            },
            RowAction(id: "skip", verbatim: "Skip", systemImage: "minus.circle", role: .destructive,
                      identifier: AccessibilityID.swipeSkipDose(dose.id)) {
                skipDose(dose)
            },
        ]
    }

    private func canTakeEarly(_ item: DisplayDoseItem, doseToday: Set<UUID>) -> Bool {
        guard !item.isForecasted, let medication = item.medication else { return false }
        return !doseToday.contains(medication.id)
    }

    @ViewBuilder
    private func comingUpSection(groups: [TodayBucketing.ComingUpGroup]) -> some View {
        if !groups.isEmpty {
            let doseToday = TodayBucketing.medicationsWithADoseToday(doses)
            Column(spacing: .m) {
                bucketHeader("Coming Up")
                ForEach(groups) { group in
                    Column(alignment: .leading, spacing: .xs) {
                        DateGroupLabel(text: group.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                        ForEach(group.items) { item in
                            // A persisted next dose can be taken now (a weekly shot a day early) when
                            // its medication has nothing today; a forecast beyond the 90-day window
                            // has no row to log against.
                            ComingUpRow(
                                dose: item.dose,
                                medication: item.medication,
                                isForecasted: item.isForecasted,
                                onTakeEarly: canTakeEarly(item, doseToday: doseToday) ? { takeDose(item.dose) } : nil
                            )
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var calendarModeContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // At accessibility sizes the month alone is taller than the screen; split
            // into a fixed calendar over a scrolling list, the VStack overflowed under the
            // toolbar. Scroll the two together instead.
            ScrollView {
                VStack(spacing: 0) {
                    calendarView
                    Divider()
                    dayListTransitioning
                }
            }
            .background(Theme.Color.background)
        } else {
            VStack(spacing: 0) {
                calendarView
                    .layoutPriority(1)

                Divider()

                // This list absorbs whatever space the calendar didn't need, but never
                // shrinks below one row + padding so it can't disappear entirely.
                ScrollView {
                    dayListTransitioning
                }
                .frame(maxHeight: .infinity)
                .frame(minHeight: minimumDayListHeight)
            }
            .background(Theme.Color.background)
        }
    }

    private var calendarView: some View {
        // No fixed height here: DoseCalendarView reports its real fitting size (via
        // sizeThatFits) so the full month is always visible — a 6-week month needs
        // more room than a 4-week one, and a fixed height would crop or waste space.
        DoseCalendarView(
            summaries: calendarSummaries,
            selectedDate: $selectedCalendarDate
        )
        .padding(.horizontal)
        .accessibilityIdentifier(AccessibilityID.todayCalendarView)
    }

    /// Picking a day cross-fades its list (fade through; a dissolve under Reduce Motion) instead of snapping.
    private var dayListTransitioning: some View {
        ZStack(alignment: .topLeading) {
            dayList
                .id(selectedCalendarDate)
                .motionTransition(.fadeThrough)
        }
        .motion(.standard, value: selectedCalendarDate)
    }

    private var dayList: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
            Text(selectedCalendarDate.formatted(date: .complete, time: .omitted))
                .font(Theme.Font.display(.headline))

            if selectedDayDoses.isEmpty {
                Text("No scheduled doses for this day.")
                    .textRole(.explain)
            } else {
                ForEach(selectedDayDoses) { item in
                    SimpleDoseRow(
                        dose: item.dose,
                        medication: item.medication,
                        status: item.status,
                        isForecasted: item.isForecasted
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.s4)
    }

    private func takeDose(_ dose: ScheduledDose) {
        if let medication = dose.medication,
           let regimen = medication.regimens.active,
           let warning = DoseRescheduling.minimumIntervalWarning(for: medication, regimen: regimen) {
            Task {
                if await presenter.confirm(.takeEarly(warning.message)) { perform(.taken, dose) }
            }
        } else {
            perform(.taken, dose)
        }
    }

    private func snoozeDose(_ dose: ScheduledDose) { perform(.snoozed, dose) }

    private func skipDose(_ dose: ScheduledDose) { perform(.skipped, dose) }

    private func perform(_ action: DoseActionType, _ dose: ScheduledDose) {
        if let role = performer.perform(action, on: dose) { feedbackPulse = FeedbackPulse(role: role) }
    }

    private func undoDose(_ dose: ScheduledDose) {
        if let role = performer.undo(dose) { feedbackPulse = FeedbackPulse(role: role) }
    }
}

private enum TodayViewMode: String, CaseIterable, Identifiable {
    case list
    case calendar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: "List"
        case .calendar: "Calendar"
        }
    }

    var symbolName: String {
        switch self {
        case .list: "list.bullet"
        case .calendar: "calendar"
        }
    }
}

private extension DoseStatus {
    var priority: Int {
        switch self {
        case .overdue: 0
        case .due: 1
        case .snoozed: 2
        case .upcoming: 3
        case .takenLate: 4
        case .takenOnTime: 5
        case .skipped: 6
        }
    }
}
