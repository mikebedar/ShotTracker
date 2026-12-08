import SwiftData
import SwiftUI

/// Writes a `MedicationDraft` to the store: the medication, a new regimen version when the schedule is new or changed
/// (or a newer reminder policy when only reminders changed), then the refresh (doses, reminders, widget) and, the first
/// time, the notification permission prompt. Shared by the full form (`EditMedicationView`) and the guided Add flow
/// (`AddMedicationWizard`), so both save the same way.
@MainActor
enum MedicationSaving {
    /// - Parameter medication: The medication being edited; nil adds a new one.
    @discardableResult
    static func save(
        _ draft: MedicationDraft,
        to medication: Medication?,
        context modelContext: ModelContext,
        dependencies: AppDependencies
    ) -> Medication {
        let trimmedName = draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let isNew = medication == nil
        let medication = medication ?? Medication(displayName: trimmedName)
        medication.displayName = trimmedName
        medication.canonicalName = draft.canonicalName.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
        medication.normalizedMedicationCode = draft.normalizedMedicationCode.nilIfBlank
        medication.notes = draft.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        medication.imageData = draft.imageData
        medication.isActive = true
        medication.kind = draft.kind
        medication.takeWithFood = draft.takeWithFood
        // A vessel that belongs to another kind (a syringe on a pill switched to oral) falls back to the kind's default.
        medication.vesselRaw = draft.vessel.flatMap { MedicationVessel.choices(for: draft.kind).contains($0) ? $0.rawValue : nil }
        // White is painted only for tablets and capsules: on another vessel it falls back to the automatic colour,
        // which a new medication stores as previewed (its own hue isn't known until now).
        let picked = draft.vesselGlass.flatMap { $0.isPainted(forVessel: medication.vessel.rawValue) ? $0 : nil }
        medication.vesselGlassRaw = (picked ?? (isNew ? VesselGlass.automatic(hue: draft.previewHue) : nil))?.rawValue
        medication.timeSensitiveNotifications = draft.timeSensitiveOverride
        medication.selectedStrengthAndForm = draft.selectedStrengthAndForm
        medication.drugLabelInfo = draft.drugLabelInfo

        if draft.tracksSupply {
            let perContainer = max(1, draft.unitsPerContainer)
            // An empty unit used to switch tracking off silently (tracking means a
            // non-empty unit); fall back to the placeholder the field showed.
            medication.supplyUnitLabel = draft.supplyUnitLabel.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
                ?? draft.defaultSupplyUnit
            medication.unitsPerContainer = perContainer
            medication.supplyLowThreshold = draft.supplyLowThreshold
            // Preserve the existing container breakdown when the on-hand total is unchanged
            // (so taking doses hasn't been silently re-bucketed); otherwise rebuild it as a
            // partial "open" container followed by full ones.
            if !(medication.isTrackingSupply && draft.onHandUnits == medication.totalRemaining) {
                medication.supplyContainers = containers(forOnHand: draft.onHandUnits, perContainer: perContainer)
            }
        } else {
            medication.supplyUnitLabel = nil
        }

        if isNew {
            modelContext.insert(medication)
        }

        let currentRegimen = medication.regimens.active
        if draft.scheduleDiffers(from: currentRegimen) {
            for existingRegimen in medication.regimens where existingRegimen.isActive {
                existingRegimen.isActive = false
            }

            let newVersion = (medication.regimens.map(\.version).max() ?? 0) + 1
            let regimen = MedicationRegimen(
                version: newVersion,
                anchorDate: draft.anchorDate,
                timeZoneIdentifier: draft.homeTimeZoneIdentifier,
                recurrenceRule: draft.recurrenceRule,
                timings: draft.timings,
                graceWindowMinutes: draft.graceWindowMinutes,
                missedDosePolicy: draft.missedDosePolicy,
                minimumIntervalHours: draft.minimumIntervalHours,
                travelPolicy: draft.travelPolicy,
                travelSpacing: draft.travelSpacing,
                travelMinimumHours: draft.travelMinimumHoursSet ? draft.travelMinimumHours : nil,
                travelLanding: draft.travelLanding,
                medication: medication
            )
            for phase in draft.makePhases() {
                phase.regimen = regimen
                regimen.phases.append(phase)
                modelContext.insert(phase)
            }
            let reminderPolicy = draft.reminderPolicy
            reminderPolicy.regimen = regimen
            regimen.reminderPolicies.append(reminderPolicy)
            medication.regimens.append(regimen)

            modelContext.insert(regimen)
            modelContext.insert(reminderPolicy)
        } else if let currentRegimen, draft.reminderPolicyDiffers(from: currentRegimen.activeReminderPolicy) {
            // Reminder settings don't change which doses exist — no new version, just a
            // newer policy (`activeReminderPolicy` is the most recent one).
            let reminderPolicy = draft.reminderPolicy
            reminderPolicy.regimen = currentRegimen
            currentRegimen.reminderPolicies.append(reminderPolicy)
            modelContext.insert(reminderPolicy)
        }

        try? modelContext.save()
        dependencies.refreshSchedules(context: modelContext)

        // Prime the notification permission at the moment it makes obvious sense — the
        // user just created a schedule that needs reminders. iOS shows the system prompt
        // only once; later calls are no-ops. (Not under UI tests: the system alert
        // would sit on top of the next screen.)
        if dependencies.notificationScheduler.authorizationStatus == .notDetermined, !LaunchOptions.isUITesting {
            Task { await dependencies.notificationScheduler.requestAuthorization() }
        }
        return medication
    }

    /// Split a total on-hand count into containers: a partial open container first
    /// (the remainder currently in use), then full containers.
    static func containers(forOnHand onHand: Int, perContainer: Int) -> [Int] {
        guard onHand > 0 else { return [] }
        let per = max(1, perContainer)
        var result: [Int] = []
        let remainder = onHand % per
        if remainder > 0 { result.append(remainder) }
        result.append(contentsOf: Array(repeating: per, count: onHand / per))
        return result
    }
}

private extension String {
    var nilIfBlank: String? {
        isEmpty ? nil : self
    }
}
