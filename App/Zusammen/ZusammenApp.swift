import CloudKit
import SwiftUI
import UIKit
import UserNotifications

@main
struct ZusammenApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = CloudStore.shared
    @AppStorage("simpleMode") private var simpleMode = false
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue
    @AppStorage("darkTone") private var darkTone = Theme.DarkTone.plum.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(darkTone)
                .environmentObject(store)
                .tint(Theme.pine)
                .preferredColorScheme(Appearance(rawValue: appearance)?.scheme)
                .dynamicTypeSize(simpleMode ? DynamicTypeSize.xxLarge ... .accessibility5 : DynamicTypeSize.xSmall ... .accessibility5)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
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
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if granted {
                await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
            }
        }
    }
}

/// The person's choice in "You and your family": follow the iPhone, or always light or dark.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: "Match iPhone"
        case .light: "Light"
        case .dark: "Dark"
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
