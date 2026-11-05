import Foundation

/// What the box says for each strength in the picker. RxTerms writes an injectable's
/// strength per mL ("150 mg/ml Auto-Injector 0.5 ml"), so a 75 mg Xyosted pen never
/// shows "75". The FDA's NDC directory has each product's labelled strength as a field
/// ("75 mg/.5mL"), and RxNav links a variant's RxCUI to its products: RxCUI → product
/// NDCs (RxNav `ndcproperties`) → `active_ingredients[].strength` (openFDA
/// `drug/ndc.json`). Nothing is computed from the RxTerms text. Never throws: a
/// variant with no listing just shows the RxTerms text, as before.
enum PackageStrengthService {
    /// Products asked about per variant. Every product of one RxCUI carries the same
    /// strength (the RxCUI is the strength), so a few are enough, and metformin 500 mg
    /// alone has ~150 products.
    static let productsPerVariant = 3
    /// RxNav asks for at most 20 requests a second.
    static let concurrentRequests = 6

    /// The box text for each RxCUI that has a listing.
    static func boxStrengths(
        rxcuis: [String],
        urlSession: URLSession = LaunchOptions.urlSession
    ) async -> [String: String] {
        let unique = Array(Set(rxcuis)).sorted()
        guard !unique.isEmpty else { return [:] }

        var productsByRxcui: [String: [String]] = [:]
        for start in stride(from: 0, to: unique.count, by: concurrentRequests) {
            let batch = unique[start..<min(start + concurrentRequests, unique.count)]
            await withTaskGroup(of: (String, [String]).self) { group in
                for rxcui in batch {
                    group.addTask { (rxcui, await productNDCs(rxcui: rxcui, urlSession: urlSession)) }
                }
                for await (rxcui, products) in group where !products.isEmpty {
                    productsByRxcui[rxcui] = products
                }
            }
            if Task.isCancelled { return [:] }
        }

        let products = Array(Set(productsByRxcui.values.joined())).sorted()
        let strengths = await labelledStrengths(productNDCs: products, urlSession: urlSession)

        return productsByRxcui.compactMapValues { products in
            products.lazy.compactMap { strengths[$0] }.first
        }
    }

    /// "75 mg/.5mL" → "75 mg/0.5 mL", "500 mg/1" → "500 mg" (per tablet), several
    /// ingredients joined: "5 mg / 300 mg". Only spacing and the "/1" unit change.
    static func boxText(ingredientStrengths: [String]) -> String? {
        let parts = ingredientStrengths.compactMap { strength -> String? in
            let trimmed = strength.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return nil }
            guard let slash = trimmed.firstIndex(of: "/") else { return trimmed }

            let amount = trimmed[..<slash].trimmingCharacters(in: .whitespaces)
            var per = trimmed[trimmed.index(after: slash)...].trimmingCharacters(in: .whitespaces)
            if per == "1" { return amount }
            if per.hasPrefix(".") { per = "0" + per }
            if let unitStart = per.firstIndex(where: \.isLetter), unitStart != per.startIndex,
               per[per.index(before: unitStart)] != " " {
                per.insert(" ", at: unitStart)
            }
            return "\(amount)/\(per)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: " / ")
    }

    /// The box text worth showing beside a variant: nil when RxTerms already says it
    /// ("500 mg" for "500 mg Tab").
    static func boxText(_ boxText: String?, beside strengthAndForm: String) -> String? {
        guard let boxText, !boxText.isEmpty else { return nil }
        return strengthAndForm.localizedCaseInsensitiveContains(boxText) ? nil : boxText
    }

    private static func productNDCs(rxcui: String, urlSession: URLSession) async -> [String] {
        var components = URLComponents(string: "https://rxnav.nlm.nih.gov/REST/ndcproperties.json")
        components?.queryItems = [URLQueryItem(name: "id", value: rxcui)]
        guard
            let url = components?.url,
            let (data, _) = try? await urlSession.data(from: url),
            let decoded = try? JSONDecoder().decode(RxNavNDCProperties.self, from: data)
        else {
            return []
        }

        var seen = Set<String>()
        let products = (decoded.ndcPropertyList?.ndcProperty ?? []).compactMap(\.ndc9).filter { seen.insert($0).inserted }
        return Array(products.prefix(productsPerVariant))
    }

    private static func labelledStrengths(productNDCs: [String], urlSession: URLSession) async -> [String: String] {
        guard !productNDCs.isEmpty else { return [:] }
        var components = URLComponents(string: "https://api.fda.gov/drug/ndc.json")
        components?.queryItems = [
            URLQueryItem(name: "search", value: "product_ndc:(\(productNDCs.map { "\"\($0)\"" }.joined(separator: " ")))"),
            URLQueryItem(name: "limit", value: "100"),
        ]
        guard
            let url = components?.url,
            let (data, _) = try? await urlSession.data(from: url),
            let decoded = try? JSONDecoder().decode(OpenFDANDCResponse.self, from: data)
        else {
            return [:]
        }

        var strengths: [String: String] = [:]
        for product in decoded.results ?? [] {
            guard
                let ndc = product.productNDC,
                let text = boxText(ingredientStrengths: (product.activeIngredients ?? []).compactMap(\.strength))
            else { continue }
            strengths[ndc] = text
        }
        return strengths
    }
}

private struct RxNavNDCProperties: Decodable {
    let ndcPropertyList: List?

    struct List: Decodable {
        let ndcProperty: [Property]?
    }

    struct Property: Decodable {
        let ndc9: String?
    }
}

private struct OpenFDANDCResponse: Decodable {
    let results: [Product]?

    struct Product: Decodable {
        let productNDC: String?
        let activeIngredients: [Ingredient]?

        enum CodingKeys: String, CodingKey {
            case productNDC = "product_ndc"
            case activeIngredients = "active_ingredients"
        }
    }

    struct Ingredient: Decodable {
        let strength: String?
    }
}
