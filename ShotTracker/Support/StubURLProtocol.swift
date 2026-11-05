#if DEBUG
import Foundation

/// Canned RxTerms, RxNav and openFDA answers for `-uiTestStubNetwork` runs. Any search
/// term returns two results built from the term (an oral pill with two strengths and an
/// injectable with two, one of them a 0.5 mL auto-injector); the term "zzz" returns no
/// matches and "offline" fails like a dropped connection. openFDA always returns one
/// label; its NDC directory knows each stub strength's box text (`boxStrengths`).
nonisolated final class StubURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        guard let host = request.url?.host else { return false }
        return host == "clinicaltables.nlm.nih.gov" || host == "api.fda.gov" || host == "rxnav.nlm.nih.gov"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        if url.host == "clinicaltables.nlm.nih.gov" {
            let term = items.first { $0.name == "terms" }?.value ?? ""
            if term.lowercased() == "offline" {
                client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
                return
            }
            respond(Self.rxTerms(for: term), url: url)
        } else if url.host == "rxnav.nlm.nih.gov" {
            respond(Self.rxNavNDCProperties(rxcui: items.first { $0.name == "id" }?.value ?? ""), url: url)
        } else if url.path.hasSuffix("/ndc.json") {
            respond(Self.openFDANDC(search: items.first { $0.name == "search" }?.value ?? ""), url: url)
        } else {
            respond(Self.openFDALabel, url: url)
        }
    }

    override func stopLoading() {}

    private func respond(_ body: String, url: URL) {
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    static func rxTerms(for term: String) -> String {
        let name = term.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        // `[0,[],{},[]]` is what RxTerms really sends for no hits.
        guard name.lowercased() != "zzz", !name.isEmpty else { return #"[0,[],{},[]]"# }
        return """
        [2,["\(name) (Oral Pill)","\(name) (Injectable)"],\
        {"STRENGTHS_AND_FORMS":[[" 20 mg Tab"," 40 mg Tab"],[" 10 mg/ml Sol","150 mg/ml Auto-Injector 0.5 ml"]],\
        "RXCUIS":[["310429","313988"],["727573","2099697"]],"SXDG_RXCUI":["1000001","1000002"]},\
        [["\(name) (Oral Pill)"],["\(name) (Injectable)"]]]
        """
    }

    /// openFDA's labelled strength per stub RxCUI (its product NDC is "STUB-<rxcui>").
    static let boxStrengths = [
        "310429": ["20 mg/1"],
        "313988": ["40 mg/1"],
        "727573": ["10 mg/mL"],
        "2099697": ["75 mg/.5mL"],
    ]

    static func rxNavNDCProperties(rxcui: String) -> String {
        guard boxStrengths[rxcui] != nil else { return "{}" }
        return #"{"ndcPropertyList":{"ndcProperty":[{"ndc9":"STUB-\#(rxcui)","rxcui":"\#(rxcui)"}]}}"#
    }

    static func openFDANDC(search: String) -> String {
        let products = boxStrengths.keys.sorted().filter { search.contains("\"STUB-\($0)\"") }.map { rxcui in
            let ingredients = boxStrengths[rxcui, default: []].map { #"{"name":"STUBIX","strength":"\#($0)"}"# }
            return #"{"product_ndc":"STUB-\#(rxcui)","active_ingredients":[\#(ingredients.joined(separator: ","))]}"#
        }
        guard !products.isEmpty else { return #"{"error":{"code":"NOT_FOUND","message":"No matches found!"}}"# }
        return #"{"results":[\#(products.joined(separator: ","))]}"#
    }

    static let openFDALabel = """
    {"results":[{"description":["Stub label description."],\
    "indications_and_usage":["Stub indications."],"warnings":["Stub warnings."],\
    "boxed_warning":["Stub boxed warning."],"adverse_reactions":["Stub adverse reactions."],\
    "openfda":{"brand_name":["Stubix"],"manufacturer_name":["Stub Labs"],"route":["ORAL"],"rxcui":["310429"]}}]}
    """
}
#endif
