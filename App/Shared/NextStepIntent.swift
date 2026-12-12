import AppIntents
import Foundation

extension Notification.Name {
    /// Cook along moves on one step (from the lock screen's Next step button).
    static let zusammenCookNext = Notification.Name("zusammenCookNext")
}

/// The lock screen's "Next step" button, for messy hands. It runs in the app, which moves cook along on one step.
/// It sends nothing anywhere.
struct NextCookingStepIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Next step"
    static let description = IntentDescription("Moves the recipe you're cooking to its next step.")

    init() {}

    func perform() async throws -> some IntentResult {
        await MainActor.run { NotificationCenter.default.post(name: .zusammenCookNext, object: nil) }
        return .result()
    }
}
