import CloudKit
import SwiftUI
import UIKit
import UserNotifications

@main
struct ZusammenApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = CloudStore.shared
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                // Coming back to the app brings in what changed while it was away.
                .onChange(of: scenePhase) { _, now in
                    if now == .background { Visits.markLeft() }
                    guard now == .active else { return }
                    switch store.phase {
                    case .ready: Task { if (try? await store.refresh()) != nil { store.isOffline = false } }
                    case .noAccount: Task { await store.load() }
                    default: break
                    }
                }
                .tint(Theme.accent)
                .preferredColorScheme(Appearance(rawValue: appearance)?.scheme)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Task { @MainActor in CookingLive.endStranded() }
        return true
    }

    /// A kitchen timer must make noise even with the app open: show it and play its sound.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    /// Tapping a notification opens the recipe it's about.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let recipeID = response.notification.request.content.userInfo["recipeID"] as? String else { return }
        await MainActor.run { NotificationCenter.default.post(name: .zusammenOpenRecipe, object: recipeID) }
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        let store = CloudStore.shared
        if store.families.isEmpty { await store.load() }
        await Notifier.handleChange(store: store)
        do {
            try await store.refresh()
            return .newData
        } catch {
            return .failed
        }
    }
}

/// Opens family invites: the person taps the iCloud link in Messages or Mail and lands here.
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            Task { await CloudStore.shared.accept(metadata) }
        }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        Task { await CloudStore.shared.accept(cloudKitShareMetadata) }
    }
}

enum Notifications {
    /// Asked only after the person has a family, never on first launch.
    static func ask() {
        Task { await allowed() }
    }

    /// Asks if the person hasn't answered yet, waits for the answer, and says whether notifications are on.
    @discardableResult
    static func allowed() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted {
            await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
        }
        return granted
    }
}

/// The person's choice in "You and your family": follow the iPhone, or always light or dark.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: String(localized: "Match iPhone")
        case .light: String(localized: "Light")
        case .dark: String(localized: "Dark")
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// When the app was last left, so home can show what's new since then.
enum Visits {
    /// The previous visit: read once at launch, so it stays put while the app is open.
    static let previous: Date = UserDefaults.standard.object(forKey: "lastLeft") as? Date ?? .distantFuture
    static func markLeft() { UserDefaults.standard.set(Date(), forKey: "lastLeft") }
}
