import Foundation

/// A recipe read from a web page, for the person to check before saving.
struct ImportedRecipe: Equatable {
    var title: String
    var story: String
    var ingredients: [String]
    var steps: [String]
}

/// Imports a recipe from a web page the person pastes.
///
/// This is the only network use in Zusammen besides CloudKit (privacy guard allows it in this file only). It sends one
/// plain request for the page: no cookies, no stored data, nothing about the family. The page is untrusted data: it is
/// only searched for the standard schema.org Recipe description and never treated as instructions.
enum RecipeImporter {
    enum ImportError: LocalizedError {
        case badAddress, unreachable, tooLarge, noRecipe

        var errorDescription: String? {
            switch self {
            case .badAddress: return String(localized: "That doesn't look like a web address. Copy the page's link and paste it here.")
            case .unreachable: return String(localized: "The page couldn't be opened. Check the link and your connection, then try again.")
            case .tooLarge: return String(localized: "That page is too large to read.")
            case .noRecipe: return String(localized: "This page doesn't describe its recipe in the standard way, so it can't be imported. You can type it instead.")
            }
        }
    }

    static let maxBytes = 5_000_000

    static func importRecipe(from text: String) async throws -> ImportedRecipe {
        var address = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !address.lowercased().hasPrefix("http") { address = "https://" + address }
        guard var parts = URLComponents(string: address), let host = parts.host, host.contains(".") else {
            throw ImportError.badAddress
        }
        parts.scheme = "https"
        guard let url = parts.url else { throw ImportError.badAddress }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ImportError.unreachable
        }
        guard (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? false else {
            throw ImportError.unreachable
        }
        guard data.count <= maxBytes else { throw ImportError.tooLarge }
        let html = String(decoding: data, as: UTF8.self)
        guard var recipe = parse(html: html) else { throw ImportError.noRecipe }
        let source = "From " + host.replacingOccurrences(of: "www.", with: "")
        recipe.story = recipe.story.isEmpty ? source : recipe.story + "\n\n" + source
        return recipe
    }

    /// Finds the schema.org Recipe in a page's JSON-LD blocks.
    static func parse(html: String) -> ImportedRecipe? {
        let pattern = #"<script[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>(.*?)</script>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return nil
        }
        let range = NSRange(html.startIndex..., in: html)
        for match in regex.matches(in: html, range: range) {
            guard let r = Range(match.range(at: 1), in: html),
                  let data = String(html[r]).data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) else { continue }
            if let node = findRecipe(json), let recipe = build(node) {
                return recipe
            }
        }
        return nil
    }

    private static func findRecipe(_ value: Any) -> [String: Any]? {
        if let dict = value as? [String: Any] {
            if isRecipe(dict["@type"]) { return dict }
            if let graph = dict["@graph"], let found = findRecipe(graph) { return found }
            if let main = dict["mainEntity"], let found = findRecipe(main) { return found }
        } else if let array = value as? [Any] {
            for item in array { if let found = findRecipe(item) { return found } }
        }
        return nil
    }

    private static func isRecipe(_ type: Any?) -> Bool {
        if let t = type as? String { return t.lowercased() == "recipe" }
        if let ts = type as? [Any] { return ts.contains { ($0 as? String)?.lowercased() == "recipe" } }
        return false
    }

    private static func build(_ node: [String: Any]) -> ImportedRecipe? {
        let title = clean(node["name"] as? String ?? "")
        let ingredients = ((node["recipeIngredient"] ?? node["ingredients"]) as? [Any] ?? [])
            .compactMap { $0 as? String }.map(clean).filter { !$0.isEmpty }
        let all = instructions(node["recipeInstructions"]).map(clean).filter { !$0.isEmpty }
        // Sites often put notes (make ahead, storage, variations) in with the steps. They aren't steps to cook,
        // so they go with the story instead.
        let steps = all.filter { !isNote($0) }
        let notes = all.filter(isNote)
        guard !title.isEmpty, !steps.isEmpty || !ingredients.isEmpty else { return nil }
        let story = ([clean(node["description"] as? String ?? "")] + notes).filter { !$0.isEmpty }.joined(separator: "\n\n")
        return ImportedRecipe(title: title, story: story, ingredients: ingredients, steps: steps)
    }

    static func isNote(_ text: String) -> Bool {
        let lower = text.lowercased()
        let starts = ["note", "notes", "tip", "tips", "make ahead", "make-ahead", "storage", "store", "to store", "leftovers",
                      "variation", "variations", "ingredient variations", "ingredient/equipment variations",
                      "equipment", "substitution", "substitutions", "nutrition", "serving suggestion", "freezing", "to freeze"]
        return starts.contains { lower.hasPrefix($0 + ":") || lower.hasPrefix($0 + " :") }
    }

    private static func instructions(_ value: Any?) -> [String] {
        if let text = value as? String {
            return Rules.lines(from: text.replacingOccurrences(of: "<br>", with: "\n"))
        }
        if let array = value as? [Any] { return array.flatMap { instructions($0) } }
        if let dict = value as? [String: Any] {
            if let items = dict["itemListElement"] { return instructions(items) }
            if let text = dict["text"] as? String { return [text] }
            if let name = dict["name"] as? String { return [name] }
        }
        return []
    }

    /// Removes tags and decodes the common HTML entities. The result is plain text only.
    static func clean(_ text: String) -> String {
        var s = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        let named = ["&amp;": "&", "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&lt;": "<", "&gt;": ">", "&nbsp;": " ",
                     "&frac12;": "½", "&frac14;": "¼", "&frac34;": "¾", "&deg;": "°", "&ndash;": "-", "&mdash;": "-"]
        for (entity, char) in named { s = s.replacingOccurrences(of: entity, with: char) }
        if let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);") {
            let ns = s as NSString
            var result = ""
            var last = 0
            for m in regex.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
                result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
                let hex = ns.substring(with: m.range(at: 1)) == "x"
                let digits = ns.substring(with: m.range(at: 2))
                if let code = UInt32(digits, radix: hex ? 16 : 10), let scalar = Unicode.Scalar(code) {
                    result.append(Character(scalar))
                }
                last = m.range.location + m.range.length
            }
            result += ns.substring(from: last)
            s = result
        }
        // "time.Make ahead" from sites that run sentences together: put the space back.
        s = s.replacingOccurrences(of: "([a-z0-9)][.!?])([A-Z][a-z])", with: "$1 $2", options: .regularExpression)
        return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
