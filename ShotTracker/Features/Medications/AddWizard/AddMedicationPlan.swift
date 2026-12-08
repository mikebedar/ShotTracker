import Foundation

/// The guided Add Medication flow (2026-12-06: "Adding a new med is a bit painful. Could we add a guided wizard that
/// broke things down into understandable steps, one or two options per screen? … a forking flow — if I pick a weekly
/// dose the options should have different defaults and a different set of screens").
///
/// Pure: the answers, which steps they lead to, and the defaults each branch suggests. `AddMedicationWizard` draws it
/// on Atelier's `WizardModel`; `AddMedicationPlanTests` covers the forks.
///
/// **Defaults follow the answers until the person picks one.** Choosing Injection suggests once a week; once a week
/// suggests "Any time" that day and counting from the last dose; twice a day suggests morning and evening and skipping
/// a missed dose. A field the person sets themselves (`Field`) stops following.
struct AddMedicationPlan {
    /// One screen of the flow. The raw value is the step's id in `WizardModel` and in UI-test identifiers.
    enum Step: String, CaseIterable, Identifiable {
        case name, strength, kind, often
        /// Daily only.
        case timesADay
        /// Weekly only.
        case weekdays
        /// Every few days only.
        case interval
        /// Monthly only.
        case monthDay
        /// On/off cycle only.
        case cycle
        case when, late, reminders, supply
        /// Only when supply is tracked.
        case supplyAmount
        case review

        var id: String { rawValue }

        /// The short title (navigation bar, review sections).
        var title: String {
            switch self {
            case .name: String(localized: "Medication", comment: "Add wizard step")
            case .strength: String(localized: "Strength", comment: "Add wizard step")
            case .kind: String(localized: "Type", comment: "Add wizard step")
            case .often: String(localized: "How Often", comment: "Add wizard step")
            case .timesADay: String(localized: "Times a Day", comment: "Add wizard step")
            case .weekdays: String(localized: "Day of the Week", comment: "Add wizard step")
            case .interval: String(localized: "Days Apart", comment: "Add wizard step")
            case .monthDay: String(localized: "Day of the Month", comment: "Add wizard step")
            case .cycle: String(localized: "On and Off", comment: "Add wizard step")
            case .when: String(localized: "Time of Day", comment: "Add wizard step")
            case .late: String(localized: "If You're Late", comment: "Add wizard step")
            case .reminders: String(localized: "Reminders", comment: "Add wizard step")
            case .supply: String(localized: "Supply", comment: "Add wizard step")
            case .supplyAmount: String(localized: "How Much", comment: "Add wizard step")
            case .review: String(localized: "Review", comment: "Add wizard step")
            }
        }

        var systemImage: String {
            switch self {
            case .name: "magnifyingglass"
            case .strength: "shippingbox"
            case .kind: "pills"
            case .often, .weekdays, .interval, .monthDay, .cycle: "calendar"
            case .timesADay, .when: "clock"
            case .late: "clock.arrow.circlepath"
            case .reminders: "bell"
            case .supply, .supplyAmount: "cross.vial"
            case .review: "checklist"
            }
        }
    }

    /// "How often?": each answer has its own next screen.
    enum Rhythm: String, CaseIterable, Identifiable {
        case daily, weekly, everyFewDays, monthly, cycle

        var id: String { rawValue }

        var frequency: ScheduleFrequency {
            switch self {
            case .daily: .daily
            case .weekly: .weekly
            case .everyFewDays: .intervalDays
            case .monthly: .monthly
            case .cycle: .cycle
            }
        }

        /// The screen after "How often?".
        var detailStep: Step {
            switch self {
            case .daily: .timesADay
            case .weekly: .weekdays
            case .everyFewDays: .interval
            case .monthly: .monthDay
            case .cycle: .cycle
            }
        }

        var title: String {
            switch self {
            case .daily: String(localized: "Every day", comment: "Add wizard: how often")
            case .weekly: String(localized: "Every week", comment: "Add wizard: how often")
            case .everyFewDays: String(localized: "Every few days", comment: "Add wizard: how often")
            case .monthly: String(localized: "Once a month", comment: "Add wizard: how often")
            case .cycle: String(localized: "Days on, days off", comment: "Add wizard: how often")
            }
        }

        var detail: String {
            switch self {
            case .daily: String(localized: "Once or several times a day.", comment: "Add wizard: how often")
            case .weekly: String(localized: "On one or more days of the week, like a weekly shot.", comment: "Add wizard: how often")
            case .everyFewDays: String(localized: "A set number of days apart, like every 2 weeks.", comment: "Add wizard: how often")
            case .monthly: String(localized: "On the same date each month.", comment: "Add wizard: how often")
            case .cycle: String(localized: "A run of days on, then a break, like 21 on and 7 off.", comment: "Add wizard: how often")
            }
        }

        var systemImage: String {
            switch self {
            case .daily: "sun.max"
            case .weekly: "calendar.badge.clock"
            case .everyFewDays: "arrow.left.and.right"
            case .monthly: "calendar"
            case .cycle: "repeat"
            }
        }
    }

    /// Answers the person set themselves: they stop following the other answers.
    enum Field: Hashable {
        case rhythm, timing, missedDose, supplyAmounts
    }

    private(set) var draft: MedicationDraft
    private(set) var rhythm: Rhythm = .daily
    private(set) var timesADay = 1
    /// The medication picked from the lookup, if any (nil: the name as typed).
    private(set) var lookupResult: MedicationLookupResult?
    /// The strength picked for it; `strengthChosen` also covers "Not listed".
    private(set) var variant: MedicationVariant?
    private(set) var boxText: String?
    private(set) var strengthChosen = false
    private(set) var touched: Set<Field> = []

    private let calendar: Calendar

    init(today: Date = .now, calendar: Calendar = .current, homeTimeZone: TimeZone = .current) {
        self.calendar = calendar
        var draft = MedicationDraft()
        draft.anchorDate = calendar.startOfDay(for: today)
        draft.homeTimeZoneIdentifier = homeTimeZone.identifier
        draft.weekdays = [calendar.component(.weekday, from: today)]
        draft.dayOfMonth = calendar.component(.day, from: today)
        draft.exactTimeDefault()
        self.draft = draft
        applyDefaults()
    }

    // MARK: - The steps

    /// The screens for the answers so far, in order: the forks are the strength (only for a looked-up medication
    /// with several), the screen after "How often?" (times a day, weekdays, days apart, day of the month or on/off
    /// days) and "How much" (only when tracking supply).
    var steps: [Step] {
        var steps: [Step] = [.name]
        if needsStrength { steps.append(.strength) }
        steps += [.kind, .often, rhythm.detailStep, .when, .late, .reminders, .supply]
        if draft.tracksSupply { steps.append(.supplyAmount) }
        steps.append(.review)
        return steps
    }

    var needsStrength: Bool { (lookupResult?.variants.count ?? 0) > 1 }

    /// Why Continue is off on `step`, nil when it can go on.
    func blocker(for step: Step) -> String? {
        switch step {
        case .name:
            draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? String(localized: "Type the medication's name.", comment: "Add wizard: name missing") : nil
        case .strength:
            strengthChosen ? nil : String(localized: "Pick the strength on your box, or Not listed.", comment: "Add wizard")
        case .weekdays:
            draft.weekdays.isEmpty ? String(localized: "Pick at least one day.", comment: "Add wizard") : nil
        case .when:
            if isSeveralADay, draft.timings.count != timesADay {
                String(localized: "Pick \(timesADay) times.", comment: "Add wizard: daily doses need this many times")
            } else {
                nil
            }
        default:
            nil
        }
    }

    // MARK: - Answers

    mutating func setName(_ name: String) {
        draft.displayName = name
    }

    /// A lookup result (nil: use the name as typed). Its route suggests the kind; one strength is chosen at once.
    mutating func setLookupResult(_ result: MedicationLookupResult?) {
        guard result?.id != lookupResult?.id || result?.canonicalName != lookupResult?.canonicalName else { return }
        lookupResult = result
        variant = nil
        boxText = nil
        strengthChosen = false
        if let result {
            draft.canonicalName = result.canonicalName
            draft.normalizedMedicationCode = result.rxNormCode ?? ""
            if result.variants.count <= 1 {
                chooseStrength(result.variants.first ?? MedicationVariant(strengthAndForm: "", rxcui: result.rxNormCode), boxText: nil)
            }
            setKind(inferredMedicationKind(fromRouteSummary: result.routeSummary))
        } else {
            draft.canonicalName = ""
            draft.normalizedMedicationCode = ""
            draft.selectedStrengthAndForm = nil
        }
    }

    /// A strength from the lookup (nil: "Not listed").
    mutating func chooseStrength(_ variant: MedicationVariant?, boxText: String?) {
        self.variant = variant
        self.boxText = boxText
        strengthChosen = true
        if let variant, let lookupResult {
            let selection = MedicationSelection(result: lookupResult, variant: variant, boxText: boxText)
            draft.selectedStrengthAndForm = selection.strengthText
            draft.normalizedMedicationCode = variant.rxcui ?? lookupResult.rxNormCode ?? ""
        } else {
            draft.selectedStrengthAndForm = nil
            draft.normalizedMedicationCode = lookupResult?.rxNormCode ?? ""
        }
    }

    /// The selection the drug label fetch and the saved strength come from.
    var selection: MedicationSelection? {
        guard let lookupResult, let variant else { return nil }
        return MedicationSelection(result: lookupResult, variant: variant, boxText: boxText)
    }

    mutating func setKind(_ kind: MedicationKind) {
        draft.kind = kind
        if kind != .oral { draft.takeWithFood = false }
        applyDefaults()
    }

    /// The Apothecary artwork ("Looks like"); nil = the kind's default.
    mutating func setVessel(_ vessel: MedicationVessel?) {
        draft.vessel = vessel
    }

    /// The artwork's colour; nil = from the new medication's hue.
    mutating func setVesselGlass(_ glass: VesselGlass?) {
        draft.vesselGlass = glass
    }

    mutating func setTakeWithFood(_ value: Bool) {
        draft.takeWithFood = value && draft.kind == .oral
    }

    mutating func setRhythm(_ rhythm: Rhythm) {
        self.rhythm = rhythm
        touched.insert(.rhythm)
        applyDefaults()
    }

    mutating func setTimesADay(_ count: Int) {
        let count = min(max(count, 1), 4)
        guard count != timesADay else { return }
        timesADay = count
        // A different number of doses needs a different set of times: start again from the suggestion.
        touched.remove(.timing)
        applyDefaults()
    }

    mutating func setWeekdays(_ weekdays: Set<Int>) {
        draft.weekdays = weekdays
    }

    mutating func setIntervalDays(_ days: Int) {
        draft.intervalDays = min(max(days, 2), 90)
        applyDefaults()
    }

    mutating func setDayOfMonth(_ day: Int) {
        draft.dayOfMonth = min(max(day, 1), 31)
    }

    mutating func setCycle(onDays: Int, offDays: Int) {
        draft.cycleOnDays = min(max(onDays, 1), 90)
        draft.cycleOffDays = min(max(offDays, 1), 90)
    }

    /// The first dose's day (every few days, on/off cycles).
    mutating func setStartDate(_ date: Date) {
        draft.anchorDate = calendar.startOfDay(for: date)
    }

    /// One time of day (the single-dose screen).
    mutating func setSlot(_ kind: TimingAnchorKind) {
        var timing = DailyTiming(kind: kind)
        if kind == .exactTime {
            timing.exactTime = draft.timings.first(where: { $0.kind == .exactTime })?.exactTime ?? MedicationDraft.defaultExactTime
        }
        draft.timings = [timing]
        touched.insert(.timing)
        applyDefaults()
    }

    mutating func setExactTime(_ time: ClockTime) {
        guard let index = draft.timings.firstIndex(where: { $0.kind == .exactTime }) else { return }
        draft.timings[index].exactTime = time
        touched.insert(.timing)
    }

    /// Several named times (the several-a-day screen), in the day's order.
    mutating func setSlots(_ kinds: Set<TimingAnchorKind>) {
        draft.timings = Self.dayOrder.filter(kinds.contains).map { DailyTiming(kind: $0) }
        touched.insert(.timing)
        applyDefaults()
    }

    mutating func setMissedDosePolicy(_ policy: MissedDosePolicy) {
        draft.missedDosePolicy = policy
        touched.insert(.missedDose)
    }

    mutating func setRemindersEnabled(_ value: Bool) {
        draft.remindersEnabled = value
    }

    /// "Break through Focus": nil follows Settings' default.
    mutating func setTimeSensitive(_ value: Bool?) {
        draft.timeSensitiveOverride = value
        applyDefaults()
    }

    mutating func setTracksSupply(_ value: Bool) {
        draft.tracksSupply = value
        applyDefaults()
    }

    mutating func setSupply(perContainer: Int, onHand: Int) {
        draft.unitsPerContainer = min(max(perContainer, 1), 500)
        draft.onHandUnits = min(max(onHand, 0), 5000)
        touched.insert(.supplyAmounts)
    }

    // MARK: - What each screen offers

    /// More than one dose a day: the time screen picks several named times.
    var isSeveralADay: Bool { rhythm == .daily && timesADay > 1 }

    /// The single-dose time screen, "Any time" first where it is the suggestion.
    var singleSlotOptions: [TimingAnchorKind] {
        rhythm == .daily
            ? [.morning, .noon, .evening, .night, .bedtime, .anytime, .exactTime]
            : [.anytime, .morning, .noon, .evening, .night, .bedtime, .exactTime]
    }

    /// The several-a-day screen's named times.
    static let dayOrder: [TimingAnchorKind] = [.morning, .noon, .evening, .night, .bedtime]

    /// "If you're late": a schedule with a gap of days can move with the dose; a daily or cyclic one can't.
    var lateOptions: [MissedDosePolicy] {
        switch rhythm {
        case .weekly, .everyFewDays, .monthly: [.rescheduleFromLastDose, .keepToSchedule]
        case .daily, .cycle: [.keepToSchedule, .skipIfLate]
        }
    }

    /// The wording of a late option on this schedule.
    func lateTitle(_ policy: MissedDosePolicy) -> String {
        switch policy {
        case .rescheduleFromLastDose: String(localized: "Count from when I take it", comment: "Add wizard: late option")
        case .keepToSchedule:
            rhythm == .daily || rhythm == .cycle
                ? String(localized: "Take it late", comment: "Add wizard: late option, daily")
                : String(localized: "Keep the same day", comment: "Add wizard: late option, weekly")
        case .skipIfLate: String(localized: "Skip it and wait for the next one", comment: "Add wizard: late option")
        }
    }

    func lateDetail(_ policy: MissedDosePolicy) -> String {
        switch policy {
        case .rescheduleFromLastDose:
            String(localized: "Take it a day late and the next one moves a day later too, so the gap stays the same.", comment: "Add wizard: late option")
        case .keepToSchedule:
            rhythm == .daily || rhythm == .cycle
                ? String(localized: "A missed dose stays on the list until you take or skip it.", comment: "Add wizard: late option, daily")
                : String(localized: "A late dose doesn't move the next one; it stays on its usual day.", comment: "Add wizard: late option, weekly")
        case .skipIfLate:
            String(localized: "Best when you take it several times a day: a missed dose isn't doubled up.", comment: "Add wizard: late option")
        }
    }

    /// The supply's unit for this kind ("tablets", "doses").
    var supplyUnit: String { draft.defaultSupplyUnit }

    // MARK: - Defaults

    /// What each untouched answer suggests, given the others. Travel follows the kind and times as in the form
    /// (`TravelSettings.suggested`); the wizard doesn't ask about it.
    private mutating func applyDefaults() {
        if !touched.contains(.rhythm) {
            rhythm = draft.kind == .injection ? .weekly : .daily
        }
        draft.frequency = rhythm.frequency
        if rhythm == .everyFewDays, draft.intervalDays < 2 {
            draft.intervalDays = draft.kind == .injection ? 14 : 2
        }
        if rhythm == .cycle, draft.cycleOffDays == 0 {
            draft.cycleOnDays = 21
            draft.cycleOffDays = 7
        }
        if rhythm != .daily { timesADay = 1 }

        let suggestedTimes = Self.suggestedSlots(kind: draft.kind, rhythm: rhythm, timesADay: timesADay)
        if !touched.contains(.timing) || (isSeveralADay && draft.timings.contains { !$0.kind.isWindow || $0.kind == .anytime }) {
            draft.timings = suggestedTimes.map { DailyTiming(kind: $0) }
            if suggestedTimes.contains(.exactTime) { draft.exactTimeDefault() }
        } else if !isSeveralADay, draft.timings.count > 1 {
            draft.timings = Array(draft.timings.prefix(1))
        }

        let suggestedPolicy = Self.suggestedPolicy(kind: draft.kind, rhythm: rhythm, timesADay: timesADay)
        if !touched.contains(.missedDose) || !lateOptions.contains(draft.missedDosePolicy) {
            draft.missedDosePolicy = suggestedPolicy
            touched.remove(.missedDose)
        }
        draft.minimumIntervalDays = Self.minimumIntervalDays(rhythm: rhythm, intervalDays: draft.intervalDays)

        if !touched.contains(.supplyAmounts) {
            let perContainer = Self.suggestedUnitsPerContainer(kind: draft.kind, rhythm: rhythm)
            draft.unitsPerContainer = perContainer
            draft.onHandUnits = perContainer
        }
        draft.supplyUnitLabel = draft.defaultSupplyUnit
        draft.supplyLowThreshold = Self.suggestedLowThreshold(kind: draft.kind, rhythm: rhythm, timesADay: timesADay)

        draft.applySuggestedTravelSettings()
    }

    /// Daily pills start in the morning (twice: morning and evening…); a weekly, monthly or every-few-days dose is
    /// due "Any time" that day, so it isn't late at 8 PM.
    static func suggestedSlots(kind: MedicationKind, rhythm: Rhythm, timesADay: Int) -> [TimingAnchorKind] {
        guard rhythm == .daily else { return [.anytime] }
        switch timesADay {
        case 2: return [.morning, .evening]
        case 3: return [.morning, .noon, .evening]
        case 4: return [.morning, .noon, .evening, .bedtime]
        default: return [.morning]
        }
    }

    /// Injections every so many days count from the last dose; several a day skip a missed one; otherwise keep to
    /// the schedule.
    static func suggestedPolicy(kind: MedicationKind, rhythm: Rhythm, timesADay: Int) -> MissedDosePolicy {
        switch rhythm {
        case .weekly, .everyFewDays, .monthly: kind == .injection ? .rescheduleFromLastDose : .keepToSchedule
        case .daily: timesADay > 1 ? .skipIfLate : .keepToSchedule
        case .cycle: .keepToSchedule
        }
    }

    /// The heads-up for a rolling dose taken too soon: about half the gap.
    static func minimumIntervalDays(rhythm: Rhythm, intervalDays: Int) -> Int {
        switch rhythm {
        case .weekly: 3
        case .everyFewDays: max(1, intervalDays / 2)
        case .monthly: 14
        case .daily, .cycle: 1
        }
    }

    /// A bottle of 30 pills; a month of weekly pens; a pen or two otherwise.
    static func suggestedUnitsPerContainer(kind: MedicationKind, rhythm: Rhythm) -> Int {
        switch (kind, rhythm) {
        case (.oral, _): 30
        case (.injection, .weekly): 4
        case (.injection, .daily), (.injection, .cycle): 10
        case (.injection, _): 2
        }
    }

    /// About a week's worth, at least one dose.
    static func suggestedLowThreshold(kind: MedicationKind, rhythm: Rhythm, timesADay: Int) -> Int {
        switch rhythm {
        case .daily, .cycle: 7 * max(timesADay, 1)
        case .weekly, .everyFewDays, .monthly: 1
        }
    }
}

extension MedicationDraft {
    /// A specific time starts at 9:00 AM.
    static let defaultExactTime = ClockTime(hour: 9, minute: 0)

    fileprivate mutating func exactTimeDefault() {
        for index in timings.indices where timings[index].kind == .exactTime && timings[index].exactTime == nil {
            timings[index].exactTime = Self.defaultExactTime
        }
    }

    /// The supply unit an empty field falls back to ("tablets", "doses").
    var defaultSupplyUnit: String {
        kind == .injection ? "doses" : "tablets"
    }
}
