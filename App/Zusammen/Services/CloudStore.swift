import CloudKit
import SwiftUI
import UIKit

/// The family's shared space in iCloud.
///
/// The person who starts a family owns a record zone in their private iCloud database and shares the whole zone with
/// the family through one CKShare. Everyone else reads and writes that zone through their shared database.
/// Nothing leaves the phone except to Apple's CloudKit (requirement R1).
@MainActor
final class CloudStore: ObservableObject {
    static let shared = CloudStore()
    static let containerID = "iCloud.com.grahamdeno.zusammen"

    enum Phase: Equatable {
        case loading
        case noAccount(String)
        case needsFamily
        case ready
        case failed(String)
    }

    /// Created on first use: building a container without the iCloud entitlement (unit tests, unsigned builds) crashes.
    private(set) lazy var container = CKContainer(identifier: CloudStore.containerID)

    /// Unit tests run inside the app; they must never touch iCloud.
    static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    @Published var phase: Phase = .loading
    @Published var familyName = ""
    @Published var isOwner = false
    @Published var recipes: [Recipe] = []
    @Published var steps: [Step] = []
    @Published var clips: [Clip] = []
    @Published var myID = ""
    @Published var displayName: String = UserDefaults.standard.string(forKey: "displayName") ?? "" {
        didSet { UserDefaults.standard.set(displayName, forKey: "displayName") }
    }

    private var zoneID: CKRecordZone.ID?
    private var database: CKDatabase?
    private let mediaFolder: URL

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        mediaFolder = caches.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.createDirectory(at: mediaFolder, withIntermediateDirectories: true)
    }

    // MARK: Loading

    func load() async {
        guard !Self.isRunningTests else { return }
        do {
            let status = try await container.accountStatus()
            guard status == .available else {
                phase = .noAccount(Self.accountMessage(status))
                return
            }
            myID = try await container.userRecordID().recordName
            let privateZones = try await container.privateCloudDatabase.allRecordZones()
            if let zone = privateZones.first(where: { $0.zoneID.zoneName.hasPrefix("Family-") }) {
                zoneID = zone.zoneID
                database = container.privateCloudDatabase
                isOwner = true
            } else if let zone = try await container.sharedCloudDatabase.allRecordZones().first {
                zoneID = zone.zoneID
                database = container.sharedCloudDatabase
                isOwner = false
            } else {
                phase = .needsFamily
                return
            }
            try await refresh()
            phase = .ready
            await subscribeToChanges()
        } catch {
            phase = .failed(Self.friendly(error))
        }
    }

    /// Reads everything in the family's zone. Families are small, so a full read is simple and safe.
    func refresh() async throws {
        guard let db = database, let zoneID else { return }
        var token: CKServerChangeToken?
        var records: [CKRecord] = []
        var more = true
        while more {
            let result = try await db.recordZoneChanges(inZoneWith: zoneID, since: token)
            for (_, outcome) in result.modificationResultsByID {
                if case .success(let modification) = outcome {
                    records.append(modification.record)
                }
            }
            token = result.changeToken
            more = result.moreComing
        }
        apply(records)
    }

    private func apply(_ records: [CKRecord]) {
        var newRecipes: [Recipe] = []
        var newSteps: [Step] = []
        var newClips: [Clip] = []
        for record in records {
            let id = record.recordID.recordName
            switch record.recordType {
            case "Family":
                familyName = record["name"] as? String ?? familyName
            case "Recipe":
                newRecipes.append(Recipe(
                    id: id,
                    title: record["title"] as? String ?? "Untitled",
                    story: record["story"] as? String ?? "",
                    ingredients: Rules.lines(from: record["ingredients"] as? String ?? ""),
                    cookName: record["cookName"] as? String ?? "Someone",
                    cookID: record["cookID"] as? String ?? "",
                    cardPhoto: keepAsset(record["card"] as? CKAsset, name: id + "-card.jpg"),
                    created: record.creationDate ?? .distantPast))
            case "Step":
                guard let recipe = record["recipe"] as? CKRecord.Reference else { continue }
                newSteps.append(Step(
                    id: id,
                    recipeID: recipe.recordID.recordName,
                    position: (record["position"] as? Int64).map(Int.init) ?? 0,
                    text: record["text"] as? String ?? ""))
            case "Clip":
                guard let recipe = record["recipe"] as? CKRecord.Reference,
                      let step = record["step"] as? CKRecord.Reference else { continue }
                newClips.append(Clip(
                    id: id,
                    recipeID: recipe.recordID.recordName,
                    stepID: step.recordID.recordName,
                    authorName: record["authorName"] as? String ?? "Someone",
                    authorID: record["authorID"] as? String ?? "",
                    caption: record["caption"] as? String ?? "",
                    video: keepAsset(record["video"] as? CKAsset, name: id + ".mp4"),
                    created: record.creationDate ?? Date()))
            default:
                continue
            }
        }
        recipes = newRecipes
        steps = newSteps
        clips = newClips
    }

    /// CloudKit's downloaded files can be cleared at any time, so keep a copy in the app's caches.
    private func keepAsset(_ asset: CKAsset?, name: String) -> URL? {
        let target = mediaFolder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: target.path) { return target }
        guard let source = asset?.fileURL else { return nil }
        do {
            try FileManager.default.copyItem(at: source, to: target)
            return target
        } catch {
            return source
        }
    }

    // MARK: Family

    func startFamily(named name: String) async throws {
        let db = container.privateCloudDatabase
        let zone = CKRecordZone(zoneName: "Family-" + UUID().uuidString)
        _ = try await db.save(zone)
        let family = CKRecord(recordType: "Family", recordID: CKRecord.ID(recordName: "family", zoneID: zone.zoneID))
        family["name"] = name as CKRecordValue
        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldKey.title] = name as CKRecordValue
        share.publicPermission = .none
        _ = try await db.modifyRecords(saving: [family, share], deleting: [])
        await load()
    }

    /// The zone-wide share, used to invite people and to see or leave the family.
    func familyShare() async throws -> CKShare? {
        guard let db = database, let zoneID else { return nil }
        let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
        return try await db.record(for: id) as? CKShare
    }

    func accept(_ metadata: CKShare.Metadata) async {
        do {
            _ = try await container.accept(metadata)
        } catch {
            phase = .failed("That invite couldn't be opened. " + Self.friendly(error))
            return
        }
        await load()
    }

    // MARK: Writing

    func addRecipe(title: String, story: String, ingredients: [String], steps stepTexts: [String], card: Data?) async throws {
        guard let db = database, let zoneID else { return }
        let recipeID = CKRecord.ID(recordName: "recipe-" + UUID().uuidString, zoneID: zoneID)
        let recipe = CKRecord(recordType: "Recipe", recordID: recipeID)
        recipe["title"] = title as CKRecordValue
        recipe["story"] = story as CKRecordValue
        recipe["ingredients"] = ingredients.joined(separator: "\n") as CKRecordValue
        recipe["cookName"] = displayName as CKRecordValue
        recipe["cookID"] = myID as CKRecordValue
        if let card {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try card.write(to: file)
            recipe["card"] = CKAsset(fileURL: file)
        }
        var records = [recipe]
        for (index, text) in stepTexts.enumerated() {
            let step = CKRecord(recordType: "Step", recordID: CKRecord.ID(recordName: "step-" + UUID().uuidString, zoneID: zoneID))
            step["recipe"] = CKRecord.Reference(recordID: recipeID, action: .deleteSelf)
            step["position"] = Int64(index + 1) as CKRecordValue
            step["text"] = text as CKRecordValue
            records.append(step)
        }
        _ = try await db.modifyRecords(saving: records, deleting: [])
        try await refresh()
    }

    func addClip(recipeID: String, stepID: String, video: URL?, caption: String) async throws {
        guard let db = database, let zoneID else { return }
        let clip = CKRecord(recordType: "Clip", recordID: CKRecord.ID(recordName: "clip-" + UUID().uuidString, zoneID: zoneID))
        clip["recipe"] = CKRecord.Reference(recordID: CKRecord.ID(recordName: recipeID, zoneID: zoneID), action: .deleteSelf)
        clip["step"] = CKRecord.Reference(recordID: CKRecord.ID(recordName: stepID, zoneID: zoneID), action: .deleteSelf)
        clip["authorName"] = displayName as CKRecordValue
        clip["authorID"] = myID as CKRecordValue
        clip["caption"] = caption as CKRecordValue
        if let video {
            clip["video"] = CKAsset(fileURL: video)
        }
        _ = try await db.modifyRecords(saving: [clip], deleting: [])
        try await refresh()
    }

    /// Only the cook can delete a recipe; its steps and videos go with it.
    func deleteRecipe(_ recipe: Recipe) async throws {
        guard let db = database, let zoneID, recipe.cookID == myID else { return }
        let ids = [recipe.id]
            + steps.filter { $0.recipeID == recipe.id }.map(\.id)
            + clips.filter { $0.recipeID == recipe.id }.map(\.id)
        _ = try await db.modifyRecords(saving: [], deleting: ids.map { CKRecord.ID(recordName: $0, zoneID: zoneID) })
        try await refresh()
    }

    // MARK: Notifications

    private func subscribeToChanges() async {
        guard let db = database else { return }
        let subscription = CKDatabaseSubscription(subscriptionID: isOwner ? "family-private" : "family-shared")
        let info = CKSubscription.NotificationInfo()
        info.alertBody = "Your family posted something new in Zusammen."
        info.soundName = "default"
        info.shouldSendContentAvailable = true
        subscription.notificationInfo = info
        _ = try? await db.save(subscription)
    }

    // MARK: Words

    static func accountMessage(_ status: CKAccountStatus) -> String {
        switch status {
        case .noAccount:
            return "Zusammen keeps your family's recipes in iCloud. Open Settings, tap your name at the top, and sign in to iCloud, then come back."
        case .restricted:
            return "iCloud is restricted on this iPhone, for example by Screen Time or a work profile, so Zusammen can't open your family."
        case .temporarilyUnavailable:
            return "iCloud isn't ready yet. Check that you're signed in to iCloud in Settings, then try again."
        default:
            return "Zusammen couldn't check your iCloud account. Make sure you're online and signed in to iCloud, then try again."
        }
    }

    static func friendly(_ error: Error) -> String {
        if let ck = error as? CKError {
            switch ck.code {
            case .networkUnavailable, .networkFailure:
                return "You seem to be offline. Try again when you have a connection."
            case .quotaExceeded:
                return "The family's iCloud storage is full, so new videos can't be saved yet."
            case .notAuthenticated:
                return "You're not signed in to iCloud."
            case .participantMayNeedVerification:
                return "Apple needs to confirm this invite is for you. Open the link again from Messages or Mail."
            default:
                return "Something went wrong with iCloud (\(ck.code.rawValue)). Try again in a moment."
            }
        }
        return error.localizedDescription
    }
}
