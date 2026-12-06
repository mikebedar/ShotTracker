import Atelier
import SwiftUI

/// "Looks like": which painted vessel stands for the medication under the Apothecary theme (tablets on wax paper, a
/// powder jar, a syringe…), offered for its kind with the kind's default first. Shown only under the Apothecary, where
/// the vessel is drawn; the choice is kept either way. Used by the Add flow's kind step and the form.
struct VesselPicker: View {
    let kind: MedicationKind
    /// nil = the kind's default (it follows the kind).
    @Binding var selection: MedicationVessel?
    /// The glass colour to preview in: the medication's hue, or the Apothecary's plum for a new one.
    var hue: Double = 300

    @Environment(\.atelierTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var tileSide: CGFloat = 52

    private var current: MedicationVessel {
        selection.flatMap { MedicationVessel.choices(for: kind).contains($0) ? $0 : nil } ?? .defaultFor(kind: kind)
    }

    var body: some View {
        if ApothecaryArt.isActive(theme) {
            Column(alignment: .leading, spacing: .s) {
                Text(String(localized: "Looks like", comment: "Medication artwork picker title"))
                    .textRole(.sectionLabel)
                ScrollView(.horizontal, showsIndicators: false) {
                    Row(spacing: .s) {
                        ForEach(MedicationVessel.choices(for: kind)) { vessel in
                            tile(vessel)
                        }
                    }
                    .padding(.vertical, .xxs)
                }
            }
        }
    }

    private func tile(_ vessel: MedicationVessel) -> some View {
        let isSelected = vessel == current
        return Button {
            selection = vessel
        } label: {
            Column(spacing: .xxs) {
                VesselImage(vessel: vessel, hue: hue)
                    .frame(width: min(tileSide, 78), height: min(tileSide, 78))
                Text(vessel.title)
                    .textRole(.caption)
                    .lineLimit(1)
            }
            .padding(.s)
            .surface(isSelected ? .tinted(.accent) : .raised, radius: .control)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(vessel.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier(AccessibilityID.vesselOption(vessel.rawValue))
    }
}
