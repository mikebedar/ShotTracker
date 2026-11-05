import Foundation
import Testing
@testable import ShotTracker

/// What the box says beside each strength (RxTerms' "150 mg/ml Auto-Injector 0.5 ml" is
/// a 75 mg Xyosted pen), over the app's `-uiTestStubNetwork` stub.
@MainActor
struct PackageStrengthServiceTests {
    private func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    @Test(arguments: [
        (["75 mg/.5mL"], "75 mg/0.5 mL"),
        (["500 mg/1"], "500 mg"),
        (["5 mg/1", "300 mg/1"], "5 mg / 300 mg"),
        (["10 mg/mL"], "10 mg/mL"),
        (["2.5 mg/0.5 mL"], "2.5 mg/0.5 mL"),
        (["100 [USP'U]/mL"], "100 [USP'U]/mL"),
        (["", " "], nil),
    ] as [([String], String?)])
    func boxTextKeepsTheLabelledStrength(strengths: [String], expected: String?) {
        #expect(PackageStrengthService.boxText(ingredientStrengths: strengths) == expected)
    }

    @Test func boxTextShowsOnlyWhatRxTermsDoesntSay() {
        #expect(PackageStrengthService.boxText("75 mg/0.5 mL", beside: "150 mg/ml Auto-Injector 0.5 ml") == "75 mg/0.5 mL")
        #expect(PackageStrengthService.boxText("500 mg", beside: "500 mg Tab") == nil)
        #expect(PackageStrengthService.boxText("10 mg/mL", beside: "10 mg/ml Sol") == nil)
        #expect(PackageStrengthService.boxText(nil, beside: "500 mg Tab") == nil)
    }

    @Test func eachVariantGetsItsProductsStrength() async {
        let strengths = await PackageStrengthService.boxStrengths(
            rxcuis: ["727573", "2099697", "310429", "999999", "2099697"],
            urlSession: session()
        )
        #expect(strengths == ["727573": "10 mg/mL", "2099697": "75 mg/0.5 mL", "310429": "20 mg"])
    }

    @Test func noRxcuisAskNothing() async {
        #expect(await PackageStrengthService.boxStrengths(rxcuis: [], urlSession: session()).isEmpty)
    }

    @Test func theSelectionLeadsWithTheBox() {
        let result = MedicationLookupResult(
            displayName: "XYOSTED", canonicalName: "XYOSTED", routeSummary: "Injectable", rxNormCode: nil, variants: []
        )
        let pen = MedicationVariant(strengthAndForm: "150 mg/ml Auto-Injector 0.5 ml", rxcui: "2099697")
        #expect(MedicationSelection(result: result, variant: pen, boxText: "75 mg/0.5 mL").strengthText
            == "75 mg/0.5 mL (150 mg/ml Auto-Injector 0.5 ml)")
        #expect(MedicationSelection(result: result, variant: pen).strengthText == "150 mg/ml Auto-Injector 0.5 ml")
        #expect(MedicationSelection(result: result, variant: MedicationVariant(strengthAndForm: "", rxcui: nil)).strengthText == nil)
    }
}
