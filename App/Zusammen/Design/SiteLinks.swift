import Foundation

/// The app's own two web pages, opened in Safari from Settings. Nothing is sent: tapping a link is the same as typing
/// the address in Safari. `scripts/privacy_guard.py` allows these addresses in this file only.
enum SiteLinks {
    static let support = URL(string: "https://zusammen.tangomike.app")!
    static let privacy = URL(string: "https://zusammen.tangomike.app/privacy")!
}
