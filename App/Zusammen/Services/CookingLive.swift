import ActivityKit
import Foundation

/// Keeps the lock screen and Dynamic Island in step with cook mode. Silently does nothing if the person
/// turned Live Activities off for Zusammen.
@MainActor
enum CookingLive {
    private static var activity: Activity<CookingAttributes>?

    static func start(title: String, state: CookingAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        end()
        activity = try? Activity.request(attributes: CookingAttributes(recipeTitle: title),
                                         content: .init(state: state, staleDate: Date().addingTimeInterval(4 * 3600)))
    }

    static func update(_ state: CookingAttributes.ContentState) {
        guard let activity else { return }
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }

    /// At launch: ends any cooking panel left on the lock screen by an app that was closed mid-cook.
    static func endStranded() {
        for stranded in Activity<CookingAttributes>.activities {
            Task { await stranded.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Ends the panel; with a date, it stays on the lock screen until then (a timer still counting down).
    static func end(keepUntil: Date? = nil) {
        guard let activity else { return }
        self.activity = nil
        if let keepUntil, keepUntil > Date() {
            Task { await activity.end(nil, dismissalPolicy: .after(keepUntil.addingTimeInterval(60))) }
        } else {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
