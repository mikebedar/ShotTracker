import Atelier
import SwiftUI

/// Medication artwork: the medication's photo if set; under the Apothecary theme its glass vessel
/// (`MedicationVessel`, painted art in `Assets.xcassets/Apothecary`, coloured by `avatarHue`); otherwise a
/// coloured-letter avatar (hue from `Medication.avatarHue`, initial from `displayName`).
struct MedicationArtworkView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.atelierTheme) private var theme
    @ScaledMetric private var sideLength: CGFloat

    let medication: Medication
    private let baseSize: CGFloat

    init(medication: Medication, size: CGFloat = 44) {
        self.medication = medication
        self.baseSize = size
        self._sideLength = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    private var side: CGFloat { min(sideLength, baseSize * 1.5) }

    private var tint: AvatarTint {
        Theme.Color.avatarTint(hueDegrees: medication.avatarHue, dark: colorScheme == .dark)
    }

    private var initial: String {
        medication.displayName.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? "?"
    }

    var body: some View {
        if medication.imageData == nil, ApothecaryArt.isActive(theme) {
            VesselImage(vessel: medication.vessel, glass: medication.vesselGlass)
                .frame(width: side, height: side)
                .dynamicTypeSize(...DynamicTypeSize.artworkScaleCap)
                .accessibilityHidden(true)
        } else {
            framedArtwork
        }
    }

    private var framedArtwork: some View {
        Group {
            if let imageData = medication.imageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    tint.background
                    Text(initial)
                        .font(Theme.Font.display(.headline))
                        .foregroundStyle(tint.foreground)
                }
            }
        }
        // Grow with text, but not without bound: at AX5 a 44 pt avatar became ~140 pt and
        // squeezed the name beside it to a few letters per line.
        .frame(width: side, height: side)
        .dynamicTypeSize(...DynamicTypeSize.artworkScaleCap)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.avatar, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.avatar, style: .continuous)
                .strokeBorder(medication.imageData == nil ? AnyShapeStyle(tint.border) : AnyShapeStyle(Theme.Color.border), lineWidth: Theme.BorderWidth.regular)
        )
        .accessibilityHidden(true)
    }
}
