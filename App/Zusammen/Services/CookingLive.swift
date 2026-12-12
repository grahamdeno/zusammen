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
                                         content: .init(state: state, staleDate: nil))
    }

    static func update(_ state: CookingAttributes.ContentState) {
        guard let activity else { return }
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }

    static func end() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
