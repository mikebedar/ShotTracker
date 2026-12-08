import Foundation
import Testing
import UIKit
@testable import ShotTracker

/// The Apothecary artwork a medication picks ("Looks like"): defaults by kind, the choices per kind, the glass colour
/// from the hue, and that every vessel × colour has painted art in the asset catalog.
@MainActor
struct MedicationVesselTests {
    @Test func defaultsFollowTheKind() {
        let pill = Medication(displayName: "Metformin", kind: .oral)
        #expect(pill.vessel == .bottle)
        let shot = Medication(displayName: "Ozempic", kind: .injection)
        #expect(shot.vessel == .syringe)
        #expect(pill.vesselRaw == nil, "nothing stored until the person picks")
    }

    @Test func aPickedVesselIsKept() {
        let pill = Medication(displayName: "Psyllium", kind: .oral)
        pill.vessel = .powder
        #expect(pill.vesselRaw == "powder")
        #expect(pill.vessel == .powder)
    }

    @Test func choicesBelongToTheirKind() {
        #expect(MedicationVessel.choices(for: .oral).first == .bottle)
        #expect(MedicationVessel.choices(for: .injection) == [.syringe, .pen, .vial])
        #expect(Set(MedicationVessel.choices(for: .oral)).isDisjoint(with: MedicationVessel.choices(for: .injection)))
        #expect(Set(MedicationVessel.allCases) == Set(MedicationVessel.choices(for: .oral) + MedicationVessel.choices(for: .injection)))
    }

    @Test func savingDropsAVesselOfAnotherKind() throws {
        let context = try TestSupport.makeContext()
        var draft = MedicationDraft()
        draft.displayName = "Switched"
        draft.kind = .oral
        draft.vessel = .syringe // picked while it was an injection
        let saved = MedicationSaving.save(draft, to: nil, context: context, dependencies: AppDependencies.shared)
        #expect(saved.vesselRaw == nil)
        #expect(saved.vessel == .bottle)
    }

    @Test(arguments: [(0.0, VesselGlass.amber), (89.0, .amber), (90.0, .green), (200.0, .cobalt), (300.0, .plum), (359.0, .plum)])
    func hueGivesTheGlass(hue: Double, glass: VesselGlass) {
        #expect(VesselGlass.automatic(hue: hue) == glass)
    }

    @Test func aPickedColourIsKeptAndWhiteOnlyWhereItIsPainted() {
        let pill = Medication(displayName: "Lisinopril", kind: .oral)
        #expect(pill.vesselGlass == VesselGlass.automatic(hue: pill.avatarHue), "nothing picked: from the hue")
        pill.vesselGlassRaw = VesselGlass.ruby.rawValue
        #expect(pill.vesselGlass == .ruby)
        pill.vesselGlassRaw = VesselGlass.white.rawValue
        #expect(pill.vesselGlass == VesselGlass.automatic(hue: pill.avatarHue), "no white bottle")
        pill.vessel = .tablets
        #expect(pill.vesselGlass == .white)
        #expect(MedicationVessel.tablets.glassChoices.contains(.white))
        #expect(!MedicationVessel.syringe.glassChoices.contains(.white))
        #expect(MedicationVessel.syringe.glassChoices.count == VesselGlass.allCases.count - 1)
    }

    @Test func aNewMedicationKeepsTheColourItWasPreviewedIn() throws {
        let context = try TestSupport.makeContext()
        var draft = MedicationDraft()
        draft.displayName = "Previewed"
        draft.previewHue = 120 // green
        let saved = MedicationSaving.save(draft, to: nil, context: context, dependencies: AppDependencies.shared)
        #expect(saved.vesselGlassRaw == "green")
        #expect(saved.vesselGlass == .green)

        var picked = MedicationDraft()
        picked.displayName = "Picked"
        picked.vesselGlass = .teal
        #expect(MedicationSaving.save(picked, to: nil, context: context, dependencies: AppDependencies.shared).vesselGlass == .teal)

        // An edit that never touched the colour leaves an older medication on its hue.
        let older = try TestSupport.medication("Older", anchor: .now, context: context)
        var edit = MedicationDraft(medication: older)
        edit.notes = "edited"
        #expect(MedicationSaving.save(edit, to: older, context: context, dependencies: AppDependencies.shared).vesselGlassRaw == nil)
    }

    @Test func savingDropsWhiteOnAVesselWithoutIt() throws {
        let context = try TestSupport.makeContext()
        var draft = MedicationDraft()
        draft.displayName = "Switched"
        draft.vessel = .bottle
        draft.vesselGlass = .white // picked while it was tablets
        draft.previewHue = 200
        let saved = MedicationSaving.save(draft, to: nil, context: context, dependencies: AppDependencies.shared)
        #expect(saved.vesselGlass == .cobalt)
    }

    @Test func theWidgetDrawsThePickedColour() {
        var item = WidgetDoseItem(
            occurrenceKey: "k", medicationID: "m", displayName: "Pen", kindSymbol: "syringe.fill",
            avatarHue: 10, takeWithFood: false, timingLabel: "morning",
            scheduledAt: .now, windowEnd: .now, isFlexibleWindow: true,
            snoozedUntil: nil, isTaken: false, isSkipped: false, storedStatus: "upcoming"
        )
        item.vesselRaw = "pen"
        #expect(item.vesselImageName == "pen-amber", "nothing picked: from the hue, as before")
        item.vesselGlassRaw = "rose"
        #expect(item.vesselImageName == "pen-rose")
        item.vesselGlassRaw = "white"
        #expect(item.vesselImageName == "pen-amber", "no white pen")
    }

    /// Every vessel in every colour it is painted in has its day/night image set (a missing one would draw nothing).
    @Test func everyVesselHasArt() {
        for vessel in MedicationVessel.allCases {
            for glass in vessel.glassChoices {
                #expect(UIImage(named: "Apothecary/\(vessel.rawValue)-\(glass.rawValue)") != nil, "\(vessel)-\(glass)")
            }
        }
        for frame in ["label-holder", "section-tab", "page-ground", "top-moulding", "title-sprig"] {
            #expect(UIImage(named: "Apothecary/\(frame)") != nil, "\(frame)")
        }
    }

    /// The widget carries its own copy of every vessel set (it can't read the app's catalog).
    @Test func theWidgetHasEveryVesselToo() throws {
        let widgetArt = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("ShotTrackerWidget/WidgetArt.xcassets/Apothecary")
        let sets = Set(try FileManager.default.contentsOfDirectory(atPath: widgetArt.path))
        for vessel in MedicationVessel.allCases {
            for glass in vessel.glassChoices {
                #expect(sets.contains("\(vessel.rawValue)-\(glass.rawValue).imageset"), "widget lacks \(vessel)-\(glass)")
            }
        }
    }
}
