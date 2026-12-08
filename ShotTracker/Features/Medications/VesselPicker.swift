import Atelier
import SwiftUI

/// "Looks like": which painted vessel stands for the medication under the Apothecary theme (tablets on wax paper, a
/// powder jar, a syringe…), offered for its kind with the kind's default first, then the colour it is drawn in
/// (`VesselGlass`, white only for tablets and capsules). Shown only under the Apothecary, where the vessel is drawn;
/// the choices are kept either way. Used by the Add flow's kind step and the form.
struct VesselPicker: View {
    let kind: MedicationKind
    /// nil = the kind's default (it follows the kind).
    @Binding var selection: MedicationVessel?
    /// nil = from `hue` (`VesselGlass.automatic`).
    @Binding var glass: VesselGlass?
    /// The hue the colour follows until one is picked (`MedicationDraft.previewHue`).
    var hue: Double

    @Environment(\.atelierTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var tileSide: CGFloat = 52
    @ScaledMetric(relativeTo: .body) private var swatchSide: CGFloat = 40

    private var current: MedicationVessel {
        selection.flatMap { MedicationVessel.choices(for: kind).contains($0) ? $0 : nil } ?? .defaultFor(kind: kind)
    }

    private func drawn(_ vessel: MedicationVessel) -> VesselGlass {
        VesselGlass.resolved(glass?.rawValue, vessel: vessel.rawValue, hue: hue)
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

                Text(String(localized: "Colour", comment: "Medication artwork colour picker title"))
                    .textRole(.sectionLabel)
                ScrollView(.horizontal, showsIndicators: false) {
                    Row(spacing: .s) {
                        ForEach(current.glassChoices) { choice in
                            swatch(choice)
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
                VesselImage(vessel: vessel, glass: drawn(vessel))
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

    /// The chosen vessel in one colour.
    private func swatch(_ choice: VesselGlass) -> some View {
        let isSelected = choice == drawn(current)
        return Button {
            glass = choice
        } label: {
            Column(spacing: .xxs) {
                VesselImage(vessel: current, glass: choice)
                    .frame(width: min(swatchSide, 60), height: min(swatchSide, 60))
                Text(choice.title)
                    .textRole(.caption)
                    .lineLimit(1)
            }
            .padding(.xs)
            .surface(isSelected ? .tinted(.accent) : .raised, radius: .control)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "\(choice.title) \(current.title.lowercased())", comment: "Medication artwork colour choice, e.g. Ruby bottle"))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier(AccessibilityID.vesselGlassOption(choice.rawValue))
    }
}
