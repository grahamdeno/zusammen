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

    /// Steps of one recipe in order.
    static func steps(_ steps: [Step], recipeID: String) -> [Step] {
        steps.filter { $0.recipeID == recipeID }.sorted { $0.position < $1.position }
    }
}
