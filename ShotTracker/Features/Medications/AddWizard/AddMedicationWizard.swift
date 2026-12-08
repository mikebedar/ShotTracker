import Atelier
import SwiftData
import SwiftUI

/// The guided Add Medication flow: one question per screen, each a set of Atelier `OptionCard`s, pushed on a
/// navigation stack (Back and the edge swipe go back a step). The steps come from `AddMedicationPlan` and are held by
/// Atelier's `WizardModel`, whose `setSteps` keeps the person's place when an answer changes the screens ahead. The
/// review is Atelier's `WizardReview` (Edit goes back to a step) over "How this schedule works".
///
/// "Use the full form" (first screen and review) hands everything answered so far to `EditMedicationView`.
struct AddMedicationWizard: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appDependencies) private var dependencies
    @Environment(\.presenter) private var presenter

    @State private var plan: AddMedicationPlan
    @State private var wizard: WizardModel
    @State private var searchModel = MedicationSearchModel(lookupService: AppDependencies.shared.lookupService)
    @State private var boxStrengths: [String: String] = [:]
    /// The one-page form took over: from the first screen (nothing asked yet, so its defaults keep following the
    /// kind; with no name it is the form as it always was, Lookup first) or from the review (the answers stand).
    @State private var fullForm: FullFormStart?

    private enum FullFormStart {
        case firstScreen, review
    }

    typealias Step = AddMedicationPlan.Step

    init() {
        let plan = AddMedicationPlan()
        _plan = State(initialValue: plan)
        _wizard = State(initialValue: WizardModel(steps: plan.steps.map(Self.wizardStep)))
    }

    private static func wizardStep(_ step: Step) -> WizardStep {
        WizardStep(id: step.id, verbatim: step.title, systemImage: step.systemImage)
    }

    var body: some View {
        if let fullForm {
            NavigationStack {
                switch fullForm {
                case .firstScreen where plan.draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
                    EditMedicationView()
                case .firstScreen:
                    EditMedicationView(startingDraft: plan.draft)
                case .review:
                    EditMedicationView(startingDraft: plan.draft, choicesMade: true)
                }
            }
        } else {
            NavigationStack(path: path) {
                page(.name)
                    .navigationDestination(for: Step.self) { page($0) }
            }
            .onChange(of: plan.steps) { _, steps in
                wizard.setSteps(steps.map(Self.wizardStep))
            }
        }
    }

    // MARK: - Navigation

    private var steps: [Step] { wizard.steps.compactMap { Step(rawValue: $0.id) } }

    /// The pushed screens: every step after the first, up to the current one. Back (or a swipe) shortens it.
    private var path: Binding<[Step]> {
        Binding(
            get: { Array(steps.prefix(wizard.navigation.index + 1).dropFirst()) },
            set: { newPath in
                wizard.go(to: (newPath.last ?? .name).id)
            }
        )
    }

    private func advance(from step: Step) {
        guard plan.blocker(for: step) == nil else { return }
        wizard.setSteps(plan.steps.map(Self.wizardStep))
        if step == .review {
            finish()
        } else if wizard.current?.id == step.id {
            wizard.next()
        }
    }

    private func finish() {
        let draft = plan.draft
        let medication = MedicationSaving.save(draft, to: nil, context: modelContext, dependencies: dependencies)
        // The label (Drug Info) loads after the medication is saved: a slow or missing label never holds Add up.
        if let selection = plan.selection {
            let context = modelContext
            Task {
                let info = await DrugInfoService.fetchLabel(
                    rxcui: selection.variant.rxcui ?? selection.result.rxNormCode,
                    genericName: selection.result.canonicalName
                )
                guard let info else { return }
                medication.drugLabelInfo = info
                try? context.save()
            }
        }
        presenter.toast(Toast(verbatim: String(localized: "Added \(medication.displayName)", comment: "Toast after the Add flow"), tone: .success))
        dismiss()
    }

    // MARK: - Pages

    @ViewBuilder
    private func page(_ step: Step) -> some View {
        let index = (steps.firstIndex(of: step) ?? 0) + 1
        WizardPage(
            step: step,
            number: index,
            count: steps.count,
            question: question(step),
            helper: helper(step),
            blocker: plan.blocker(for: step),
            primaryTitle: step == .review
                ? String(localized: "Add Medication", comment: "Add wizard: finish")
                : String(localized: "Continue", comment: "Add wizard: next step"),
            onContinue: { advance(from: step) }
        ) {
            content(step)
        }
        .navigationTitle(step.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if step == .name {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel", comment: "Add wizard")) { dismiss() }
                }
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "Cancel", comment: "Add wizard")) { dismiss() }
                }
            }
        }
    }

    private func question(_ step: Step) -> String {
        switch step {
        case .name: String(localized: "What are you adding?", comment: "Add wizard question")
        case .strength: String(localized: "Which strength is on your box?", comment: "Add wizard question")
        case .kind: String(localized: "How do you take it?", comment: "Add wizard question")
        case .often: String(localized: "How often?", comment: "Add wizard question")
        case .timesADay: String(localized: "How many times a day?", comment: "Add wizard question")
        case .weekdays: String(localized: "Which day of the week?", comment: "Add wizard question")
        case .interval: String(localized: "How many days apart?", comment: "Add wizard question")
        case .monthDay: String(localized: "Which day of the month?", comment: "Add wizard question")
        case .cycle: String(localized: "How many days on and off?", comment: "Add wizard question")
        case .when:
            plan.isSeveralADay
                ? String(localized: "When do you take them?", comment: "Add wizard question, several a day")
                : String(localized: "When in the day?", comment: "Add wizard question")
        case .late: String(localized: "If you take it late…", comment: "Add wizard question")
        case .reminders: String(localized: "Remind you?", comment: "Add wizard question")
        case .supply: String(localized: "Keep count of what you have?", comment: "Add wizard question")
        case .supplyAmount: String(localized: "How much do you have?", comment: "Add wizard question")
        case .review: String(localized: "Look it over", comment: "Add wizard question")
        }
    }

    private func helper(_ step: Step) -> String? {
        switch step {
        case .name: String(localized: "Type its name. Pick a match to keep its strength and label, or just use your own name for it.", comment: "Add wizard helper")
        case .strength: boxStrengths.isEmpty ? nil : String(localized: "The first line is the strength printed on the box, from the FDA's drug listings.", comment: "Add wizard helper")
        case .weekdays: firstDoseText
        case .when:
            plan.isSeveralADay
                ? String(localized: "Pick \(plan.timesADay). Each is a window: on time anywhere inside it.", comment: "Add wizard helper")
                : String(localized: "A time of day is a window: the dose is on time anywhere inside it. Change the windows in Settings.", comment: "Add wizard helper")
        case .late: String(localized: "You can always log a dose late or early; this decides what happens to the next one.", comment: "Add wizard helper")
        case .supplyAmount: String(localized: "Taking a dose counts one down. Log a refill on the medication when you get more.", comment: "Add wizard helper")
        case .review: String(localized: "You can change any of this later in Edit.", comment: "Add wizard helper")
        default: nil
        }
    }

    @ViewBuilder
    private func content(_ step: Step) -> some View {
        switch step {
        case .name: nameStep
        case .strength: strengthStep
        case .kind: kindStep
        case .often: oftenStep
        case .timesADay: timesADayStep
        case .weekdays: weekdaysStep
        case .interval: intervalStep
        case .monthDay: monthDayStep
        case .cycle: cycleStep
        case .when: whenStep
        case .late: lateStep
        case .reminders: remindersStep
        case .supply: supplyStep
        case .supplyAmount: supplyAmountStep
        case .review: reviewStep
        }
    }

    // MARK: Medication

    private var nameStep: some View {
        Column(alignment: .leading, spacing: .l) {
            TextInput(
                title: Text(String(localized: "Name", comment: "Add wizard: name field")),
                text: Binding(get: { plan.draft.displayName }, set: { plan.setName($0) }),
                prompt: Text(String(localized: "Metformin, Xyosted…", comment: "Add wizard: name field prompt"))
            )
            .componentIdentifier(AccessibilityID.wizardNameField)

            if searchModel.isSearching {
                ProgressView(String(localized: "Searching", comment: "Add wizard: lookup running"))
            }

            if !lookupOptions.isEmpty {
                Column(alignment: .leading, spacing: .s) {
                    SectionHeader(verbatim: String(localized: "Matches", comment: "Add wizard: lookup results"))
                    OptionCardGroup(
                        selection: Binding(
                            get: { plan.lookupResult?.id },
                            set: { id in plan.setLookupResult(lookupOptions.first { $0.id == id }?.result) }
                        ),
                        options: lookupOptions,
                        id: \.id
                    ) { option in
                        if let result = option.result {
                            OptionCard(verbatim: result.displayName, description: lookupDetail(result), systemImage: inferredMedicationKind(fromRouteSummary: result.routeSummary).symbolName)
                        } else {
                            OptionCard(
                                verbatim: String(localized: "Just “\(plan.draft.displayName.trimmingCharacters(in: .whitespaces))”", comment: "Add wizard: don't use a lookup match"),
                                description: String(localized: "None of these: use the name as typed.", comment: "Add wizard"),
                                systemImage: "character.cursor.ibeam"
                            )
                        }
                    }
                    .componentIdentifier(AccessibilityID.wizardChoices(Step.name.id))
                }
            } else if let message = searchModel.errorMessage {
                Text(message).textRole(.helper)
            }

            Button(String(localized: "Use the full form instead", comment: "Add wizard: switch to the one-page form")) {
                fullForm = .firstScreen
            }
            .linkButtonStyle()
            .frame(minHeight: TouchTarget.minimum)
            .accessibilityIdentifier(AccessibilityID.wizardFullFormButton)
        }
        .task(id: plan.draft.displayName) {
            searchModel.query = plan.draft.displayName
            await searchModel.search()
        }
    }

    /// A lookup match, or (`result` nil) "use the name as typed".
    private struct LookupOption: Identifiable {
        let result: MedicationLookupResult?
        var id: UUID? { result?.id }
    }

    /// The matches (the one picked stays first even when a later search no longer finds it), then "as typed".
    private var lookupOptions: [LookupOption] {
        var results = Array(searchModel.results.prefix(5))
        if let picked = plan.lookupResult, !results.contains(where: { $0.id == picked.id }) {
            results.insert(picked, at: 0)
        }
        guard !results.isEmpty else { return [] }
        return results.map { LookupOption(result: $0) } + [LookupOption(result: nil)]
    }

    private func lookupDetail(_ result: MedicationLookupResult) -> String? {
        let strengths = result.variants.prefix(2).map(\.strengthAndForm).joined(separator: ", ")
        let parts = [result.routeSummary, strengths.isEmpty ? nil : strengths].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private enum StrengthChoice: Hashable {
        case unchosen, notListed, variant(UUID)
    }

    private struct StrengthOption: Identifiable {
        let variant: MedicationVariant?
        var id: StrengthChoice { variant.map { .variant($0.id) } ?? .notListed }
    }

    private var strengthSelection: Binding<StrengthChoice> {
        Binding(
            get: {
                guard plan.strengthChosen else { return StrengthChoice.unchosen }
                guard let variant = plan.variant else { return StrengthChoice.notListed }
                return StrengthChoice.variant(variant.id)
            },
            set: { (choice: StrengthChoice) in
                let variants = plan.lookupResult?.variants ?? []
                if case .variant(let id) = choice, let variant = variants.first(where: { $0.id == id }) {
                    plan.chooseStrength(variant, boxText: boxText(for: variant))
                } else {
                    plan.chooseStrength(nil, boxText: nil)
                }
            }
        )
    }

    private var strengthOptions: [StrengthOption] {
        (plan.lookupResult?.variants ?? []).map { StrengthOption(variant: $0) } + [StrengthOption(variant: nil)]
    }

    private var strengthStep: some View {
        OptionCardGroup(selection: strengthSelection, options: strengthOptions, id: \.id) { (option: StrengthOption) in
            strengthCard(option)
        }
        .componentIdentifier(AccessibilityID.wizardChoices(Step.strength.id))
        .task(id: plan.lookupResult?.id) {
            boxStrengths = await PackageStrengthService.boxStrengths(rxcuis: (plan.lookupResult?.variants ?? []).compactMap(\.rxcui))
        }
    }

    @ViewBuilder
    private func strengthCard(_ option: StrengthOption) -> some View {
        if let variant = option.variant {
            if let box = boxText(for: variant) {
                OptionCard(verbatim: box, description: variant.strengthAndForm)
            } else {
                OptionCard(verbatim: variant.strengthAndForm)
            }
        } else {
            OptionCard(
                verbatim: String(localized: "Not listed", comment: "Add wizard: strength isn't one of these"),
                description: String(localized: "Add it without a strength; you can write it in the notes.", comment: "Add wizard"),
                systemImage: "questionmark.circle"
            )
        }
    }

    private func boxText(for variant: MedicationVariant) -> String? {
        PackageStrengthService.boxText(variant.rxcui.flatMap { boxStrengths[$0] }, beside: variant.strengthAndForm)
    }

    private var kindStep: some View {
        Column(alignment: .leading, spacing: .l) {
            OptionCardGroup(
                selection: Binding(get: { plan.draft.kind }, set: { plan.setKind($0) }),
                options: MedicationKind.allCases
            ) { kind in
                switch kind {
                case .oral:
                    OptionCard(verbatim: String(localized: "By mouth", comment: "Add wizard: oral"), description: String(localized: "A pill, tablet, capsule or liquid.", comment: "Add wizard"), systemImage: kind.symbolName)
                case .injection:
                    OptionCard(verbatim: String(localized: "Injection", comment: "Add wizard"), description: String(localized: "A shot, pen or auto-injector.", comment: "Add wizard"), systemImage: kind.symbolName)
                }
            }
            .componentIdentifier(AccessibilityID.wizardChoices(Step.kind.id))

            if plan.draft.kind == .oral {
                Toggle(String(localized: "Take with food", comment: "Add wizard"), isOn: Binding(get: { plan.draft.takeWithFood }, set: { plan.setTakeWithFood($0) }))
            }

            VesselPicker(kind: plan.draft.kind, selection: Binding(get: { plan.draft.vessel }, set: { plan.setVessel($0) }),
                         glass: Binding(get: { plan.draft.vesselGlass }, set: { plan.setVesselGlass($0) }), hue: plan.draft.previewHue)
        }
    }

    // MARK: Schedule

    private var oftenStep: some View {
        Column(alignment: .leading, spacing: .m) {
            OptionCardGroup(
                selection: Binding(get: { plan.rhythm }, set: { plan.setRhythm($0) }),
                options: AddMedicationPlan.Rhythm.allCases
            ) { rhythm in
                OptionCard(verbatim: rhythm.title, description: rhythm.detail, systemImage: rhythm.systemImage)
            }
            .componentIdentifier(AccessibilityID.wizardChoices(Step.often.id))

            Text(String(localized: "Changing the dose over weeks, like a taper? Add it here, then set up its phases in Edit.", comment: "Add wizard: phased schedules"))
                .textRole(.helper)
        }
    }

    private var timesADayStep: some View {
        OptionCardGroup(
            selection: Binding(get: { plan.timesADay }, set: { plan.setTimesADay($0) }),
            options: [1, 2, 3, 4]
        ) { count in
            let slots = AddMedicationPlan.suggestedSlots(kind: plan.draft.kind, rhythm: .daily, timesADay: count)
            OptionCard(verbatim: timesADayTitle(count), description: ListFormatter.localizedString(byJoining: slots.map(\.title)))
        }
        .componentIdentifier(AccessibilityID.wizardChoices(Step.timesADay.id))
    }

    private func timesADayTitle(_ count: Int) -> String {
        switch count {
        case 1: String(localized: "Once a day", comment: "Add wizard")
        case 2: String(localized: "Twice a day", comment: "Add wizard")
        case 3: String(localized: "Three times a day", comment: "Add wizard")
        default: String(localized: "Four times a day", comment: "Add wizard")
        }
    }

    private var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    private var weekdaysStep: some View {
        OptionCardGroup(
            selection: Binding(get: { plan.draft.weekdays }, set: { plan.setWeekdays($0) }),
            options: orderedWeekdays,
            spacing: .xs
        ) { weekday in
            RadioRow(verbatim: AppFormatting.weekdayTitle(weekday))
        }
        .componentIdentifier(AccessibilityID.wizardChoices(Step.weekdays.id))
    }

    /// "The first one is Tuesday, Dec 8."
    private var firstDoseText: String? {
        let calendar = Calendar.current
        guard !plan.draft.weekdays.isEmpty else { return nil }
        let start = calendar.startOfDay(for: plan.draft.anchorDate)
        guard let first = (0..<7).lazy
            .compactMap({ calendar.date(byAdding: .day, value: $0, to: start) })
            .first(where: { plan.draft.weekdays.contains(calendar.component(.weekday, from: $0)) })
        else { return nil }
        // "today", "tomorrow" or the weekday: the first matching day is always within the week.
        let day = first.formatted(SmartDateStyle(.day, capitalization: .middleOfSentence).calendar(calendar))
        return String(localized: "Pick more than one for twice-weekly doses. The first one is \(day).", comment: "Add wizard: weekly helper")
    }

    private var startDate: Binding<Date> {
        Binding(get: { plan.draft.anchorDate }, set: { plan.setStartDate($0) })
    }

    private var intervalStep: some View {
        Column(alignment: .leading, spacing: .m) {
            Stepper(
                String(localized: "Every \(plan.draft.intervalDays) days", comment: "Add wizard"),
                value: Binding(get: { plan.draft.intervalDays }, set: { plan.setIntervalDays($0) }),
                in: 2...90
            )
            DatePicker(String(localized: "First dose", comment: "Add wizard"), selection: startDate, displayedComponents: .date)
        }
    }

    private var monthDayStep: some View {
        Stepper(
            String(localized: "Day \(plan.draft.dayOfMonth) of each month", comment: "Add wizard"),
            value: Binding(get: { plan.draft.dayOfMonth }, set: { plan.setDayOfMonth($0) }),
            in: 1...31
        )
    }

    private var cycleStep: some View {
        Column(alignment: .leading, spacing: .m) {
            Stepper(
                String(localized: "\(plan.draft.cycleOnDays) days on", comment: "Add wizard"),
                value: Binding(get: { plan.draft.cycleOnDays }, set: { plan.setCycle(onDays: $0, offDays: plan.draft.cycleOffDays) }),
                in: 1...90
            )
            Stepper(
                String(localized: "\(plan.draft.cycleOffDays) days off", comment: "Add wizard"),
                value: Binding(get: { plan.draft.cycleOffDays }, set: { plan.setCycle(onDays: plan.draft.cycleOnDays, offDays: $0) }),
                in: 1...90
            )
            DatePicker(String(localized: "First day on", comment: "Add wizard"), selection: startDate, displayedComponents: .date)
        }
    }

    @ViewBuilder
    private var whenStep: some View {
        if plan.isSeveralADay {
            OptionCardGroup(
                selection: Binding(get: { Set(plan.draft.timings.map(\.kind)) }, set: { plan.setSlots($0) }),
                options: AddMedicationPlan.dayOrder
            ) { kind in
                OptionCard(verbatim: kind.title, description: slotDetail(kind), systemImage: slotSymbol(kind))
            }
            .componentIdentifier(AccessibilityID.wizardChoices(Step.when.id))
        } else {
            Column(alignment: .leading, spacing: .m) {
                OptionCardGroup(
                    selection: Binding(get: { plan.draft.timings.first?.kind ?? .morning }, set: { plan.setSlot($0) }),
                    options: plan.singleSlotOptions
                ) { kind in
                    OptionCard(verbatim: kind.title, description: slotDetail(kind), systemImage: slotSymbol(kind))
                }
                .componentIdentifier(AccessibilityID.wizardChoices(Step.when.id))

                if plan.draft.timings.first?.kind == .exactTime {
                    DatePicker(
                        String(localized: "Time", comment: "Add wizard: specific time"),
                        selection: Binding(
                            get: { (plan.draft.timings.first?.exactTime ?? MedicationDraft.defaultExactTime).applying(to: .now, calendar: .current) },
                            set: { plan.setExactTime(ClockTime(date: $0)) }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                }
            }
        }
    }

    private func slotDetail(_ kind: TimingAnchorKind) -> String {
        switch kind {
        case .exactTime:
            return String(localized: "At one time, like 8:00 AM. Reminds you right then.", comment: "Add wizard: specific time")
        case .anytime:
            let window = dependencies.preferencesStore.defaultWindow(for: kind)
            return window.isWholeDay
                ? String(localized: "Due all day: on time until the day ends.", comment: "Add wizard: any time")
                : "\(window.start.displayText)–\(window.end.displayText)"
        default:
            let window = dependencies.preferencesStore.defaultWindow(for: kind)
            return "\(window.start.displayText)–\(window.end.displayText)"
        }
    }

    private func slotSymbol(_ kind: TimingAnchorKind) -> String {
        switch kind {
        case .anytime: "sun.horizon"
        case .morning: "sunrise"
        case .noon: "sun.max"
        case .evening: "sunset"
        case .night: "moon.stars"
        case .bedtime: "bed.double"
        case .exactTime: "clock"
        }
    }

    private var lateStep: some View {
        OptionCardGroup(
            selection: Binding(get: { plan.draft.missedDosePolicy }, set: { plan.setMissedDosePolicy($0) }),
            options: plan.lateOptions
        ) { policy in
            OptionCard(verbatim: plan.lateTitle(policy), description: plan.lateDetail(policy), systemImage: policy.symbolName)
        }
        .componentIdentifier(AccessibilityID.wizardChoices(Step.late.id))
    }

    // MARK: Reminders and supply

    private var timeSensitiveByDefault: Bool {
        dependencies.preferencesStore.preferences.timeSensitiveByDefault
    }

    private var remindersStep: some View {
        Column(alignment: .leading, spacing: .l) {
            OptionCardGroup(
                selection: Binding(get: { plan.draft.remindersEnabled }, set: { plan.setRemindersEnabled($0) }),
                options: [true, false]
            ) { isOn in
                if isOn {
                    OptionCard(verbatim: String(localized: "Remind me", comment: "Add wizard"), description: String(localized: "Near the end of its time, and again if you haven't logged it.", comment: "Add wizard"), systemImage: "bell")
                } else {
                    OptionCard(verbatim: String(localized: "No reminders", comment: "Add wizard"), description: String(localized: "It still shows on Today.", comment: "Add wizard"), systemImage: "bell.slash")
                }
            }
            .componentIdentifier(AccessibilityID.wizardChoices(Step.reminders.id))

            if plan.draft.remindersEnabled {
                Toggle(isOn: Binding(
                    get: { plan.draft.timeSensitiveOverride ?? timeSensitiveByDefault },
                    set: { plan.setTimeSensitive($0 == timeSensitiveByDefault ? nil : $0) }
                )) {
                    Column(alignment: .leading, spacing: .xxs) {
                        Text(String(localized: "Break through Focus", comment: "Add wizard"))
                        Text(String(localized: "Reminders arrive even in Do Not Disturb.", comment: "Add wizard"))
                            .textRole(.helper)
                    }
                }
            }
        }
    }

    private var supplyStep: some View {
        OptionCardGroup(
            selection: Binding(get: { plan.draft.tracksSupply }, set: { plan.setTracksSupply($0) }),
            options: [true, false]
        ) { isOn in
            if isOn {
                OptionCard(verbatim: String(localized: "Keep count", comment: "Add wizard"), description: String(localized: "See how many are left and get a reminder before you run out.", comment: "Add wizard"), systemImage: "cross.vial")
            } else {
                OptionCard(verbatim: String(localized: "Don't keep count", comment: "Add wizard"), description: String(localized: "You can turn it on later in Edit.", comment: "Add wizard"), systemImage: "minus.circle")
            }
        }
        .componentIdentifier(AccessibilityID.wizardChoices(Step.supply.id))
    }

    private var supplyAmountStep: some View {
        let unit = plan.supplyUnit
        let container = plan.draft.kind.containerNoun
        return Column(alignment: .leading, spacing: .m) {
            Stepper(
                String(localized: "\(plan.draft.unitsPerContainer) \(unit) in each \(container)", comment: "Add wizard: supply"),
                value: Binding(get: { plan.draft.unitsPerContainer }, set: { plan.setSupply(perContainer: $0, onHand: plan.draft.onHandUnits) }),
                in: 1...500
            )
            Stepper(
                String(localized: "\(plan.draft.onHandUnits) \(unit) on hand now", comment: "Add wizard: supply"),
                value: Binding(get: { plan.draft.onHandUnits }, set: { plan.setSupply(perContainer: plan.draft.unitsPerContainer, onHand: $0) }),
                in: 0...5000
            )
        }
    }

    // MARK: Review

    private var reviewStep: some View {
        Column(alignment: .leading, spacing: .xl) {
            WizardReview(reviewSections, model: wizard)

            Column(alignment: .leading, spacing: .s) {
                SectionHeader(verbatim: String(localized: "How this schedule works", comment: "Add wizard review"))
                ScheduleSummaryView(summary: ScheduleSummary(plan.draft.summaryInputs, preferences: dependencies.preferencesStore.preferences))
            }

            Button(String(localized: "Fine-tune in the full form", comment: "Add wizard: switch to the one-page form")) {
                fullForm = .review
            }
            .linkButtonStyle()
            .frame(minHeight: TouchTarget.minimum)
        }
    }

    private var reviewSections: [WizardReviewSection] {
        let draft = plan.draft
        var medication = [KeyValueItem(String(localized: "Name", comment: "Add wizard review"), value: draft.displayName.trimmingCharacters(in: .whitespaces))]
        if let result = plan.lookupResult, result.canonicalName != draft.displayName {
            medication.append(KeyValueItem(String(localized: "Medication", comment: "Add wizard review"), value: result.canonicalName))
        }
        if let strength = draft.selectedStrengthAndForm {
            medication.append(KeyValueItem(String(localized: "Strength", comment: "Add wizard review"), value: strength))
        }
        var kind = [KeyValueItem(String(localized: "Taken", comment: "Add wizard review"), value: draft.kind == .injection
            ? String(localized: "Injection", comment: "Add wizard review")
            : String(localized: "By mouth", comment: "Add wizard review"))]
        if draft.takeWithFood {
            kind.append(KeyValueItem(String(localized: "With food", comment: "Add wizard review"), value: String(localized: "Yes", comment: "Add wizard review")))
        }
        let reminders = draft.remindersEnabled
            ? ((draft.timeSensitiveOverride ?? timeSensitiveByDefault)
                ? String(localized: "On, breaking through Focus", comment: "Add wizard review")
                : String(localized: "On", comment: "Add wizard review"))
            : String(localized: "Off", comment: "Add wizard review")
        let supply = draft.tracksSupply
            ? String(localized: "\(draft.onHandUnits) \(plan.supplyUnit) on hand, \(draft.unitsPerContainer) per \(draft.kind.containerNoun)", comment: "Add wizard review")
            : String(localized: "Not counted", comment: "Add wizard review")

        return [
            WizardReviewSection(step: Step.name.id, verbatim: Step.name.title, rows: medication),
            WizardReviewSection(step: Step.kind.id, verbatim: Step.kind.title, rows: kind),
            WizardReviewSection(step: Step.often.id, verbatim: String(localized: "Schedule", comment: "Add wizard review"), rows: [
                KeyValueItem(String(localized: "How often", comment: "Add wizard review"), value: rhythmSummary),
                KeyValueItem(String(localized: "When", comment: "Add wizard review"), value: ListFormatter.localizedString(byJoining: draft.timings.map(timingSummary))),
            ]),
            WizardReviewSection(step: Step.late.id, verbatim: Step.late.title, rows: [
                KeyValueItem(String(localized: "Late dose", comment: "Add wizard review"), value: plan.lateTitle(draft.missedDosePolicy)),
            ]),
            WizardReviewSection(step: Step.reminders.id, verbatim: Step.reminders.title, rows: [
                KeyValueItem(String(localized: "Reminders", comment: "Add wizard review"), value: reminders),
            ]),
            WizardReviewSection(step: Step.supply.id, verbatim: Step.supply.title, rows: [
                KeyValueItem(String(localized: "Supply", comment: "Add wizard review"), value: supply),
            ]),
        ]
    }

    private var rhythmSummary: String {
        let draft = plan.draft
        switch plan.rhythm {
        case .daily:
            return timesADayTitle(plan.timesADay)
        case .weekly:
            let days = orderedWeekdays.filter(draft.weekdays.contains).map(AppFormatting.weekdayTitle)
            return String(localized: "Every \(ListFormatter.localizedString(byJoining: days))", comment: "Add wizard review: weekly")
        case .everyFewDays:
            return String(localized: "Every \(draft.intervalDays) days from \(draft.anchorDate.formatted(.smartDate(.dateOnly)))", comment: "Add wizard review")
        case .monthly:
            return String(localized: "Day \(draft.dayOfMonth) of each month", comment: "Add wizard review")
        case .cycle:
            return String(localized: "\(draft.cycleOnDays) days on, \(draft.cycleOffDays) off, from \(draft.anchorDate.formatted(.smartDate(.dateOnly)))", comment: "Add wizard review")
        }
    }

    private func timingSummary(_ timing: DailyTiming) -> String {
        if timing.kind == .exactTime, let time = timing.exactTime {
            return time.displayText
        }
        return timing.kind.title
    }
}

/// One wizard screen: where you are ("Step 3 of 9" and a bar), the question, a line of help, the choices, and
/// Continue at the bottom, under the thumb. Continue says why it's off when the step isn't answered yet.
private struct WizardPage<Content: View>: View {
    let step: AddMedicationPlan.Step
    let number: Int
    let count: Int
    let question: String
    let helper: String?
    let blocker: String?
    let primaryTitle: String
    let onContinue: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            Column(alignment: .leading, spacing: .l) {
                Column(alignment: .leading, spacing: .xs) {
                    Text(String(localized: "Step \(number) of \(count)", comment: "Add wizard: progress"))
                        .textRole(.helper)
                    ProgressView(value: Double(number), total: Double(max(count, 1)))
                        .accessibilityHidden(true)
                }
                Column(alignment: .leading, spacing: .xs) {
                    Text(question)
                        .textRole(.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(AccessibilityID.wizardStep(step.id))
                    if let helper {
                        Text(helper)
                            .textRole(.body)
                            .foregroundStyle(.contentSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                content
            }
            .padding(.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Column(spacing: .xs) {
                if let blocker {
                    Text(blocker)
                        .textRole(.helper)
                        .multilineTextAlignment(.center)
                }
                Button(action: onContinue) {
                    Text(primaryTitle)
                        .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
                }
                .buttonStyle(.borderedProminent)
                .disabled(blocker != nil)
                .accessibilityIdentifier(AccessibilityID.wizardContinueButton)
            }
            .padding(.horizontal, .l)
            .padding(.vertical, .m)
            .background(.surfaceBar)
        }
    }
}
