import Atelier
import SwiftUI

/// The Apothecary theme's painted art (`Assets.xcassets/Apothecary`, day and night in each image set; sources, prompts
/// and slicing in `Art/Apothecary/v1/elements`). Decided 2026-12-06: rich everywhere with night mode, Iowan titles.
///
/// The art is drawn only under the Apothecary theme. Frames and tabs give way to plain themed surfaces where Atelier's
/// `ThemeContext.prefersPlainSurfaces` holds (accessibility text sizes, Increase Contrast), as the art direction asks;
/// they are marked `.auditsDecoration` so the AX5 fit probe fails if one is still drawn. Vessels and the page ground
/// stay. Nothing here carries text: names, times and statuses are always live.
enum ApothecaryArt {
    static func isActive(_ theme: AtelierTheme.Theme) -> Bool {
        theme.id == ShotTrackerTheme.apothecaryID
    }

    fileprivate static func image(_ name: String) -> Image {
        Image("Apothecary/\(name)")
    }
}

// MARK: - Vessels

/// One of the painted vessels in the medication's glass colour. The colour comes from `Medication.avatarHue`, in four
/// quarters of the wheel (amber, green, cobalt, plum), so a medication keeps its colour across launches and themes.
struct VesselImage: View {
    let vessel: MedicationVessel
    let hue: Double

    var body: some View {
        ApothecaryArt.image("\(vessel.rawValue)-\(Self.colour(hue: hue))")
            .resizable()
            .scaledToFit()
    }

    static func colour(hue: Double) -> String {
        switch hue.truncatingRemainder(dividingBy: 360) {
        case ..<90: "amber"
        case ..<180: "green"
        case ..<270: "cobalt"
        default: "plum"
        }
    }
}

// MARK: - Label holder and section tab

extension View {
    /// The brass label holder behind a card (call only under the Apothecary where `ctx.prefersPlainSurfaces` is
    /// false), with the section's tab straddling its top edge on the first card of a section.
    func apothecaryLabelHolder(sectionTab: String?) -> some View {
        background {
            // 12 pt caps keep the clipped corners and their highlights; the paper centre stretches.
            ApothecaryArt.image("label-holder")
                .resizable(capInsets: EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12), resizingMode: .stretch) // ds-allow: the art's slice, not spacing
                .auditsDecoration("apothecary.labelHolder")
        }
        .overlay(alignment: .top) {
            if let sectionTab {
                // The tab straddles the holder's top edge, 7 pt above it (the storyboard).
                SectionTab(title: sectionTab).offset(y: -7)
            }
        }
    }
}

/// The small brass-edged slip naming the section on the first card of a section. Decorative: the section header above
/// says it too, so VoiceOver skips it and it doesn't grow past Large text.
private struct SectionTab: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .textRole(.sectionTab)
            .tracking(1.2)
            .lineLimit(1)
            .padding(.horizontal, .m)
            .frame(height: 16) // ds-allow: the painted tab is 16 pt tall (Art/Apothecary/v1/elements/manifest.json)
            .background {
                ApothecaryArt.image("section-tab")
                    .resizable(capInsets: EdgeInsets(top: 0, leading: 11, bottom: 0, trailing: 11), resizingMode: .stretch) // ds-allow: the art's slice
                    .auditsDecoration("apothecary.sectionTab")
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityHidden(true)
    }
}

extension TextRole {
    /// The engraved capitals on a section tab (Iowan, the theme's display family).
    static let sectionTab = TextRole("sectionTab", style: .caption2, weight: .semibold, usesDisplayDesign: true, color: .secondary)
}

// MARK: - Page

extension View {
    /// A screen's ground: under the Apothecary the painted linen (day) or felt (night), tiled at 100 pt, with the
    /// mahogany moulding along the top edge; otherwise the theme's base surface.
    func apothecaryPage() -> some View {
        modifier(ApothecaryPage())
    }
}

private struct ApothecaryPage: ViewModifier {
    @Environment(\.atelierTheme) private var theme

    func body(content: Content) -> some View {
        content.background {
            if ApothecaryArt.isActive(theme) {
                ApothecaryArt.image("page-ground")
                    .resizable(resizingMode: .tile)
                    .overlay(alignment: .top) {
                        ApothecaryArt.image("top-moulding")
                            .resizable(capInsets: EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6), resizingMode: .tile) // ds-allow: the art's slice
                            .frame(height: 6) // ds-allow: the painted moulding is 6 pt tall
                    }
                    .ignoresSafeArea()
            } else {
                Rectangle().fill(.surfaceBase).ignoresSafeArea()
            }
        }
    }
}

/// The botanical engraving beside a screen's title, under the Apothecary; nothing otherwise.
struct TitleSprig: View {
    @Environment(\.atelierTheme) private var theme

    var body: some View {
        if ApothecaryArt.isActive(theme) {
            ApothecaryArt.image("title-sprig")
                .resizable()
                .scaledToFit()
                .frame(width: 47, height: 37) // ds-allow: the engraving's painted size
                .accessibilityHidden(true)
        }
    }
}
