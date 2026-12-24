import AudioToolbox
import Foundation
import UIKit
import UserNotifications

/// One cooking timer. Several can run at once, across steps and recipes.
struct CookTimer: Codable, Identifiable, Hashable {
    var id: String
    var recipeID: String
    var stepID: String
    var minutes: Int
    /// What the timer is for, like "Step 4 · 20 min".
    var label: String
    var end: Date
}

/// Cooking timers kept on this iPhone, so they survive closing cook-along and quitting the app. Each has its own
/// notification, which sounds when it's done even if the app isn't running.
@MainActor
final class CookTimers: ObservableObject {
    static let shared = CookTimers()

    @Published private(set) var all: [CookTimer] = []
    /// The person said no to notifications: a timer can only sound while the app is open, and cooking view says so.
    @Published private(set) var notificationsOff = false
    /// Timers whose notification will make the sound; for any other, the app does.
    private var scheduled: Set<String> = []
    private let key = "cookTimers"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([CookTimer].self, from: data) {
            // Finished more than ten minutes ago: nothing left to show.
            all = saved.filter { $0.end > Date().addingTimeInterval(-600) }
        }
        all.forEach(buzzWhenDone)
        if !all.isEmpty {
            Task {
                let waiting = await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
                scheduled.formUnion(all.filter { waiting.contains("cook-timer-" + $0.id) }.map(\.id))
                notificationsOff = await Self.areNotificationsOff()
            }
        }
    }

    private static func areNotificationsOff() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    func timers(for recipeID: String) -> [CookTimer] {
        all.filter { $0.recipeID == recipeID }.sorted { $0.end < $1.end }
    }

    /// The next one still running for this recipe, for the lock screen.
    func nextEnd(for recipeID: String) -> Date? {
        timers(for: recipeID).first { $0.end > Date() }?.end
    }

    func isRunning(stepID: String, minutes: Int) -> Bool {
        all.contains { $0.stepID == stepID && $0.minutes == minutes && $0.end > Date() }
    }

    func start(recipe: Recipe, step: Step, minutes: Int) {
        let timer = CookTimer(id: UUID().uuidString, recipeID: recipe.id, stepID: step.id, minutes: minutes,
                              label: String(localized: "Step \(step.position) · \(Rules.duration(minutes))"),
                              end: Date().addingTimeInterval(TimeInterval(minutes * 60)))
        all.append(timer)
        save()
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Timer done")
        content.body = String(localized: "Step \(step.position) of \(recipe.title): \(minutes) minutes are up.")
        content.sound = .default
        content.userInfo = ["recipeID": recipe.id]
        Task { @MainActor [weak self] in
            // iOS drops a notification added before the person has answered, so the first timer waits for the answer.
            let allowed = await Notifications.allowed()
            guard let self else { return }
            self.notificationsOff = !allowed
            let left = timer.end.timeIntervalSinceNow
            guard allowed, left > 0, self.all.contains(where: { $0.id == timer.id }) else { return }
            guard (try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
                identifier: "cook-timer-" + timer.id, content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)))) != nil else { return }
            self.scheduled.insert(timer.id)
            // Stopped while it was being added.
            if !self.all.contains(where: { $0.id == timer.id }) {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["cook-timer-" + timer.id])
            }
        }
        buzzWhenDone(timer)
    }

    func stop(_ timer: CookTimer) {
        all.removeAll { $0.id == timer.id }
        save()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["cook-timer-" + timer.id])
    }

    private func save() {
        if let data = try? JSONEncoder().encode(all) { UserDefaults.standard.set(data, forKey: key) }
    }

    /// With the app open, buzz and announce too. The notification plays the sound, or the app does when they're off.
    private func buzzWhenDone(_ timer: CookTimer) {
        guard timer.end > Date() else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(timer.end.timeIntervalSinceNow))
            guard let self, self.all.contains(where: { $0.id == timer.id }) else { return }
            self.objectWillChange.send()
            guard UIApplication.shared.applicationState == .active else { return }
            let off = await Self.areNotificationsOff()
            if off || !self.scheduled.contains(timer.id) { AudioServicesPlayAlertSound(1005) }
            let buzz = UINotificationFeedbackGenerator()
            for _ in 0..<3 { buzz.notificationOccurred(.warning); try? await Task.sleep(for: .milliseconds(450)) }
            UIAccessibility.post(notification: .announcement, argument: String(localized: "\(timer.label) is done"))
        }
    }
}
