import Atelier
import SwiftData
import SwiftUI

/// Settings → Medications on the widget: which medications the home-screen widget features
/// (decided 2026-11-02; every medication starts on). Off only hides it from the widget:
/// Today, reminders and history are unchanged.
struct WidgetMedicationsView: View {
    @Environment(\.appDependencies) private var dependencies
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Medication> { $0.isActive }, sort: \Medication.displayName)
    private var medications: [Medication]

    var body: some View {
        Form {
            Section {
                ForEach(medications) { medication in
                    Toggle(isOn: binding(for: medication)) {
                        Row(spacing: .m) {
                            MedicationArtworkView(medication: medication, size: 32)
                            Text(medication.displayName)
                        }
                    }
                    .accessibilityIdentifier(AccessibilityID.widgetMedicationToggle(medication.id))
                }
            } footer: {
                Text("The widget shows today's, tomorrow's, and upcoming doses of the medications switched on here. The rest keep their reminders and stay on Today.")
            }
        }
        .formStyle(.atelier)
        .navigationTitle("Medications on the Widget")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if medications.isEmpty {
                ContentUnavailableView(
                    "No Medications",
                    systemImage: "pills",
                    description: Text("Medications you add appear here, on the widget to start with.")
                )
            }
        }
    }

    private func binding(for medication: Medication) -> Binding<Bool> {
        Binding(
            get: { medication.isShownOnWidget },
            set: { isShown in
                medication.isShownOnWidget = isShown
                try? modelContext.save()
                dependencies.refreshWidgetSnapshot(context: modelContext)
            }
        )
    }
}
