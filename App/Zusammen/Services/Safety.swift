import MessageUI
import SwiftUI
import UIKit

/// People this person has blocked. Their recipes, videos and questions are hidden on this iPhone, in every family.
@MainActor
final class BlockList: ObservableObject {
    static let shared = BlockList()
    private let key = "blockedPeople"
    @Published private(set) var ids: Set<String>

    private init() {
        ids = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    func add(_ id: String) {
        guard !id.isEmpty else { return }
        ids.insert(id)
        UserDefaults.standard.set(Array(ids), forKey: key)
    }

    func remove(_ id: String) {
        ids.remove(id)
        UserDefaults.standard.set(Array(ids), forKey: key)
    }
}

/// "Report": an email draft to support, with no video attached. The person reads it and decides whether to send it.
enum Report {
    /// Where reports go. Graham confirms this address before App Review.
    static let address = "support@tangomike.app"

    static func compose(what: String, by person: String, in family: String) {
        let subject = String(localized: "Zusammen report: \(what)")
        let body = """
        I'd like to report \(what) posted by \(person) in \(family).

        What's wrong (please describe):


        No video or recipe is attached unless I add it.
        """
        if MFMailComposeViewController.canSendMail() {
            let mail = MFMailComposeViewController()
            mail.setToRecipients([address])
            mail.setSubject(subject)
            mail.setMessageBody(body, isHTML: false)
            let delegate = Delegate()
            Self.delegate = delegate
            mail.mailComposeDelegate = delegate
            top()?.present(mail, animated: true)
        } else {
            var parts = URLComponents()
            parts.scheme = "mailto"
            parts.path = address
            parts.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
            if let url = parts.url { UIApplication.shared.open(url) }
        }
    }

    private static var delegate: Delegate?

    private static func top() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    final class Delegate: NSObject, MFMailComposeViewControllerDelegate {
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            controller.dismiss(animated: true)
        }
    }
}
