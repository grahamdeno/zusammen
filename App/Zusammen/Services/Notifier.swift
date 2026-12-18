import CloudKit
import Foundation
import UserNotifications

/// Words notifications for the person they're for. iCloud only says "something changed"; the app reads what's new
/// and writes, for example, "Dave asked you about step 3 of Pot Roast", only to the cook.
@MainActor
enum Notifier {
    private static let seenKey = "notifiedRecords"

    private static var seen: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: seenKey) ?? []) }
        set { UserDefaults.standard.set(Array(newValue.suffix(5000)), forKey: seenKey) }
    }

    /// On first run, everything already there counts as seen, so nobody gets a burst of old news.
    static func seedIfNeeded(store: CloudStore) async {
        guard UserDefaults.standard.stringArray(forKey: seenKey) == nil,
              let all = try? await store.everything() else { return }
        seen = Set(all.flatMap { $0.records.map(\.recordID.recordName) })
    }

    /// Called when iCloud says something changed.
    static func handleChange(store: CloudStore) async {
        guard let all = try? await store.everything() else { return }
        var known = seen
        let me = store.myID
        for (family, records) in all {
            let recipes = Dictionary(records.filter { $0.recordType == "Recipe" }.map { ($0.recordID.recordName, $0) },
                                     uniquingKeysWith: { a, _ in a })
            let steps = Dictionary(records.filter { $0.recordType == "Step" }.map { ($0.recordID.recordName, $0) },
                                   uniquingKeysWith: { a, _ in a })
            let clips = records.filter { $0.recordType == "Clip" }
            for record in records where !known.contains(record.recordID.recordName) {
                known.insert(record.recordID.recordName)
                switch record.recordType {
                case "Clip":
                    guard let author = record["authorID"] as? String, author != me,
                          let recipeRef = record["recipe"] as? CKRecord.Reference,
                          let recipe = recipes[recipeRef.recordID.recordName] else { continue }
                    let who = record["authorName"] as? String ?? String(localized: "Someone")
                    let title = recipe["title"] as? String ?? "a recipe"
                    let cook = recipe["cookID"] as? String ?? ""
                    let recipeID = recipeRef.recordID.recordName
                    // "I made it" posts have no step: tell the cook, and tell someone when the cook answers theirs.
                    if record.recordID.recordName.hasPrefix("made-") {
                        if record.recordID.recordName.hasPrefix("made-answer-") {
                            let mine = clips.contains { $0.recordID.recordName.hasPrefix("made-") && !$0.recordID.recordName.hasPrefix("made-answer-")
                                && ($0["recipe"] as? CKRecord.Reference)?.recordID.recordName == recipeID && $0["authorID"] as? String == me }
                            if mine { post(String(localized: "\(who) answered your photo"), body: title, id: record.recordID.recordName, recipeID: recipeID) }
                        } else if cook == me {
                            post(String(localized: "\(who) made your \(title)"), body: String(localized: "Tap to see it"), id: record.recordID.recordName, recipeID: recipeID)
                        }
                        continue
                    }
                    guard let stepRef = record["step"] as? CKRecord.Reference else { continue }
                    let position = (steps[stepRef.recordID.recordName]?["position"] as? Int64).map(Int.init) ?? 0
                    // A thank-you tells the cook, quietly, and is never a question.
                    if record.recordID.recordName.hasPrefix("thanks-") {
                        if cook == me { post(String(localized: "\(who) said thanks"), body: String(localized: "\(title), step \(position)"), id: record.recordID.recordName, recipeID: recipeID) }
                        continue
                    }
                    let iPostedHere = clips.contains {
                        ($0["step"] as? CKRecord.Reference)?.recordID == stepRef.recordID && $0["authorID"] as? String == me
                    }
                    if cook == me {
                        post(String(localized: "\(who) asked you about step \(position)"), body: title, id: record.recordID.recordName, recipeID: recipeID)
                    } else if iPostedHere {
                        post(String(localized: "\(who) answered you"), body: String(localized: "\(title), step \(position)"), id: record.recordID.recordName, recipeID: recipeID)
                    }
                case "Member":
                    // Only the person who started the family hears who joined.
                    guard family.isOwner, let who = record["userID"] as? String, who != me,
                          let name = record["name"] as? String, !name.trimmed.isEmpty else { continue }
                    let familyName = store.title(ofFamily: family)
                    post(String(localized: "\(name) joined \(familyName)"), body: String(localized: "They can see the family's recipes and videos now."),
                         id: record.recordID.recordName, recipeID: "")
                case "Recipe":
                    guard let cook = record["cookID"] as? String, cook != me else { continue }
                    let who = record["cookName"] as? String ?? String(localized: "Someone")
                    post("\(who) added \(record["title"] as? String ?? "a recipe")", body: store.title(ofFamily: family),
                         id: record.recordID.recordName, recipeID: record.recordID.recordName)
                default:
                    continue
                }
            }
        }
        seen = known
    }

    private static func post(_ title: String, body: String, id: String, recipeID: String) {
        let content = UNMutableNotificationContent()
        content.userInfo = ["recipeID": recipeID]
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }
}
