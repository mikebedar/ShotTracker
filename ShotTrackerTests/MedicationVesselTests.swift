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

    @Test(arguments: [(0.0, "amber"), (89.0, "amber"), (90.0, "green"), (200.0, "cobalt"), (300.0, "plum"), (359.0, "plum")])
    func hueGivesTheGlass(hue: Double, colour: String) {
        #expect(VesselImage.colour(hue: hue) == colour)
    }

    /// Every vessel in every glass colour has its day/night image set (a missing one would draw nothing).
    @Test func everyVesselHasArt() {
        for vessel in MedicationVessel.allCases {
            for colour in ["amber", "green", "cobalt", "plum"] {
                #expect(UIImage(named: "Apothecary/\(vessel.rawValue)-\(colour)") != nil, "\(vessel)-\(colour)")
            }
        }
        for frame in ["label-holder", "section-tab", "page-ground", "top-moulding", "title-sprig"] {
            #expect(UIImage(named: "Apothecary/\(frame)") != nil, "\(frame)")
        }
    }
}
