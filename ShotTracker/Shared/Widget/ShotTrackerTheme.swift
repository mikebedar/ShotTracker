import SwiftUI
import AtelierTheme

/// ShotTracker's Atelier theme, compiled into the app and the widget (an explicit build-file reference, like
/// `TodayWidgetSnapshot`), so both rebuild the same theme from the person's `ThemePreferences`.
///
/// It is `Theme.generated(from:)` over ShotTracker's purple (accent and the status tones are solved for contrast), with
/// ShotTracker's warm neutrals in place of the generator's brand-tinted greys, SF Rounded titles, the app's card and
/// button radii, and two app tones for the statuses Atelier has no tone for (`.late`, `.snoozed`). The accent is solved
/// again on those neutrals (`with(brand:)`). `ShotTrackerThemeTests` holds it to `ContrastRequirements.strict`.
///
/// Atelier's `Theme` is spelt `AtelierTheme.Theme` here: in the app, ShotTracker's own `Theme` token namespace shadows it.
nonisolated enum ShotTrackerTheme {
    static let id = "shottracker"

    /// ShotTracker's purple (`ColorAccent` light, before the asset catalog went).
    static let brand = ColorValue(hex: "#6D5398")

    static let theme: AtelierTheme.Theme = {
        let generated = AtelierTheme.Theme.generated(from: brand, name: "Classic", id: id)
        let warm = generated.with {
            $0.summary = "The original purple on warm neutrals, rounded titles."
            $0.typography.displayDesign = .rounded
            $0.radii.card = 20
            $0.radii.control = 13
            // The warm neutrals ShotTracker shipped with (its former colorsets), light and dark.
            $0.colors.surface.base = .hex(light: "#F9F6F1", dark: "#16130E")
            $0.colors.surface.raised = .hex(light: "#FFFDFA", dark: "#23201A")
            $0.colors.surface.subtle = .hex(light: "#F5F1E9", dark: "#2C2922")
            $0.colors.surface.sunken = .hex(light: "#EFEAE0", dark: "#110F0B")
            $0.colors.surface.overlay = .hex(light: "#FFFDFA", dark: "#2C2922")
            $0.colors.content.primary = .hex(light: "#2B261B", dark: "#F4F1EC")
            // Light was #686358: Atelier 0.7.0's `.strict` also reads it on the selected and tinted grounds (4.07–4.47:1).
            $0.colors.content.secondary = .hex(light: "#5B564C", dark: "#BBB7AF")
            // Light was #908C82 (3.1:1): Atelier 0.5.2's `.strict` asks 4.5:1 of metadata text.
            // Dark was #838078: 4.1:1 on the raised card, which 0.7.0's `.strict` now checks.
            $0.colors.content.tertiary = .hex(light: "#726F67", dark: "#8F8B83")
            $0.colors.border.subtle = .hex(light: "#DDD9D0", dark: "#403D35")
            // Darker than the old #BBB7AE / #5C584E (1.9:1 and 2.6:1 on the ground): a strong border is a UI colour, 3:1.
            $0.colors.border.strong = .hex(light: "#8F8A80", dark: "#6E6A60")
            // Skipped's text in light is a step darker than its fill (#6F6B63 read 4.1:1 on its tint, 3.6:1 under
            // Increase Contrast; 0.5.2's `.strict` asks 4.5:1 of tone text on a tint).
            $0.colors.tones[.neutral] = ToneColors(base: .hex(light: "#6F6B63", dark: "#A9A49A"),
                                                   content: .hex(light: "#5E5B54", dark: "#A9A49A"))
            $0.colors.tones[.late] = ToneColors(base: .hex(light: "#00717C", dark: "#57B5BF"))
            $0.colors.tones[.snoozed] = ToneColors(base: .hex(light: "#755D9D", dark: "#B49CE1"))
        }
        // Solve the accent (and its subtle and selected fills) again on the warm grounds.
        return warm.with(brand: brand)
    }()

    static let apothecaryID = "apothecary"

    /// The apothecary's tincture: the purple liquid in the app icon's syringe, a shade redder and deeper than `brand`.
    static let apothecaryBrand = ColorValue(hex: "#6A3F7E")

    /// The Victorian apothecary (decided 2026-12-06, `Documentation/Apothecary-Revamp-Plan.md`): ivory label paper on
    /// linen by day, aubergine card on plum felt by night (`Documentation/Apothecary-Art-Direction.md`, palette sampled
    /// from the concept art), titles in Iowan Old Style (built into iOS; body text stays SF Pro), label-like radii,
    /// brass strong borders, paper grain on cards. Status tones are the apothecary's inks: oxblood, lamp amber,
    /// apothecary green, cobalt. The artwork (brass label holders, drawers, vessels) is drawn by the app's views
    /// under this theme; the theme itself is colours, type and surfaces, so the widget gets it too.
    static let apothecary: AtelierTheme.Theme = {
        let generated = AtelierTheme.Theme.generated(from: apothecaryBrand, name: "Apothecary", id: apothecaryID)
        let paper = generated.with {
            $0.summary = "Ivory label paper and brass by day, plum felt by lamplight; Iowan Old Style titles."
            $0.typography.family = FontFamily(display: "Iowan Old Style")
            $0.typography.displayDesign = .serif
            $0.radii.card = 12
            $0.radii.control = 9
            $0.surfaces.texture = .paper
            $0.colors.surface.base = .hex(light: "#F2E3CF", dark: "#1E0E16")
            $0.colors.surface.raised = .hex(light: "#FBF2E4", dark: "#2E1722")
            $0.colors.surface.subtle = .hex(light: "#EFDFC8", dark: "#3A2130")
            $0.colors.surface.sunken = .hex(light: "#E7D4BB", dark: "#14080E")
            $0.colors.surface.overlay = .hex(light: "#FBF2E4", dark: "#34202B")
            $0.colors.content.primary = .hex(light: "#2E1A22", dark: "#F4E4CD")
            $0.colors.content.secondary = .hex(light: "#5C4448", dark: "#D2BBA2")
            $0.colors.content.tertiary = .hex(light: "#665049", dark: "#B09A88")
            $0.colors.content.placeholder = .hex(light: "#665049", dark: "#B09A88")
            $0.colors.border.subtle = .hex(light: "#D8C3A8", dark: "#4A3040")
            $0.colors.border.strong = .hex(light: "#8A6A45", dark: "#A8834F")
            // Tone text a step darker than its fill in light: it sits on the tone's tint over the paper (`.strict`, 4.5:1).
            $0.colors.tones[.danger] = ToneColors(base: .hex(light: "#9B2C24", dark: "#E8857A"),
                                                  content: .hex(light: "#80221B", dark: "#E8857A"))
            $0.colors.tones[.warning] = ToneColors(base: .hex(light: "#8A5A00", dark: "#E6AE55"),
                                                   content: .hex(light: "#674300", dark: "#E6AE55"))
            $0.colors.tones[.success] = ToneColors(base: .hex(light: "#3E6A36", dark: "#93C285"),
                                                   content: .hex(light: "#2D5226", dark: "#93C285"))
            $0.colors.tones[.info] = ToneColors(base: .hex(light: "#2D4A94", dark: "#9DB3EE"))
            $0.colors.tones[.neutral] = ToneColors(base: .hex(light: "#6B625C", dark: "#B3A99E"),
                                                   content: .hex(light: "#4E4742", dark: "#B3A99E"))
            $0.colors.tones[.late] = ToneColors(base: .hex(light: "#00697A", dark: "#5DBAC4"))
            $0.colors.tones[.snoozed] = ToneColors(base: .hex(light: "#72559A", dark: "#BBA2E3"))
            // Chart inks (adherence): the tones' pigments, dark enough on the paper, lamplit on the felt.
            $0.colors.chart = [
                .hex(light: "#6A3F7E", dark: "#C4A6E0"), .hex(light: "#2D4A94", dark: "#9DB3EE"),
                .hex(light: "#3E6A36", dark: "#93C285"), .hex(light: "#8A5A00", dark: "#E6AE55"),
                .hex(light: "#9B2C24", dark: "#E8857A"), .hex(light: "#00697A", dark: "#5DBAC4"),
                .hex(light: "#7A5C38", dark: "#C9A673"), .hex(light: "#72559A", dark: "#BBA2E3"),
            ]
        }
        // Solve the accent (and its subtle and selected fills) on the paper and the felt.
        return paper.with(brand: apothecaryBrand)
    }()

    /// What the theme picker offers: the Apothecary first, ShotTracker's original theme, then Atelier's.
    static let themes: [AtelierTheme.Theme] = [apothecary, theme] + AtelierTheme.Theme.builtIn

    /// A fresh install (and anyone who never picked a theme): the Apothecary, everything else following the system.
    static let defaults = ThemePreferences(themeID: apothecaryID)

    /// The key under which the app hands the person's `ThemePreferences` (JSON) to the widget, in the App Group's defaults.
    static let widgetPreferencesKey = "atelier.themePreferences"

    /// The widget's theme: the app's last-written preferences, else ShotTracker's default.
    static func resolved(from data: Data?) -> AtelierTheme.Theme {
        let preferences = data.flatMap { try? JSONDecoder().decode(ThemePreferences.self, from: $0) } ?? defaults
        return preferences.resolvedTheme(in: themes)
    }
}

extension Tone {
    /// Taken after its window closed (`DoseStatus.takenLate`): ShotTracker's teal.
    nonisolated static let late = Tone("late")
    /// Snoozed (`DoseStatus.snoozed`): ShotTracker's lavender.
    nonisolated static let snoozed = Tone("snoozed")
}

extension WidgetDoseStatus {
    /// The status's tone: the same mapping as the app's `DoseStatus.tone` (`WidgetToneParityTests` holds them equal).
    nonisolated var tone: Tone {
        switch self {
        case .upcoming: .info
        case .due: .warning
        case .overdue: .danger
        case .takenOnTime: .success
        case .takenLate: .late
        case .skipped: .neutral
        case .snoozed: .snoozed
        }
    }
}

/// The colour a medication's painted vessel is drawn in under the Apothecary (decided 2026-12-08, "can we add color
/// variations?"). Amber, green, cobalt and plum were painted; ruby, teal, rose and smoke are the cobalt paintings
/// recoloured in its blues only (`Art/Apothecary/v1/glass/recolour.swift`); white is painted for tablets and capsules
/// only. Images are "<vessel>-<glass>" in the app's and the widget's catalogs: change both together.
enum VesselGlass: String, Codable, CaseIterable, Identifiable {
    case amber, green, cobalt, plum, ruby, teal, rose, smoke, white

    var id: String { rawValue }

    var title: String {
        switch self {
        case .amber: String(localized: "Amber", comment: "Medication artwork colour")
        case .green: String(localized: "Green", comment: "Medication artwork colour")
        case .cobalt: String(localized: "Cobalt", comment: "Medication artwork colour")
        case .plum: String(localized: "Plum", comment: "Medication artwork colour")
        case .ruby: String(localized: "Ruby", comment: "Medication artwork colour")
        case .teal: String(localized: "Teal", comment: "Medication artwork colour")
        case .rose: String(localized: "Rose", comment: "Medication artwork colour")
        case .smoke: String(localized: "Clear", comment: "Medication artwork colour: clear grey glass")
        case .white: String(localized: "White", comment: "Medication artwork colour: white tablets or capsules")
        }
    }

    /// The colour a medication has until someone picks one: `Medication.avatarHue` in four quarters of the wheel, so
    /// it keeps its colour in the app and on the widget (and every medication from before the choice keeps its own).
    static func automatic(hue: Double) -> VesselGlass {
        switch hue.truncatingRemainder(dividingBy: 360) {
        case ..<90: .amber
        case ..<180: .green
        case ..<270: .cobalt
        default: .plum
        }
    }

    /// Whether this colour is painted for a vessel (`MedicationVessel.rawValue`): white only for tablets and capsules.
    func isPainted(forVessel vessel: String) -> Bool {
        self != .white || vessel == "tablets" || vessel == "capsules"
    }

    /// The colour to draw: the one picked when it is painted for the vessel, else the automatic one.
    static func resolved(_ raw: String?, vessel: String, hue: Double) -> VesselGlass {
        raw.flatMap(VesselGlass.init(rawValue:)).flatMap { $0.isPainted(forVessel: vessel) ? $0 : nil } ?? automatic(hue: hue)
    }
}
