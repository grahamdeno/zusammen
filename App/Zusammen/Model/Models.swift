import Foundation

/// A recipe in the family's shared space. The cook is the person who added it.
struct Recipe: Identifiable, Hashable, Codable {
    var id: String
    var title: String
    var story: String
    var ingredients: [String]
    var cookName: String
    var cookID: String
    var cardPhoto: URL?
    var created: Date
    var questionsOff = false
    var sourceURL = ""
    var adaptedFrom = ""
    var dishPhoto: URL? = nil
    var cardPages: [URL] = []
    /// Set on a recipe copied to another family: the ID of the recipe it was first copied from. Older copies have none.
    var copyOf: String? = nil
    /// When it was last changed, to tell which of two copies was edited.
    var updated: Date? = nil

    /// The recipe's picture: the finished dish if there is one, else the original card.
    var picture: URL? { dishPhoto ?? cardPhoto }
}

/// One numbered step of a recipe.
struct Step: Identifiable, Hashable, Codable {
    var id: String
    var recipeID: String
    var position: Int
    var text: String
}

/// One short video (or text note) in a step's volley.
struct Clip: Identifiable, Hashable, Codable {
    var id: String
    var recipeID: String
    var stepID: String
    var authorName: String
    var authorID: String
    var caption: String
    var video: URL?
    var created: Date
    var pinned = false
    var hidden = false
    var transcript = ""

    /// An "I made it" photo or video, or the cook's answer to one, rather than a question or answer on a step.
    var isMade: Bool { id.hasPrefix("made-") }
    var isMadePhoto: Bool { id.hasPrefix("made-photo-") }
    var isMadeAnswer: Bool { id.hasPrefix("made-answer-") }
    /// A one-line thank-you on a step. It isn't a question: it never shows as a page, a count or "waiting".
    var isThanks: Bool { id.hasPrefix("thanks-") }
}

/// Someone in the family saying "I'm cooking this", so others can follow along.
struct CookSession: Identifiable, Hashable, Codable {
    var id: String
    var recipeID: String
    var cookID: String
    var cookName: String
    var step: Int
    var done: Bool
    var updated: Date

    /// A cook that's finished, or hasn't moved in six hours, no longer shows.
    var isActive: Bool { !done && updated.timeIntervalSinceNow > -6 * 3600 }
}

/// Food categories, worked out on the phone from a recipe's title (then its ingredients). No data is stored.
enum FoodCategory: String, CaseIterable, Identifiable {
    case breakfast = "Breakfast", mains = "Mains", soups = "Soups", salads = "Salads", sides = "Sides",
         breads = "Breads", desserts = "Desserts", drinks = "Drinks", favorites = "Other"
    var id: String { rawValue }

    var keywords: [String] {
        switch self {
        case .breakfast: return ["pancake", "waffle", "omelet", "omelette", "breakfast", "granola", "oatmeal", "french toast", "frittata", "quiche", "hash brown"]
        case .soups: return ["soup", "stew", "chili", "chowder", "gumbo", "bisque", "broth", "pho"]
        case .salads: return ["salad", "slaw"]
        case .desserts: return ["cake", "pie", "cookie", "brownie", "pudding", "ice cream", "tart", "fudge", "crumble", "cobbler", "cheesecake", "dessert", "candy", "frosting"]
        case .breads: return ["bread", "biscuit", "roll", "muffin", "scone", "loaf", "bagel", "cornbread", "pretzel"]
        case .drinks: return ["punch", "lemonade", "cocktail", "smoothie", "tea", "cider", "eggnog", "coffee"]
        case .sides: return ["potato", "beans", "rice", "mac and cheese", "gravy", "stuffing", "dressing", "casserole", "vegetables", "corn", "greens", "dip"]
        case .mains: return ["roast", "chicken", "beef", "pork", "fish", "salmon", "shrimp", "pasta", "lasagna", "meatloaf", "brisket", "taco", "burger", "steak", "ham", "turkey", "sandwich", "pizza", "curry", "noodle"]
        case .favorites: return []
        }
    }

    /// Order matters: "potato salad" is a salad, "chicken soup" is a soup, "banana bread" is a bread.
    static let checkOrder: [FoodCategory] = [.desserts, .breakfast, .soups, .salads, .breads, .drinks, .sides, .mains]

    static func of(_ recipe: Recipe) -> FoodCategory {
        func find(in text: String) -> FoodCategory? {
            let t = " " + text.lowercased() + " "
            return checkOrder.first { category in
                category.keywords.contains { t.range(of: "\\b" + $0 + "(s|es)?\\b", options: .regularExpression) != nil }
            }
        }
        return find(in: recipe.title) ?? find(in: recipe.ingredients.joined(separator: " ")) ?? .favorites
    }
}

/// Plain rules the views use. Kept free of CloudKit so they can be unit tested.
enum Rules {
    /// The store section an item belongs to, so the list reads in the order you walk the store.
    static let aisles = ["Produce", "Meat and fish", "Dairy and eggs", "Bakery", "Pantry", "Spices", "Frozen", "Drinks", "Other"]

    static func aisle(for name: String) -> String {
        // Words match only from their start ("ham" isn't in "graham"), and a few known names come first.
        let n = " " + name.lowercased().replacingOccurrences(of: "-", with: " ") + " "
        let map: [(String, [String])] = [
            ("Produce", ["eggplant", "watermelon", "bell pepper", "green bean"]),
            ("Pantry", ["peanut butter", "coconut milk", "cream of", "baking powder", "baking soda", "graham", "beef broth", "chicken broth", "beef stock", "chicken stock", "bouillon"]),
            ("Other", ["foil", "paper towel", "plastic wrap", "parchment"]),
            ("Dairy and eggs", ["milk", "cream", "butter", "cheese", "yogurt", "yoghurt", "egg", "quark", "sour cream", "buttermilk"]),
            ("Spices", ["salt", "pepper", "peppercorn", "chili powder", "chilli powder", "paprika", "cinnamon", "nutmeg", "cumin", "oregano", "thyme", "bay lea", "clove", "vanilla", "caraway", "marjoram", "spice"]),
            ("Meat and fish", ["beef", "pork", "chicken", "bacon", "sausage", "ham", "turkey", "lamb", "veal", "fish", "salmon", "shrimp", "tuna", "mince", "ground", "steak", "chuck", "roast", "brisket", "ribs", "chops"]),
            ("Produce", ["onion", "garlic", "potato", "carrot", "apple", "lemon", "lime", "tomato", "lettuce", "cabbage", "celery", "pickle", "parsley", "dill", "chive", "mushroom", "pepper ", "leek", "berr", "strawberr", "blueberr", "raspberr", "cranberr", "banana", "herb", "cucumber", "zucchini", "spinach", "ginger", "orange"]),
            ("Bakery", ["bread", "roll", "bun", "tortilla", "baguette", "pretzel"]),
            ("Frozen", ["frozen", "ice cream", "peas"]),
            ("Drinks", ["wine", "beer", "juice", "coffee", "tea", "soda", "water"]),
            ("Pantry", ["flour", "sugar", "oil", "vinegar", "mustard", "rice", "pasta", "noodle", "stock", "broth", "baking", "yeast", "honey", "jam", "oat", "breadcrumb", "can ", "tin", "bean", "lentil", "sauce", "ketchup", "chocolate", "cocoa", "nut", "walnut", "peanut", "almond", "pecan", "hazelnut", "raisin", "corn", "cornstarch"]),
        ]
        for (aisle, words) in map where words.contains(where: { n.contains(" " + $0) }) { return aisle }
        return "Other"
    }

    /// Which existing step each edited line keeps, so its videos follow it. Unchanged wording wins first, even when the
    /// steps were rearranged; changed lines then take the remaining steps in order; extra lines are new steps.
    static func matchSteps(existing: [String], new: [String]) -> [Int?] {
        var result = [Int?](repeating: nil, count: new.count)
        var used = Set<Int>()
        for (i, text) in new.enumerated() {
            if let j = existing.indices.first(where: { !used.contains($0) && existing[$0] == text }) {
                result[i] = j
                used.insert(j)
            }
        }
        var free = existing.indices.filter { !used.contains($0) }.makeIterator()
        for i in new.indices where result[i] == nil {
            if let j = free.next() { result[i] = j; used.insert(j) }
        }
        return result
    }

    /// Minutes each step is likely to take: the time written in it, or a few minutes for hands-on steps.
    /// Minutes a step says it takes, or 0 when it doesn't say. "Ready at" shows only when some step has a time.
    static func stepMinutes(_ text: String) -> Int { minutes(in: text) ?? 0 }

    /// A safe file name from a title: letters, numbers and spaces only, never empty.
    static func fileName(_ title: String) -> String {
        let kept = title.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0 == " " }
        let name = String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? String(localized: "Family cookbook") : String(name.prefix(60))
    }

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
        clips.filter { $0.stepID == stepID && !$0.isThanks }.sorted { $0.created < $1.created }
    }

    /// Thank-yous on a step, oldest first.
    static func thanks(_ clips: [Clip], stepID: String) -> [Clip] {
        clips.filter { $0.stepID == stepID && $0.isThanks }.sorted { $0.created < $1.created }
    }

    /// Whether this person can say thanks: they asked, the cook has answered since, and they haven't thanked that answer.
    static func canThank(_ clips: [Clip], stepID: String, cookID: String, myID: String) -> Bool {
        let volley = volley(clips, stepID: stepID)
        guard myID != cookID, let last = volley.last, last.authorID == cookID,
              volley.contains(where: { $0.authorID == myID && $0.created < last.created }) else { return false }
        return !thanks(clips, stepID: stepID).contains { $0.authorID == myID && $0.created >= last.created }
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
    /// Every time a step mentions, in order, without repeats: "simmer 20 minutes … boil 10 minutes" gives [20, 10].
    static func allMinutes(in text: String) -> [Int] {
        let pattern = #"\d+\s*(?:-|–|to)?\s*(?:\d+)?\s*(?:minutes?|mins?|hours?|hrs?)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        var found: [Int] = []
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range, in: text), let value = minutes(in: String(text[range])),
                  !found.contains(value) else { continue }
            found.append(value)
        }
        return found
    }

    /// "20 min", "1 h 30 min", "2 h".
    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return String(localized: "\(minutes) min") }
        let rest = minutes % 60
        return rest == 0 ? String(localized: "\(minutes / 60) h") : String(localized: "\(minutes / 60) h \(rest) min")
    }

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
    /// Where the step's ingredients are mentioned in its text, with the amount just before them ("2 tbsp sour cream"),
    /// so they can be shown in bold. A run of words counts only if it holds a real ingredient word, not just "fresh".
    static func ingredientSpans(in text: String, ingredients: [String]) -> [Range<String.Index>] {
        let used = ingredientsUsed(in: text, ingredients: ingredients)
        guard !used.isEmpty else { return [] }
        let filler = Set(fillerWords.map(stem))
        let stop: Set<String> = ["and", "or", "the", "of", "to", "in", "with", "for", "into", "on", "at", "as", "until",
                                 "about", "your", "it", "them", "then"]
        var significant = Set<String>(), any = Set<String>()
        for line in used {
            let core = (line.split(separator: ",").first.map(String.init) ?? line)
                .replacingOccurrences(of: #"\(.*?\)"#, with: "", options: .regularExpression)
            for word in words(core) where !stop.contains(word) {
                any.insert(word)
                if !filler.contains(word) { significant.insert(word) }
            }
        }
        var tokens: [(range: Range<String.Index>, stem: String)] = []
        var i = text.startIndex
        while i < text.endIndex {
            if text[i].isLetter {
                var j = i
                while j < text.endIndex, text[j].isLetter { j = text.index(after: j) }
                let folded = String(text[i..<j]).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                tokens.append((i..<j, stem(folded)))
                i = j
            } else {
                i = text.index(after: i)
            }
        }
        func matches(_ word: String, _ set: Set<String>) -> Bool {
            word.count > 1 && set.contains { $0 == word || (min($0.count, word.count) >= 4 && ($0.hasPrefix(word) || word.hasPrefix($0))) }
        }
        let amountBefore = #"[0-9½⅓⅔¼¾⅛][0-9½⅓⅔¼¾⅛/.\- ]*(?:(?:tbsp|tsp|cups?|oz|ounces?|lbs?|pounds?|g|grams?|kg|ml|l|cans?|cloves?|pinch(?:es)?|dash(?:es)?|packages?|jars?|bunch(?:es)?|slices?|sticks?|handfuls?)\.?\s+)?$"#
        var spans: [Range<String.Index>] = []
        var k = 0
        while k < tokens.count {
            guard matches(tokens[k].stem, any) else { k += 1; continue }
            var end = k
            var real = matches(tokens[k].stem, significant)
            while end + 1 < tokens.count, matches(tokens[end + 1].stem, any),
                  text[tokens[end].range.upperBound..<tokens[end + 1].range.lowerBound].allSatisfy({ $0 == " " || $0 == "-" }) {
                end += 1
                if matches(tokens[end].stem, significant) { real = true }
            }
            if real {
                var start = tokens[k].range.lowerBound
                let before = String(text[text.startIndex..<start])
                if let found = before.range(of: amountBefore, options: [.regularExpression, .caseInsensitive]) {
                    start = text.index(text.startIndex, offsetBy: before.distance(from: before.startIndex, to: found.lowerBound))
                }
                spans.append(start..<tokens[end].range.upperBound)
            }
            k = end + 1
        }
        return spans
    }

    static func ingredientsUsed(in stepText: String, ingredients: [String]) -> [String] {
        let stepWords = words(stepText)
        let filler = Set(fillerWords.map(stem))
        let generic = Set(genericWords.map(stem))
        return ingredients.filter { line in
            // Match on the ingredient itself: notes after a comma or in brackets ("such as canola") are left out.
            let core = (line.split(separator: ",").first.map(String.init) ?? line)
                .replacingOccurrences(of: #"\(.*?\)"#, with: "", options: .regularExpression)
            let significant = words(core).filter { !filler.contains($0) }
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
    /// Typing a family's name to confirm deleting it: case, extra spaces and curly quotes don't matter.
    static func namesMatch(_ typed: String, _ name: String) -> Bool {
        func plain(_ s: String) -> String {
            s.replacingOccurrences(of: "\u{2019}", with: "'")
                .split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
        }
        let target = plain(name)
        return !target.isEmpty && plain(typed) == target
    }

    /// Sorts lines read from a recipe card: a line that starts with an amount and is short ("2 cups flour",
    /// "½ tsp salt") is an ingredient; anything else is a step.
    static func sortCardLines(_ lines: [String]) -> (ingredients: [String], steps: [String]) {
        var ingredients: [String] = [], steps: [String] = []
        for line in lines {
            let plain = line.trimmed
            let words = plain.split(separator: " ").count
            let startsWithAmount = plain.range(of: #"^[0-9½⅓⅔¼¾⅛]"#, options: .regularExpression) != nil
                || plain.range(of: #"^(a |an |pinch|dash|handful)"#, options: [.regularExpression, .caseInsensitive]) != nil
            if startsWithAmount && words <= 8 && !plain.hasSuffix(".") { ingredients.append(line) } else { steps.append(line) }
        }
        return (ingredients, steps)
    }

    /// "1st", "2nd", "3rd", "4th", "11th", "22nd".
    /// "3rd" in English; a plain "3" in other languages, where the translation supplies the ordinal wording.
    static func ordinalForDisplay(_ n: Int) -> String {
        Bundle.main.preferredLocalizations.first == "en" ? ordinal(n) : String(n)
    }

    static func ordinal(_ n: Int) -> String {
        let tens = n % 100, ones = n % 10
        let suffix = (11...13).contains(tens) ? "th" : ones == 1 ? "st" : ones == 2 ? "nd" : ones == 3 ? "rd" : "th"
        return "\(n)\(suffix)"
    }

    /// "1 recipe", "12 recipes", "1 person", "4 people".
    static func count(_ n: Int, _ one: String, plural: String? = nil) -> String {
        n == 1 ? "1 \(one)" : "\(n) \(plural ?? one + "s")"
    }

    static func defaultFamilyName(for person: String) -> String {
        let parts = person.split(separator: " ").map(String.init)
        if parts.count >= 2, let last = parts.last { return String(localized: "The \(last) Family") }
        if let first = parts.first { return String(localized: "\(first)'s family") }
        return String(localized: "Your family")
    }

    // MARK: Shopping

    /// A number from an amount like "1 1/2", "½", "2-3" (the larger) or "1/3".
    static func quantity(_ amount: String) -> Double? {
        let glyphs: [Character: Double] = ["½": 0.5, "⅓": 1.0 / 3, "⅔": 2.0 / 3, "¼": 0.25, "¾": 0.75, "⅛": 0.125]
        var total = 0.0, found = false
        let cleaned = amount.replacingOccurrences(of: "–", with: "-")
        let piece = cleaned.split(separator: "-").last.map(String.init) ?? cleaned
        for token in piece.split(separator: " ") {
            var t = String(token)
            if let last = t.last, let g = glyphs[last] {
                total += g; found = true; t.removeLast()
            }
            if t.isEmpty { continue }
            if t.contains("/") {
                let parts = t.split(separator: "/").compactMap { Double($0) }
                if parts.count == 2, parts[1] != 0 { total += parts[0] / parts[1]; found = true }
            } else if let n = Double(t) {
                total += n; found = true
            }
        }
        return found ? total : nil
    }

    /// Writes a quantity the way a cook would: 1½, ⅓, 2.
    static func format(_ value: Double) -> String {
        let whole = Int(value)
        let rest = value - Double(whole)
        let glyphs: [(Double, String)] = [(0.125, "⅛"), (0.25, "¼"), (1.0 / 3, "⅓"), (0.5, "½"), (2.0 / 3, "⅔"), (0.75, "¾")]
        if rest < 0.04 { return "\(whole)" }
        if rest > 0.96 { return "\(whole + 1)" }
        if let g = glyphs.first(where: { abs($0.0 - rest) < 0.04 }) { return (whole > 0 ? "\(whole)" : "") + g.1 }
        return String(format: "%.1f", value)
    }

    private static let unitNames: [String: String] = [
        "cup": "cup", "cups": "cup", "c": "cup", "tbsp": "tbsp", "tablespoon": "tbsp", "tablespoons": "tbsp", "tbs": "tbsp",
        "tsp": "tsp", "teaspoon": "tsp", "teaspoons": "tsp", "oz": "oz", "ounce": "oz", "ounces": "oz", "lb": "lb",
        "lbs": "lb", "pound": "lb", "pounds": "lb", "g": "g", "gram": "g", "grams": "g", "kg": "kg", "ml": "ml", "l": "l",
        "can": "can", "cans": "can", "clove": "clove", "cloves": "clove", "stick": "stick", "sticks": "stick",
        "slice": "slice", "slices": "slice", "pinch": "pinch", "dash": "dash", "jar": "jar", "package": "package", "bunch": "bunch",
    ]

    /// One shopping line read from an ingredient: how much, in what unit, of what.
    struct Ingredient: Equatable {
        var quantity: Double?
        var unit: String
        var name: String
        var key: String { name + "|" + unit }
    }

    static func parseIngredient(_ line: String) -> Ingredient {
        let parts = splitAmount(line)
        var amountTokens = parts.amount.split(separator: " ").map(String.init)
        var unit = ""
        if let last = amountTokens.last, let u = unitNames[last.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))] {
            unit = u
            amountTokens.removeLast()
        }
        let name = (parts.item.split(separator: ",").first.map(String.init) ?? parts.item)
            .replacingOccurrences(of: #"\(.*?\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
        return Ingredient(quantity: quantity(amountTokens.joined(separator: " ")), unit: unit, name: name)
    }

    /// Adds ingredient lines into a list, merging the same item in the same unit. Different units stay separate lines.
    static func merge(_ lines: [String], into existing: [Ingredient] = []) -> [Ingredient] {
        var result = existing
        for line in lines {
            let next = parseIngredient(line)
            guard !next.name.isEmpty else { continue }
            if let i = result.firstIndex(where: { $0.key == next.key }) {
                if let a = result[i].quantity, let b = next.quantity { result[i].quantity = a + b }
                else if result[i].quantity == nil { result[i].quantity = next.quantity }
            } else {
                result.append(next)
            }
        }
        return result
    }

    static func describe(_ item: Ingredient) -> String {
        var amount = item.quantity.map(format) ?? ""
        if !item.unit.isEmpty { amount += (amount.isEmpty ? "" : " ") + item.unit }
        return amount.isEmpty ? item.name : amount + " " + item.name
    }

    // MARK: Search and servings

    /// Whether a recipe matches a search: its name, cook, ingredients or steps, ignoring accents and case.
    static func matches(_ recipe: Recipe, steps: [Step], query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        guard !q.isEmpty else { return true }
        let text = ([recipe.title, recipe.cookName, recipe.story] + recipe.ingredients
                    + steps.filter { $0.recipeID == recipe.id }.map(\.text))
            .joined(separator: " ")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        return q.split(separator: " ").allSatisfy { text.contains($0) }
    }

    /// An ingredient line with its amount multiplied ("1 1/2 cups flour" at 2× is "3 cups flour").
    /// Shows spoon measures the short way after an amount: "2 Tablespoons", "2 table-spoon", "2 T" and "2 tbs" all read
    /// "2 tbsp"; "1 teaspoon", "1 tea spoon" and "1 t" read "1 tsp". Display only; the cook's own text isn't changed.
    static func tidyUnits(_ line: String) -> String {
        let amount = #"([0-9½⅓⅔¼¾⅛](?:[0-9½⅓⅔¼¾⅛/.\-–]|\s(?=[0-9½⅓⅔¼¾⅛]))*)\s*"#
        var out = line
        let rules: [(String, NSString.CompareOptions, String)] = [
            (amount + #"(?:table[\s-]?spoons?|tbsps?\.?|tbls?\.?|tbs\.?)(?![a-z])"#, [.regularExpression, .caseInsensitive], "$1 tbsp"),
            (amount + #"T(?![A-Za-z])"#, [.regularExpression], "$1 tbsp"),
            (amount + #"(?:tea[\s-]?spoons?|tsps?\.?)(?![a-z])"#, [.regularExpression, .caseInsensitive], "$1 tsp"),
            (amount + #"t(?![A-Za-z])"#, [.regularExpression], "$1 tsp"),
        ]
        for (pattern, options, template) in rules {
            out = out.replacingOccurrences(of: pattern, with: template, options: options)
        }
        return out
    }

    static func scaled(_ line: String, by factor: Double) -> String {
        let line = tidyUnits(line)
        guard factor != 1 else { return line }
        let parts = splitAmount(line)
        var tokens = parts.amount.split(separator: " ").map(String.init)
        var unit: [String] = []
        while let last = tokens.last, quantity(last) == nil { unit.insert(last, at: 0); tokens.removeLast() }
        guard let q = quantity(tokens.joined(separator: " ")) else { return line }
        return ([format(q * factor)] + unit + [parts.item]).joined(separator: " ")
    }

    /// Steps of one recipe in order.
    static func steps(_ steps: [Step], recipeID: String) -> [Step] {
        steps.filter { $0.recipeID == recipeID }.sorted { $0.position < $1.position }
    }

    // MARK: Copies across families (1.1 story 5)

    /// One recipe in one family, with its steps' text, for finding copies.
    struct CopyEntry {
        let family: String
        let recipe: Recipe
        let steps: [String]
    }

    private static func norm(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    /// The ID every copy of a recipe shares: the first recipe's own ID.
    static func copyKey(_ recipe: Recipe) -> String { recipe.copyOf ?? recipe.id }

    /// Same title, ingredients and steps. The story isn't compared: a copy's story starts with where it came from.
    static func sameText(_ a: CopyEntry, _ b: CopyEntry) -> Bool {
        norm(a.recipe.title) == norm(b.recipe.title)
            && a.recipe.ingredients.map(norm) == b.recipe.ingredients.map(norm)
            && a.steps.map(norm) == b.steps.map(norm)
    }

    /// Copies of each other in different families: linked by a copy, or (copies made before links) the same title
    /// and steps added by the same person.
    static func related(_ a: CopyEntry, _ b: CopyEntry) -> Bool {
        guard a.family != b.family else { return false }
        if copyKey(a.recipe) == copyKey(b.recipe) { return true }
        return a.recipe.copyOf == nil && b.recipe.copyOf == nil && !a.recipe.cookID.isEmpty
            && a.recipe.cookID == b.recipe.cookID && sameText(a, b)
    }

    /// Groups copies that still read the same, at most one per family. Each group lists indexes, oldest recipe first.
    static func copyGroups(_ entries: [CopyEntry]) -> [[Int]] {
        var parent = Array(entries.indices)
        func root(_ i: Int) -> Int { var i = i; while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }; return i }
        var families: [Int: Set<String>] = Dictionary(uniqueKeysWithValues: entries.indices.map { ($0, [entries[$0].family]) })
        // Only recipes with the same title can be copies that read the same, so compare within a title.
        let byTitle = Dictionary(grouping: entries.indices, by: { norm(entries[$0].recipe.title) })
        for indexes in byTitle.values where indexes.count > 1 {
            for (n, i) in indexes.enumerated() {
                for j in indexes[(n + 1)...] {
                    let (ri, rj) = (root(i), root(j))
                    guard ri != rj, related(entries[i], entries[j]), sameText(entries[i], entries[j]),
                          families[ri]!.isDisjoint(with: families[rj]!) else { continue }
                    parent[rj] = ri
                    families[ri]!.formUnion(families[rj]!)
                }
            }
        }
        let groups = Dictionary(grouping: entries.indices, by: root).values
        return groups.map { $0.sorted { (entries[$0].recipe.created, $0) < (entries[$1].recipe.created, $1) } }
            .sorted { $0[0] < $1[0] }
    }

    /// Linked copies that no longer read the same: for each one changed more recently, the copy it was changed from.
    static func changedFrom(_ entries: [CopyEntry]) -> [Int: Int] {
        var result: [Int: Int] = [:]
        let linked = Dictionary(grouping: entries.indices, by: { copyKey(entries[$0].recipe) })
        for indexes in linked.values where indexes.count > 1 {
            for i in indexes {
                let others = indexes.filter { $0 != i && entries[$0].family != entries[i].family && !sameText(entries[i], entries[$0]) }
                guard let older = others.filter({ (entries[$0].recipe.updated ?? .distantPast) < (entries[i].recipe.updated ?? .distantPast) })
                        .min(by: { (entries[$0].recipe.updated ?? .distantPast) < (entries[$1].recipe.updated ?? .distantPast) })
                else { continue }
                result[i] = older
            }
        }
        return result
    }

    /// A copy's story begins with where it came from ("From Oma's Kitchen."). Splits that line from the rest.
    static func splitOrigin(_ story: String) -> (origin: String?, rest: String) {
        let parts = story.components(separatedBy: "\n\n")
        if let first = parts.first, first.hasPrefix("From "), first.hasSuffix("."), !first.contains("\n") {
            return (first, parts.dropFirst().joined(separator: "\n\n"))
        }
        return (nil, story)
    }
}
