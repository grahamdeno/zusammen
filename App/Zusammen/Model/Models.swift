import Foundation

/// A recipe in the family's shared space. The cook is the person who added it.
struct Recipe: Identifiable, Hashable {
    var id: String
    var title: String
    var story: String
    var ingredients: [String]
    var cookName: String
    var cookID: String
    var cardPhoto: URL?
    var created: Date
}

/// One numbered step of a recipe.
struct Step: Identifiable, Hashable {
    var id: String
    var recipeID: String
    var position: Int
    var text: String
}

/// One short video (or text note) in a step's volley.
struct Clip: Identifiable, Hashable {
    var id: String
    var recipeID: String
    var stepID: String
    var authorName: String
    var authorID: String
    var caption: String
    var video: URL?
    var created: Date
}

/// Plain rules the views use. Kept free of CloudKit so they can be unit tested.
enum Rules {
    /// Splits a block of text into trimmed, non-empty lines, dropping list markers like "1.", "-" or "•".
    static func lines(from text: String) -> [String] {
        text.split(whereSeparator: \.isNewline)
            .map { line -> String in
                var s = line.trimmingCharacters(in: .whitespaces)
                if let range = s.range(of: #"^(\d+[\.\)]|[-•*])\s*"#, options: .regularExpression) {
                    s.removeSubrange(range)
                }
                return s.trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
    }

    /// Clips of one step, oldest first.
    static func volley(_ clips: [Clip], stepID: String) -> [Clip] {
        clips.filter { $0.stepID == stepID }.sorted { $0.created < $1.created }
    }

    /// A step is waiting for its cook when its newest clip was posted by someone else.
    static func isWaitingForCook(_ clips: [Clip], stepID: String, cookID: String) -> Bool {
        guard let last = volley(clips, stepID: stepID).last else { return false }
        return last.authorID != cookID
    }

    /// Steps of recipes this person cooks where someone is waiting on them.
    static func waitingSteps(recipes: [Recipe], steps: [Step], clips: [Clip], myID: String) -> [Step] {
        let mine = Set(recipes.filter { $0.cookID == myID }.map(\.id))
        return steps
            .filter { mine.contains($0.recipeID) && isWaitingForCook(clips, stepID: $0.id, cookID: myID) }
            .sorted { ($0.recipeID, $0.position) < ($1.recipeID, $1.position) }
    }

    /// Recipes grouped by the person who cooks them, cooks in alphabetical order, recipes by title.
    static func byCook(_ recipes: [Recipe]) -> [(cook: String, recipes: [Recipe])] {
        Dictionary(grouping: recipes, by: \.cookName)
            .map { (cook: $0.key, recipes: $0.value.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }) }
            .sorted { $0.cook.localizedCaseInsensitiveCompare($1.cook) == .orderedAscending }
    }

    /// Keeps the cook view's current step inside the recipe.
    static func clampStep(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index, 0), count - 1)
    }

    /// The cooking time a step mentions, in minutes ("simmer 20 minutes", "bake 1 to 2 hours" gives the longer).
    static func minutes(in text: String) -> Int? {
        let pattern = #"(\d+)\s*(?:-|–|to)?\s*(\d+)?\s*(minutes?|mins?|hours?|hrs?)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        func number(_ i: Int) -> Int? {
            guard let r = Range(m.range(at: i), in: text) else { return nil }
            return Int(text[r])
        }
        guard let first = number(1), let unitRange = Range(m.range(at: 3), in: text) else { return nil }
        let value = max(first, number(2) ?? 0)
        let isHours = text[unitRange].lowercased().hasPrefix("h")
        let total = isHours ? value * 60 : value
        return total > 0 && total <= 24 * 60 ? total : nil
    }

    // MARK: Ingredients in a step

    private static let fillerWords: Set<String> = [
        "cup", "cups", "c", "tbsp", "tablespoon", "tablespoons", "tbs", "tsp", "teaspoon", "teaspoons", "oz", "ounce",
        "ounces", "lb", "lbs", "pound", "pounds", "g", "gram", "grams", "kg", "ml", "l", "liter", "litre", "quart", "pint",
        "can", "cans", "clove", "cloves", "pinch", "dash", "package", "packages", "pkg", "jar", "bunch", "slice", "slices",
        "piece", "pieces", "stick", "sticks", "head", "sprig", "sprigs", "handful", "bag", "box", "container",
        "chopped", "diced", "minced", "sliced", "fresh", "large", "small", "medium", "finely", "roughly", "coarsely",
        "drained", "divided", "optional", "to", "taste", "of", "and", "or", "for", "the", "a", "an", "cut", "into", "plus",
        "more", "ground", "whole", "peeled", "softened", "melted", "cold", "warm", "room", "temperature", "about", "inch",
        "cubes", "cubed", "thinly", "packed", "grated", "shredded", "frozen", "cooked", "uncooked", "boneless", "skinless",
        "extra", "virgin", "red", "green", "white", "black", "yellow", "brown", "dark", "light", "sweet", "hot", "dry",
        "dried", "unsalted", "salted", "low", "sodium", "fat", "free", "organic", "rinsed", "trimmed", "halved",
        "quartered", "beaten", "lightly", "well", "at", "in", "with", "each", "few", "some", "your", "favorite", "x",
    ]

    /// Words that only identify an ingredient together with another word ("lemon juice", not just "juice").
    private static let genericWords: Set<String> = [
        "juice", "oil", "sauce", "powder", "flakes", "seed", "seeds", "leaf", "leaves", "zest", "paste", "stock", "broth",
        "extract", "vinegar", "cheese", "flour", "sugar", "milk", "cream", "water", "mix", "seasoning", "spice",
    ]

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.letters.inverted)
            .filter { $0.count > 1 }
            .map(stem)
    }

    private static func stem(_ word: String) -> String {
        if word.count > 4, word.hasSuffix("oes") { return String(word.dropLast(2)) }
        if word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss") { return String(word.dropLast()) }
        return word
    }

    private static func appears(_ word: String, in stepWords: [String]) -> Bool {
        stepWords.contains { w in
            w == word || (min(w.count, word.count) >= 4 && (w.hasPrefix(word) || word.hasPrefix(w)))
        }
    }

    /// The ingredient lines a step mentions, in the order of the ingredients list, so the cook sees amounts in place.
    static func ingredientsUsed(in stepText: String, ingredients: [String]) -> [String] {
        let stepWords = words(stepText)
        let filler = Set(fillerWords.map(stem))
        let generic = Set(genericWords.map(stem))
        return ingredients.filter { line in
            let significant = words(line).filter { !filler.contains($0) }
            guard !significant.isEmpty else { return false }
            if significant.allSatisfy({ appears($0, in: stepWords) }) { return true }
            let hasGeneric = significant.contains { generic.contains($0) }
            return !hasGeneric && significant.contains { appears($0, in: stepWords) }
        }
    }

    /// Splits "1 1/2 cups flour, sifted" into the amount ("1 1/2 cups") and the rest ("flour, sifted").
    static func splitAmount(_ line: String) -> (amount: String, item: String) {
        let units: Set<String> = ["cup", "cups", "c", "tbsp", "tablespoon", "tablespoons", "tbs", "tsp", "teaspoon",
                                  "teaspoons", "oz", "ounce", "ounces", "lb", "lbs", "pound", "pounds", "g", "gram",
                                  "grams", "kg", "ml", "l", "can", "cans", "clove", "cloves", "pinch", "dash", "package",
                                  "jar", "bunch", "slice", "slices", "stick", "sticks", "quart", "pint", "handful"]
        let tokens = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        var count = 0
        for token in tokens {
            let bare = token.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".,()"))
            let isNumber = bare.range(of: #"^[0-9½⅓⅔¼¾⅛/.\-–]+$"#, options: .regularExpression) != nil
            if isNumber || (count > 0 && units.contains(bare)) { count += 1 } else { break }
        }
        guard count > 0, count < tokens.count else { return ("", line) }
        return (tokens.prefix(count).joined(separator: " "), tokens.dropFirst(count).joined(separator: " "))
    }

    /// "The DeNoyer Family" from "Graham DeNoyer"; "Graham's family" when there's only one name.
    static func defaultFamilyName(for person: String) -> String {
        let parts = person.split(separator: " ").map(String.init)
        if parts.count >= 2, let last = parts.last { return "The \(last) Family" }
        if let first = parts.first { return "\(first)'s family" }
        return "Your family"
    }

    /// Steps of one recipe in order.
    static func steps(_ steps: [Step], recipeID: String) -> [Step] {
        steps.filter { $0.recipeID == recipeID }.sorted { $0.position < $1.position }
    }
}
