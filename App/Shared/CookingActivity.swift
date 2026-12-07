import ActivityKit
import Foundation

/// What the lock screen and Dynamic Island show while someone cooks. Only the recipe's title, the step and a timer:
/// no family content beyond what's on the cook's own screen, and nothing leaves the phone.
struct CookingAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var step: Int
        var total: Int
        var stepText: String
        var timerEnd: Date?
        var readyAt: Date
    }

    var recipeTitle: String
}
