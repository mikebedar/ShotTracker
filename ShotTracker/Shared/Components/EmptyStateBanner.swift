import Atelier
import SwiftUI

/// Friendly banner for "nothing to do" states — e.g. the Today screen when every scheduled
/// dose is handled but there's still a look-ahead list below. A tinted Atelier surface in its
/// tone, or the brass label holder under the Apothecary (Atelier's `EmptyState` is for a whole
/// empty screen; this sits above a list).
struct EmptyStateBanner: View {
    let title: String
    let systemImage: String
    var subtitle: String?
    var tone: Tone = .success

    var body: some View {
        Column(alignment: .center, spacing: .s) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.tone(tone))

            Text(title)
                .textRole(.heading)
                .auditsFit("emptyBanner.title")

            if let subtitle {
                Text(subtitle)
                    .textRole(.explain)
                    .multilineTextAlignment(.center)
                    .auditsFit("emptyBanner.subtitle")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.xl)
        .modifier(BannerGround(tone: tone))
        .accessibilityElement(children: .combine)
    }
}

/// Under the Apothecary the brass label holder the dose cards sit in (a tinted surface read as a grey slab on the
/// felt); otherwise, and where plain surfaces are preferred, the tone's tinted surface.
private struct BannerGround: ViewModifier {
    let tone: Tone
    @Environment(\.atelierTheme) private var theme
    @Environment(\.themeContext) private var ctx

    func body(content: Content) -> some View {
        if ApothecaryArt.isActive(theme), !ctx.prefersPlainSurfaces {
            content.apothecaryLabelHolder(sectionTab: nil)
        } else {
            content.surface(.tinted(tone), radius: .card)
        }
    }
}
