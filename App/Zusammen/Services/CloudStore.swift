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

    /// A family this person belongs to: one they started (their private iCloud) or one they joined (shared).
    struct FamilyRef: Identifiable, Hashable {
        let zoneID: CKRecordZone.ID
        let isOwner: Bool
        var name: String
        var id: String { (isOwner ? "own|" : "joined|") + zoneID.zoneName + "|" + zoneID.ownerName }
    }

    @Published var phase: Phase = .loading

    // MARK: All families (1.1)

    /// A recipe with the family it lives in, for the All families view.
    struct FamilyRecipe: Identifiable, Hashable {
        let family: FamilyRef
        let recipe: Recipe
        let videos: Int
        /// The same recipe, reading the same, in this person's other families (each keeps its own questions).
        var others: [FamilyRecipe] = []
        /// A linked copy that now reads differently, changed after the one in this family: that copy's family.
        var changedFrom: FamilyRef? = nil
        /// This recipe in every family it's in, this family first.
        var everywhere: [FamilyRecipe] { [self] + others }
        var id: String { family.id + "/" + recipe.id }
        static func == (a: FamilyRecipe, b: FamilyRecipe) -> Bool { a.id == b.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    /// Something waiting for this person in any family, for For you on the All families view.
    struct FamilyNote: Identifiable {
        let family: FamilyRef
        let recipe: Recipe
        let title: String
        let detail: String
        let date: Date
        var id: String { family.id + "/" + recipe.id + "/" + title }
    }

    /// Home shows every family's recipes together (only when there are two or more families). Kept on this iPhone.
    @Published var showAll = UserDefaults.standard.bool(forKey: "showAllFamilies") {
        didSet { UserDefaults.standard.set(showAll, forKey: "showAllFamilies") }
    }
    var allOn: Bool { showAll && families.count > 1 }
    /// Every family's recipes, one entry per family: what a family chip on home shows.
    @Published private(set) var allRecipes: [FamilyRecipe] = []
    /// The same, with copies that read the same shown once: what "All" shows.
    @Published private(set) var allCards: [FamilyRecipe] = []
    @Published private(set) var allNotes: [FamilyNote] = []
    @Published private(set) var gathering = false

    /// Reads every family this person is in, one after another, then goes back to the family that was open.
    /// Nothing is shared or copied: it only shows together what each family already shows this person.
    private var lastGathered: Date?

    /// Reading every family takes a round trip per family, so coming back to home re-reads at most once a minute.
    /// Pulling down to refresh always re-reads.
    func gatherAll(force: Bool = false) async {
        guard families.count > 1, !gathering else { return }
        if !force, let lastGathered, Date().timeIntervalSince(lastGathered) < 60, !allRecipes.isEmpty { return }
        lastGathered = Date()
        if SampleFamily.isOn { gatherSample(); return }
        gathering = true
        defer { gathering = false }
        let original = families.first { $0.id == currentFamilyID } ?? families[0]
        gatheringFrom = original.id
        defer { gatheringFrom = nil }
        var gathered: [FamilyRecipe] = []
        var entries: [Rules.CopyEntry] = []
        var notes: [FamilyNote] = []
        for family in families {
            if family.id != currentFamilyID {
                select(family)
                if !showSnapshot(for: family.id) { recipes = []; steps = []; clips = []; people = []; cache = [:] }
                try? await refresh()
            }
            for recipe in recipes {
                let videos = clips(for: recipe.id).filter { !$0.isMade && $0.video != nil }.count
                gathered.append(FamilyRecipe(family: family, recipe: recipe, videos: videos))
                entries.append(Rules.CopyEntry(family: family.id, recipe: recipe, steps: Rules.steps(steps, recipeID: recipe.id).map(\.text)))
            }
            notes += Self.notes(for: family, recipes: recipes, steps: steps, clips: clips, me: myID)
        }
        if currentFamilyID != original.id {
            select(original)
            _ = showSnapshot(for: original.id)
            try? await refresh()
        }
        publishAll(gathered, entries: entries, notes: notes)
    }

    /// Shows what was gathered: each family's recipes, and the same with copies that read the same shown once.
    private func publishAll(_ gathered: [FamilyRecipe], entries: [Rules.CopyEntry], notes: [FamilyNote]) {
        gatheredItems = gathered
        gatheredEntries = entries
        gatheredNotes = notes
        let changed = Rules.changedFrom(entries)
        var cards: [FamilyRecipe] = []
        for group in Rules.copyGroups(entries) {
            var card = gathered[group[0]]
            card.others = group.dropFirst().map { gathered[$0] }
            if group.count == 1, let from = changed[group[0]] { card.changedFrom = gathered[from].family }
            cards.append(card)
        }
        allRecipes = gathered.sorted { $0.recipe.created > $1.recipe.created }
        allCards = cards.sorted { $0.recipe.created > $1.recipe.created }
        allNotes = notes.sorted { $0.date > $1.date }
    }

    /// What was last gathered, kept so one family's changes can be shown without reading every family again.
    private var gatheredItems: [FamilyRecipe] = []
    private var gatheredEntries: [Rules.CopyEntry] = []
    private var gatheredNotes: [FamilyNote] = []

    /// Puts the open family's latest recipes into All families straight away, from what's already on this iPhone.
    /// Adding, editing or deleting shows at once instead of after the next full read of every family.
    private func patchAllForCurrentFamily() {
        guard allOn, !gathering, !gatheredItems.isEmpty, let family = families.first(where: { $0.id == currentFamilyID }) else { return }
        var items: [FamilyRecipe] = []
        var entries: [Rules.CopyEntry] = []
        for (item, entry) in zip(gatheredItems, gatheredEntries) where item.family.id != family.id {
            items.append(item)
            entries.append(entry)
        }
        for recipe in recipes {
            items.append(FamilyRecipe(family: family, recipe: recipe,
                                      videos: clips(for: recipe.id).filter { !$0.isMade && $0.video != nil }.count))
            entries.append(Rules.CopyEntry(family: family.id, recipe: recipe, steps: Rules.steps(steps, recipeID: recipe.id).map(\.text)))
        }
        let notes = gatheredNotes.filter { $0.family.id != family.id }
            + Self.notes(for: family, recipes: recipes, steps: steps, clips: clips, me: myID)
        publishAll(items, entries: entries, notes: notes)
    }

    /// A copy just made in another family: shown in All families at once, before that family is read again.
    private func showCopy(_ recipe: Recipe, steps: [String], in family: FamilyRef) {
        guard !gatheredItems.isEmpty else { return }
        publishAll(gatheredItems + [FamilyRecipe(family: family, recipe: recipe, videos: 0)],
                   entries: gatheredEntries + [Rules.CopyEntry(family: family.id, recipe: recipe, steps: steps)],
                   notes: gatheredNotes)
    }

    /// The other families' copies of a recipe, if All families has found any: copies that still read the same.
    func otherCopies(of recipeID: String) -> [FamilyRecipe] {
        guard families.count > 1,
              let card = allCards.first(where: { $0.everywhere.contains { $0.recipe.id == recipeID && $0.family.id == currentFamilyID } })
        else { return [] }
        return card.everywhere.filter { $0.family.id != currentFamilyID }
    }

    /// This recipe in every family it's in, for the chips on a recipe opened from All families.
    func everywhere(_ recipeID: String, family: String) -> [FamilyRecipe] {
        allCards.first { $0.everywhere.contains { $0.recipe.id == recipeID && $0.family.id == family } }?.everywhere ?? []
    }

    /// The made-up sample family, without iCloud (simulator walkthroughs and screenshots).
    private func gatherSample() {
        let original = currentFamilyID
        var gathered: [FamilyRecipe] = []
        var entries: [Rules.CopyEntry] = []
        var notes: [FamilyNote] = []
        for family in families {
            currentFamilyID = family.id
            loadSample()
            for recipe in recipes {
                gathered.append(FamilyRecipe(family: family, recipe: recipe,
                                             videos: clips(for: recipe.id).filter { !$0.isMade }.count))
                entries.append(Rules.CopyEntry(family: family.id, recipe: recipe, steps: Rules.steps(steps, recipeID: recipe.id).map(\.text)))
            }
            notes += Self.notes(for: family, recipes: recipes, steps: steps, clips: clips, me: myID)
        }
        currentFamilyID = original
        loadSample()
        publishAll(gathered, entries: entries, notes: notes)
    }

    /// Questions waiting for me, and answers to my questions, in one family.
    private static func notes(for family: FamilyRef, recipes: [Recipe], steps: [Step], clips: [Clip], me: String) -> [FamilyNote] {
        var notes: [FamilyNote] = []
        for step in Rules.waitingSteps(recipes: recipes, steps: steps, clips: clips, myID: me) {
            guard let recipe = recipes.first(where: { $0.id == step.recipeID }) else { continue }
            let last = Rules.volley(clips, stepID: step.id).last
            notes.append(FamilyNote(family: family, recipe: recipe,
                                    title: String(localized: "\(last?.authorName ?? String(localized: "Someone")) asked about step \(step.position)"),
                                    detail: recipe.title, date: last?.created ?? recipe.created))
        }
        for recipe in recipes where recipe.cookID != me {
            for step in steps where step.recipeID == recipe.id {
                guard Rules.canThank(clips, stepID: step.id, cookID: recipe.cookID, myID: me),
                      let answer = Rules.volley(clips, stepID: step.id).last else { continue }
                notes.append(FamilyNote(family: family, recipe: recipe,
                                        title: String(localized: "\(recipe.cookName) answered your question"),
                                        detail: String(localized: "\(recipe.title), step \(step.position)"), date: answer.created))
            }
        }
        return notes
    }
    @Published var families: [FamilyRef] = []
    @Published var currentFamilyID = ""
    @Published var familyName = ""
    @Published var isOwner = false
    @Published var recipes: [Recipe] = []
    @Published var steps: [Step] = []
    @Published var clips: [Clip] = [] {
        didSet { clipsByRecipe = Dictionary(grouping: clips, by: \.recipeID).mapValues { $0.sorted { $0.created > $1.created } } }
    }
    /// Clips grouped by recipe, newest first. Made once when clips change, so each recipe card doesn't search them all.
    private(set) var clipsByRecipe: [String: [Clip]] = [:]

    func clips(for recipeID: String) -> [Clip] { clipsByRecipe[recipeID] ?? [] }
    @Published var cooking: [CookSession] = []
    /// "I made it" photos and videos, newest first. Kept apart from step questions and answers.
    @Published var made: [Clip] = []
    private var memberChecked: Set<String> = []
    /// The people in the current family who have joined and set a name.
    @Published var people: [Person] = []
    struct Person: Identifiable, Hashable, Codable {
        let id: String
        let name: String
        var isFounder = false
        /// When they joined (their Member record was made), for "Lena joined".
        var joined: Date? = nil
    }
    /// Recipe and people counts for each family, from the last time it was open, so the switcher can show them.
    @Published private(set) var stats: [String: [Int]] =
        UserDefaults.standard.dictionary(forKey: "familyStats") as? [String: [Int]] ?? [:]
    /// True once this family's shared shopping list works in iCloud (after the schema update).
    var sharedListReady = false
    @Published var myID = ""
    @Published var displayName: String = UserDefaults.standard.string(forKey: "displayName") ?? "" {
        didSet { UserDefaults.standard.set(displayName, forKey: "displayName") }
    }

    /// The last records read from iCloud, so edits change the existing record instead of making a new one.
    private var cache: [String: CKRecord] = [:]
    private var zoneID: CKRecordZone.ID?
    private var database: CKDatabase?
    private let mediaFolder: URL

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        mediaFolder = caches.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.createDirectory(at: mediaFolder, withIntermediateDirectories: true)
    }

    // MARK: Snapshot (works with poor or no signal)

    private struct Snapshot: Codable {
        var familyName: String
        var isOwner: Bool
        var recipes: [Recipe]
        var steps: [Step]
        var clips: [Clip]
        var people: [Person]?
    }

    @Published var isOffline = false

    private func snapshotFile(_ familyID: String) -> URL {
        let safe = familyID.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
        return mediaFolder.appendingPathComponent("snapshot-" + safe + ".json")
    }

    private func saveSnapshot() {
        guard !currentFamilyID.isEmpty else { return }
        let snap = Snapshot(familyName: familyName, isOwner: isOwner, recipes: recipes, steps: steps, clips: clips, people: people)
        let file = snapshotFile(currentFamilyID)
        Task.detached(priority: .utility) {
            if let data = try? JSONEncoder().encode(snap) { try? data.write(to: file, options: .atomic) }
        }
    }

    /// Shows the last copy straight away, before iCloud answers.
    private func showSnapshot(for familyID: String? = nil) -> Bool {
        guard let id = familyID ?? UserDefaults.standard.string(forKey: "currentFamily"),
              let data = try? Data(contentsOf: snapshotFile(id)),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return false }
        currentFamilyID = id
        // Who I am, from last time, so my own recipes are still mine with no signal. iCloud's answer replaces it.
        if myID.isEmpty { myID = UserDefaults.standard.string(forKey: "myID") ?? "" }
        familyName = snap.familyName
        isOwner = snap.isOwner
        recipes = snap.recipes.filter { !BlockList.shared.ids.contains($0.cookID) }
        steps = snap.steps
        clips = snap.clips.filter { !BlockList.shared.ids.contains($0.authorID) }
        people = snap.people ?? []
        // The family's own list too, so it isn't empty in a shop with no signal.
        ShoppingList.shared.use(family: id)
        phase = .ready
        return true
    }

    // MARK: Loading

    /// The load that's running, so anything that needs iCloud waits for it instead of starting another.
    private var loading: Task<Void, Never>?

    func load(preferring preferred: String? = nil) async {
        let task = Task { await performLoad(preferring: preferred) }
        loading = task
        await task.value
        if loading == task { loading = nil }
    }

    /// The open family's place in iCloud. Opening with no signal shows the last copy without reaching iCloud, so this
    /// connects first when that hasn't happened yet. It throws rather than letting a save quietly go nowhere.
    private func connected() async throws -> (db: CKDatabase, zoneID: CKRecordZone.ID) {
        if let database, let zoneID { return (database, zoneID) }
        let family = currentFamilyID, me = myID
        if let loading { await loading.value } else { await load() }
        // Never save into a different family from the one the person was looking at.
        guard let database, let zoneID, currentFamilyID == family else { throw CKError(.networkUnavailable) }
        // Someone else is signed in to iCloud now: what was started as the person before isn't theirs to finish.
        guard me.isEmpty || me == myID else { throw CKError(.notAuthenticated) }
        return (database, zoneID)
    }

    /// The family the person has open, even while All families is reading the others.
    var openFamilyID: String { gatheringFrom ?? currentFamilyID }
    private var gatheringFrom: String?

    /// Shown when the family someone was writing for is no longer the open one, instead of saving into another.
    struct FamilyChanged: LocalizedError {
        var errorDescription: String? {
            String(localized: "This isn't in the family that's open now, so nothing was sent. Go back to it, then try again.")
        }
    }

    /// The iCloud record to change, read again if only part of the family has loaded. Throws rather than letting an
    /// edit quietly go nowhere. Nil only in the made-up sample family.
    private func record(_ id: String) async throws -> CKRecord? {
        if SampleFamily.isOn { return nil }
        if let found = cache[id] { return found }
        _ = try await connected()
        if cache[id] == nil { try await refresh() }
        guard let found = cache[id] else { throw CKError(.unknownItem) }
        return found
    }

    private func performLoad(preferring preferred: String?) async {
        if SampleFamily.isOn { loadSample(); return }
        guard !Self.isRunningTests else { return }
        let showingCopy = preferred == nil && phase != .ready && showSnapshot()
        do {
            let status = try await container.accountStatus()
            guard status == .available else {
                // iCloud can't tell right now, often for lack of signal: keep the last copy on screen.
                if status == .couldNotDetermine, showingCopy || phase == .ready {
                    isOffline = true
                    return
                }
                phase = .noAccount(Self.accountMessage(status))
                return
            }
            myID = try await container.userRecordID().recordName
            UserDefaults.standard.set(myID, forKey: "myID")
            MemberPhotos.shared.myID = myID
            let privateDB = container.privateCloudDatabase, sharedDB = container.sharedCloudDatabase
            async let ownZones = privateDB.allRecordZones()
            async let joinedZones = sharedDB.allRecordZones()
            let zones = try await ownZones.filter { $0.zoneID.zoneName.hasPrefix("Family-") }.map { ($0.zoneID, true) }
                + (try await joinedZones).map { ($0.zoneID, false) }
            // Look up every family's name at once rather than one after another.
            let found: [FamilyRef] = await withTaskGroup(of: (Int, FamilyRef).self) { group in
                for (index, (zoneID, own)) in zones.enumerated() {
                    group.addTask {
                        let name = await self.name(of: zoneID, in: own ? privateDB : sharedDB)
                        return (index, FamilyRef(zoneID: zoneID, isOwner: own, name: name))
                    }
                }
                var results: [(Int, FamilyRef)] = []
                for await result in group { results.append(result) }
                return results.sorted { $0.0 < $1.0 }.map(\.1)
            }
            families = found
            // In two or more families, the one shopping list starts out shared with the family you started
            // (else the open one). Changeable on the list itself.
            if found.count > 1, ShoppingList.shared.sharedWith == nil {
                let wantedID = preferred ?? UserDefaults.standard.string(forKey: "currentFamily")
                let home = found.first(where: \.isOwner) ?? found.first { $0.id == wantedID } ?? found[0]
                ShoppingList.shared.setSharedWith(home.id)
            }
            guard !found.isEmpty else {
                phase = .needsFamily
                return
            }
            let wanted = preferred ?? UserDefaults.standard.string(forKey: "currentFamily")
            let pick = found.first { $0.id == wanted } ?? found[0]
            let moved = !currentFamilyID.isEmpty && currentFamilyID != pick.id
            select(pick)
            // The family on screen is gone: never leave its recipes showing as if they were this one's.
            if moved, !showSnapshot(for: pick.id) { recipes = []; steps = []; clips = []; made = []; people = []; cache = [:] }
            try await refresh()
            phase = .ready
            isOffline = false
            await subscribeToChanges()
            await Notifier.seedIfNeeded(store: self)
        } catch {
            if showingCopy || phase == .ready {
                isOffline = true
            } else {
                phase = .failed(Self.friendly(error))
            }
        }
    }

    private func select(_ family: FamilyRef) {
        zoneID = family.zoneID
        database = family.isOwner ? container.privateCloudDatabase : container.sharedCloudDatabase
        isOwner = family.isOwner
        familyName = family.name
        currentFamilyID = family.id
        UserDefaults.standard.set(family.id, forKey: "currentFamily")
        ShoppingList.shared.use(family: family.id)
    }

    /// Moves to another family this person belongs to.
    func switchTo(_ family: FamilyRef) async {
        if SampleFamily.isOn { currentFamilyID = family.id; loadSample(); return }
        select(family)
        // Show the last copy of that family straight away; iCloud's answer replaces it a moment later.
        if !showSnapshot(for: family.id) { recipes = []; steps = []; clips = []; cache = [:] }
        do { try await refresh() } catch {
            if recipes.isEmpty { phase = .failed(Self.friendly(error)) } else { isOffline = true }
        }
    }

    /// The family's name, from its Family record, else the share's title.
    private func name(of zone: CKRecordZone.ID, in db: CKDatabase) async -> String {
        if let record = try? await db.record(for: CKRecord.ID(recordName: "family", zoneID: zone)),
           let name = record["name"] as? String, !name.isEmpty { return name }
        if let share = try? await db.record(for: CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone)) as? CKShare {
            if let title = share[CKShare.SystemFieldKey.title] as? String, !title.isEmpty { return title }
            if let parts = share.owner.userIdentity.nameComponents {
                let owner = PersonNameComponentsFormatter.localizedString(from: parts, style: .default)
                if !owner.isEmpty, share.owner.userIdentity.userRecordID?.recordName != myID {
                    return Rules.defaultFamilyName(for: owner)
                }
            }
        }
        return ""
    }

    /// What to call the family when it has no name yet: "The DeNoyer Family", from the person's last name.
    var familyTitle: String {
        if !isOwner, let nickname = nicknames[currentFamilyID], !nickname.trimmed.isEmpty { return nickname }
        if !familyName.trimmed.isEmpty { return familyName }
        return isOwner ? Rules.defaultFamilyName(for: displayName) : "A family you joined"
    }

    /// What to show for a family in the switcher.
    func title(of family: FamilyRef) -> String {
        if !family.isOwner, let nickname = nicknames[family.id], !nickname.trimmed.isEmpty { return nickname }
        if !family.name.trimmed.isEmpty { return family.name }
        return family.isOwner ? Rules.defaultFamilyName(for: displayName) : "A family you joined"
    }

    /// What this person calls a family they joined. Kept only on this iPhone; the family's own name is the founder's.
    @Published private(set) var nicknames: [String: String] =
        UserDefaults.standard.dictionary(forKey: "familyNicknames") as? [String: String] ?? [:]

    func setNickname(_ name: String) {
        nicknames[currentFamilyID] = name.trimmed.isEmpty ? nil : name.trimmed
        UserDefaults.standard.set(nicknames, forKey: "familyNicknames")
    }

    /// What each family's zone held at the last read, and iCloud's bookmark for it, so later reads fetch only changes.
    private var zoneTokens: [String: CKServerChangeToken] = [:]
    private var zoneRecords: [String: [String: CKRecord]] = [:]

    /// Reads what changed in the family's zone since last time (everything, the first time), then shows the result.
    /// Photos and videos that didn't change are not downloaded again.
    func refresh() async throws {
        if SampleFamily.isOn { return }
        guard let db = database, let zoneID else {
            // Only the last copy is showing: connect, which also reads what's new.
            guard phase == .ready else { return }
            _ = try await connected()
            if isOffline { throw CKError(.networkUnavailable) }
            return
        }
        let key = currentFamilyID
        var token = zoneTokens[key]
        var records = zoneRecords[key] ?? [:]
        do {
            var more = true
            while more {
                let result = try await db.recordZoneChanges(inZoneWith: zoneID, since: token)
                for (_, outcome) in result.modificationResultsByID {
                    if case .success(let modification) = outcome {
                        records[modification.record.recordID.recordName] = modification.record
                    }
                }
                for deletion in result.deletions { records[deletion.recordID.recordName] = nil }
                token = result.changeToken
                more = result.moreComing
            }
        } catch let error as CKError where error.code == .changeTokenExpired && token != nil {
            zoneTokens[key] = nil
            zoneRecords[key] = nil
            return try await refresh()
        }
        // The family may have changed while this was loading; only show it if it's still the one on screen.
        zoneTokens[key] = token
        zoneRecords[key] = records
        guard key == currentFamilyID else { return }
        apply(Array(records.values))
        patchAllForCurrentFamily()
        if !gathering { try? await refreshShopping() }
    }

    private func apply(_ records: [CKRecord]) {
        var newRecipes: [Recipe] = []
        var newSteps: [Step] = []
        var newClips: [Clip] = []
        var newSessions: [CookSession] = []
        var newShopping: [ShoppingList.Item] = []
        var newPeople: [Person] = []
        var founderID = isOwner ? myID : ""
        var accepted = 1
        cache = Dictionary(records.map { ($0.recordID.recordName, $0) }, uniquingKeysWith: { a, _ in a })
        for record in records {
            let id = record.recordID.recordName
            switch record.recordType {
            case "Family":
                if let name = record["name"] as? String, !name.isEmpty { update(\.familyName, name) }
            case "cloudkit.share":
                if familyName.isEmpty, let title = record[CKShare.SystemFieldKey.title] as? String { update(\.familyName, title) }
                if let share = record as? CKShare {
                    founderID = share.owner.userIdentity.userRecordID?.recordName ?? founderID
                    if founderID == CKCurrentUserDefaultName { founderID = myID }
                    accepted = 1 + share.participants.filter { $0.role != .owner && $0.acceptanceStatus == .accepted }.count
                }
            case "Member":
                let userID = record["userID"] as? String ?? ""
                let photo = keepAsset(record["photo"] as? CKAsset, name: id + "-" + (record.modificationDate?.timeIntervalSince1970.description ?? "") + ".jpg")
                MemberPhotos.shared.set(userID: userID, name: record["name"] as? String ?? "", photo: photo)
                if let name = record["name"] as? String, !name.trimmed.isEmpty, !BlockList.shared.ids.contains(userID) {
                    newPeople.append(Person(id: userID, name: name, joined: record.creationDate))
                }
            case "Recipe":
                newRecipes.append(Recipe(
                    id: id,
                    title: record["title"] as? String ?? String(localized: "Untitled"),
                    story: record["story"] as? String ?? "",
                    ingredients: Rules.lines(from: record["ingredients"] as? String ?? ""),
                    cookName: record["cookName"] as? String ?? String(localized: "Someone"),
                    cookID: record["cookID"] as? String ?? "",
                    cardPhoto: keepAsset(record["card"] as? CKAsset, name: id + "-card.jpg"),
                    created: record.creationDate ?? .distantPast,
                    questionsOff: (record["questionsOff"] as? Int64 ?? 0) != 0,
                    sourceURL: record["sourceURL"] as? String ?? "",
                    adaptedFrom: record["adaptedFrom"] as? String ?? "",
                    dishPhoto: keepAsset(record["dishPhoto"] as? CKAsset, name: id + "-dish-" + stamp(record) + ".jpg"),
                    cardPages: (record["cardPages"] as? [CKAsset] ?? []).enumerated().compactMap { i, asset in
                        keepAsset(asset, name: id + "-page\(i)-" + stamp(record) + ".jpg")
                    },
                    copyOf: (record["copyOf"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                    updated: record.modificationDate))
            case "Step":
                guard let recipe = record["recipe"] as? CKRecord.Reference else { continue }
                newSteps.append(Step(
                    id: id,
                    recipeID: recipe.recordID.recordName,
                    position: (record["position"] as? Int64).map(Int.init) ?? 0,
                    text: record["text"] as? String ?? ""))
            case "Clip":
                guard let recipe = record["recipe"] as? CKRecord.Reference else { continue }
                let step = record["step"] as? CKRecord.Reference
                if step == nil && !id.hasPrefix("made-") { continue }
                newClips.append(Clip(
                    id: id,
                    recipeID: recipe.recordID.recordName,
                    stepID: step?.recordID.recordName ?? "",
                    authorName: record["authorName"] as? String ?? String(localized: "Someone"),
                    authorID: record["authorID"] as? String ?? "",
                    caption: record["caption"] as? String ?? "",
                    video: keepAsset(record["video"] as? CKAsset, name: id + (id.hasPrefix("made-photo-") ? ".jpg" : ".mp4")),
                    created: record.creationDate ?? Date(),
                    pinned: (record["pinned"] as? Int64 ?? 0) != 0,
                    hidden: (record["hidden"] as? Int64 ?? 0) != 0,
                    transcript: record["transcript"] as? String ?? ""))
            case "ShoppingItem":
                newShopping.append(ShoppingList.Item(
                    id: id,
                    quantity: record["quantity"] as? Double,
                    unit: record["unit"] as? String ?? "",
                    name: record["name"] as? String ?? "",
                    checked: (record["checked"] as? Int64 ?? 0) != 0,
                    manual: false,
                    recipes: (record["recipes"] as? String ?? "").split(separator: "|").map(String.init).filter { !$0.isEmpty }))
            case "CookSession":
                guard let recipe = record["recipe"] as? CKRecord.Reference else { continue }
                newSessions.append(CookSession(
                    id: id,
                    recipeID: recipe.recordID.recordName,
                    cookID: record["cookID"] as? String ?? "",
                    cookName: record["cookName"] as? String ?? String(localized: "Someone"),
                    step: (record["step"] as? Int64).map(Int.init) ?? 1,
                    done: (record["done"] as? Int64 ?? 0) != 0,
                    updated: record.modificationDate ?? .distantPast))
            default:
                continue
            }
        }
        let blocked = BlockList.shared.ids
        // Records arrive in no set order. Put them in a fixed order and only replace what actually changed:
        // replacing an unchanged list still redraws every screen that shows the family.
        let before = (recipes, steps, clips, people)
        update(\.recipes, newRecipes.filter { !blocked.contains($0.cookID) }.sorted { $0.id < $1.id })
        update(\.steps, newSteps.sorted { $0.id < $1.id })
        // "I made it" photos and videos live with the recipe's last step but aren't questions or answers about it.
        update(\.clips, newClips.filter { !blocked.contains($0.authorID) && !$0.isMade }.sorted { $0.id < $1.id })
        update(\.made, newClips.filter { !blocked.contains($0.authorID) && $0.isMade }.sorted { ($0.created, $0.id) > ($1.created, $1.id) })
        update(\.cooking, newSessions.filter { $0.isActive && !blocked.contains($0.cookID) }.sorted { $0.id < $1.id })
        // Everyone shows in People and on faces even before they add a photo: create my Member record if it's missing.
        if !myID.isEmpty, !displayName.trimmed.isEmpty, !newPeople.contains(where: { $0.id == myID }),
           !memberChecked.contains(currentFamilyID), let database, let zoneID {
            memberChecked.insert(currentFamilyID)
            let member = CKRecord(recordType: "Member", recordID: CKRecord.ID(recordName: "member-" + myID, zoneID: zoneID))
            member["userID"] = myID as CKRecordValue
            member["name"] = displayName as CKRecordValue
            newPeople.append(Person(id: myID, name: displayName))
            Task { _ = try? await database.modifyRecords(saving: [member], deleting: [], savePolicy: .changedKeys) }
        }
        update(\.people, newPeople.map { Person(id: $0.id, name: $0.name, isFounder: $0.id == founderID, joined: $0.joined) }
            .sorted { ($0.isFounder ? 0 : 1, $0.name, $0.id) < ($1.isFounder ? 0 : 1, $1.name, $1.id) })
        let counts = [recipes.count, max(accepted, people.count)]
        if stats[currentFamilyID] != counts {
            stats[currentFamilyID] = counts
            UserDefaults.standard.set(stats, forKey: "familyStats")
        }
        if !newShopping.isEmpty { sharedListReady = true }
        ShoppingList.shared.cloudItems(newShopping, shared: sharedListReady, family: currentFamilyID)
        // Nothing new: no need to rewrite the copy kept for the next launch.
        if before != (recipes, steps, clips, people) { saveSnapshot() }
    }

    /// Sets a published value only when it differs, so unchanged data doesn't redraw the screens watching it.
    private func update<T: Equatable>(_ key: ReferenceWritableKeyPath<CloudStore, T>, _ value: T) {
        if self[keyPath: key] != value { self[keyPath: key] = value }
    }

    /// CloudKit's downloaded files can be cleared at any time, so keep a copy in the app's caches.
    private func stamp(_ record: CKRecord) -> String {
        String(Int(record.modificationDate?.timeIntervalSince1970 ?? 0))
    }

    /// Files already copied, so each refresh doesn't ask the disk again for every photo and video.
    private var keptFiles: Set<String> = []

    /// Removes a kept file that's being replaced, and any smaller copy of it held in memory.
    private func forgetKept(_ name: String) {
        keptFiles.remove(name)
        try? FileManager.default.removeItem(at: mediaFolder.appendingPathComponent(name))
        PictureCache.shared.clear()
    }

    private func keepAsset(_ asset: CKAsset?, name: String) -> URL? {
        let target = mediaFolder.appendingPathComponent(name)
        if keptFiles.contains(name) { return target }
        if FileManager.default.fileExists(atPath: target.path) { keptFiles.insert(name); return target }
        guard let source = asset?.fileURL else { return nil }
        do {
            try FileManager.default.copyItem(at: source, to: target)
            keptFiles.insert(name)
            return target
        } catch {
            return source
        }
    }

    // MARK: Family

    func startFamily(named name: String) async throws {
        if SampleFamily.isOn { startSampleFamily(named: name); return }
        let db = container.privateCloudDatabase
        let zone = CKRecordZone(zoneName: "Family-" + UUID().uuidString)
        _ = try await db.save(zone)
        let family = CKRecord(recordType: "Family", recordID: CKRecord.ID(recordName: "family", zoneID: zone.zoneID))
        family["name"] = name as CKRecordValue
        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldKey.title] = name as CKRecordValue
        share.publicPermission = .none
        do {
            // Two saves, so a refusal says which part failed.
            let saved = try await db.modifyRecords(saving: [family], deleting: [])
            try Self.check(saved.saveResults)
            let shared = try await db.modifyRecords(saving: [share], deleting: [])
            try Self.check(shared.saveResults)
        } catch {
            // Don't leave an empty, unnamed family behind.
            _ = try? await db.deleteRecordZone(withID: zone.zoneID)
            throw error
        }
        await load(preferring: FamilyRef(zoneID: zone.zoneID, isOwner: true, name: name).id)
    }

    /// The zone-wide share, used to invite people and to see or leave the family.
    func familyShare() async throws -> CKShare? {
        guard let db = database, let zoneID else { return nil }
        let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
        do {
            return try await db.record(for: id) as? CKShare
        } catch let error as CKError where error.code == .unknownItem && isOwner {
            // Families started before invites worked (December 2026) have no invite yet: make it now, private as always.
            let share = CKShare(recordZoneID: zoneID)
            share[CKShare.SystemFieldKey.title] = familyTitle as CKRecordValue
            share.publicPermission = .none
            let result = try await db.modifyRecords(saving: [share], deleting: [])
            try Self.check(result.saveResults)
            return try await db.record(for: id) as? CKShare
        }
    }

    /// The family being joined, while the invite is accepted, for "Joining The Hale Family…".
    @Published var joining: String?
    /// Set after joining, so home can welcome the person and ask their name.
    @Published var justJoined = false
    /// An invite that failed while another family is open: shown on home rather than replacing the app.
    @Published var joinProblem: String?
    /// Why a recipe that already left the screen couldn't be deleted, shown on home.
    @Published var deleteProblem: String?

    func accept(_ metadata: CKShare.Metadata) async {
        let before = Set(families.map(\.id))
        joining = metadata.share[CKShare.SystemFieldKey.title] as? String ?? String(localized: "your family")
        defer { joining = nil }
        do {
            _ = try await container.accept(metadata)
        } catch {
            let message = String(localized: "That invite couldn't be opened. ") + Self.friendly(error)
            if before.isEmpty { phase = .failed(message) } else { joinProblem = message }
            return
        }
        await load()
        if let joined = families.first(where: { !before.contains($0.id) }) {
            await switchTo(joined)
            justJoined = true
        }
    }

    /// An invite link pasted on the welcome screen: looks it up, then joins as if it had been tapped.
    func accept(link: URL) async {
        do {
            let metadata = try await container.shareMetadata(for: link)
            await accept(metadata)
        } catch {
            joinProblem = String(localized: "That doesn't look like a Zusammen invite. Ask for the link again.")
        }
    }

    // MARK: Writing

    @discardableResult
    func addRecipe(title: String, story: String, ingredients: [String], steps stepTexts: [String], card: Data?,
                   sourceURL: String = "", adaptedFrom: String = "", family: String? = nil) async throws -> String? {
        if SampleFamily.isOn { return addSampleRecipe(title: title, story: story, ingredients: ingredients, steps: stepTexts) }
        let (db, zoneID) = try await connected()
        guard family == nil || family == currentFamilyID else { throw FamilyChanged() }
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
        try Self.check(try await db.modifyRecords(saving: records, deleting: []).saveResults)
        // Newer fields go in a second save, so adding a recipe still works on an iCloud schema that lacks them.
        if !sourceURL.isEmpty || !adaptedFrom.isEmpty {
            if !sourceURL.isEmpty { recipe["sourceURL"] = sourceURL as CKRecordValue }
            if !adaptedFrom.isEmpty { recipe["adaptedFrom"] = adaptedFrom as CKRecordValue }
            _ = try? await db.modifyRecords(saving: [recipe], deleting: [], savePolicy: .changedKeys)
        }
        // Saved: a failed read now must not look like a failed save, or trying again would add it twice.
        try? await refresh()
        return recipeID.recordName
    }

    /// How far a video upload has got (0 to 1), for "Sending… 40%". Nil when nothing is uploading.
    /// Kept in its own object so only the "Sending…" label redraws as a video uploads, not every screen.
    let upload = UploadMeter()
    var uploadProgress: Double? {
        get { upload.progress }
        set { upload.progress = newValue }
    }

    /// Saves one record with a video, reporting progress as it uploads.
    private func saveShowingProgress(_ record: CKRecord, in db: CKDatabase) async throws {
        uploadProgress = 0
        defer { uploadProgress = nil }
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            let operation = CKModifyRecordsOperation(recordsToSave: [record], recordIDsToDelete: nil)
            operation.qualityOfService = .userInitiated
            operation.perRecordProgressBlock = { _, progress in
                // Whole percents only: fewer redraws of the label.
                let rounded = (progress * 100).rounded() / 100
                Task { @MainActor in if self.uploadProgress != rounded { self.uploadProgress = rounded } }
            }
            var recordError: Error?
            operation.perRecordSaveBlock = { _, result in
                if case .failure(let error) = result { recordError = error }
            }
            operation.modifyRecordsResultBlock = { result in
                switch result {
                case .success:
                    if let recordError { done.resume(throwing: recordError) } else { done.resume() }
                case .failure(let error): done.resume(throwing: error)
                }
            }
            db.add(operation)
        }
    }

    /// A one-line thank-you on a step: a Clip with a "thanks-" record name and no video, so it needs no new iCloud fields.
    func sayThanks(recipeID: String, stepID: String) async throws {
        try await addClip(recipeID: recipeID, stepID: stepID, video: nil, caption: "", prefix: "thanks-")
    }

    @discardableResult
    func addClip(recipeID: String, stepID: String, video: URL?, caption: String, prefix: String = "clip-") async throws -> String? {
        if SampleFamily.isOn { return nil }
        let (db, zoneID) = try await connected()
        guard recipes.contains(where: { $0.id == recipeID }) else { throw FamilyChanged() }
        let clip = CKRecord(recordType: "Clip", recordID: CKRecord.ID(recordName: prefix + UUID().uuidString, zoneID: zoneID))
        clip["recipe"] = CKRecord.Reference(recordID: CKRecord.ID(recordName: recipeID, zoneID: zoneID), action: .deleteSelf)
        clip["step"] = CKRecord.Reference(recordID: CKRecord.ID(recordName: stepID, zoneID: zoneID), action: .deleteSelf)
        clip["authorName"] = displayName as CKRecordValue
        clip["authorID"] = myID as CKRecordValue
        clip["caption"] = caption as CKRecordValue
        if let video {
            clip["video"] = CKAsset(fileURL: video)
            try await saveShowingProgress(clip, in: db)
        } else {
            try Self.check(try await db.modifyRecords(saving: [clip], deleting: []).saveResults)
        }
        try? await refresh()   // saved already; see addRecipe
        return clip.recordID.recordName
    }

    /// Posts an "I made it" photo or video on the recipe, or the cook's video answer to one. It's a Clip with a
    /// "made-" record name and no step, so it needs no new iCloud fields. The family sees it, as with
    /// questions; the screens say so before sending.
    func postMade(recipe: Recipe, photo: Data? = nil, video: URL? = nil, caption: String, answering: Clip? = nil) async throws {
        if SampleFamily.isOn { return }
        let (db, zoneID) = try await connected()
        guard recipes.contains(where: { $0.id == recipe.id }) else { throw FamilyChanged() }
        let kind = answering != nil ? "answer" : (photo != nil ? "photo" : "video")
        let record = CKRecord(recordType: "Clip", recordID: CKRecord.ID(recordName: "made-\(kind)-" + UUID().uuidString, zoneID: zoneID))
        record["recipe"] = CKRecord.Reference(recordID: CKRecord.ID(recordName: recipe.id, zoneID: zoneID), action: .deleteSelf)
        // No step link on purpose: editing the steps later must never delete the family's photos.
        record["authorName"] = displayName as CKRecordValue
        record["authorID"] = myID as CKRecordValue
        record["caption"] = (answering.map { "For \($0.authorName)" + (caption.isEmpty ? "" : ": " + caption) } ?? caption) as CKRecordValue
        if let photo {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try photo.write(to: file)
            record["video"] = CKAsset(fileURL: file)
        } else if let video {
            record["video"] = CKAsset(fileURL: video)
        }
        try Self.check(try await db.modifyRecords(saving: [record], deleting: []).saveResults)
        try? await refresh()   // saved already; see addRecipe
    }

    /// Only the cook can delete a recipe; its steps and videos go with it.
    func deleteRecipe(_ recipe: Recipe) async throws {
        guard !SampleFamily.isOn, recipe.cookID == myID else { return }
        let (db, zoneID) = try await connected()
        let ids = [recipe.id]
            + steps.filter { $0.recipeID == recipe.id }.map(\.id)
            + clips.filter { $0.recipeID == recipe.id }.map(\.id)
            + made.filter { $0.recipeID == recipe.id }.map(\.id)
        // Gone from the screen at once; iCloud catches up. If iCloud refuses, the refresh brings it back.
        recipes.removeAll { $0.id == recipe.id }
        patchAllForCurrentFamily()
        do {
            _ = try await db.modifyRecords(saving: [], deleting: ids.map { CKRecord.ID(recordName: $0, zoneID: zoneID) })
        } catch {
            try? await refresh()
            throw error
        }
        try await refresh()
    }

    // MARK: Editing

    private func save(_ records: [CKRecord], deleting ids: [String] = []) async throws {
        if SampleFamily.isOn { return }
        let (db, zoneID) = try await connected()
        let result = try await db.modifyRecords(saving: records,
                                                deleting: ids.map { CKRecord.ID(recordName: $0, zoneID: zoneID) },
                                                savePolicy: .changedKeys)
        try Self.check(result.saveResults)
        try await refresh()
    }

    /// iCloud can refuse one record in a batch without failing the call; this turns that into an error.
    static func check(_ results: [CKRecord.ID: Result<CKRecord, Error>]) throws {
        for (_, outcome) in results {
            if case .failure(let error) = outcome { throw error }
        }
    }

    private func db(for family: FamilyRef) -> CKDatabase {
        family.isOwner ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    private func allRecords(in zone: CKRecordZone.ID, db: CKDatabase) async throws -> [CKRecord] {
        var token: CKServerChangeToken?
        var records: [CKRecord] = []
        var more = true
        while more {
            let result = try await db.recordZoneChanges(inZoneWith: zone, since: token)
            for (_, outcome) in result.modificationResultsByID {
                if case .success(let modification) = outcome { records.append(modification.record) }
            }
            token = result.changeToken
            more = result.moreComing
        }
        return records
    }

    /// Changes what the family calls me, on everything I've shared, in every family I'm in.
    func rename(me newName: String) async throws {
        displayName = newName
        var firstError: Error?
        for family in families {
            let database = db(for: family)
            guard let all = try? await allRecords(in: family.zoneID, db: database) else { continue }
            let mine = all.compactMap { record -> CKRecord? in
                switch record.recordType {
                case "Recipe" where record["cookID"] as? String == myID:
                    record["cookName"] = newName as CKRecordValue
                case "Clip" where record["authorID"] as? String == myID:
                    record["authorName"] = newName as CKRecordValue
                case "Member" where record["userID"] as? String == myID:
                    record["name"] = newName as CKRecordValue
                default:
                    return nil
                }
                return record
            }
            if !mine.isEmpty {
                do {
                    let result = try await database.modifyRecords(saving: mine, deleting: [], savePolicy: .changedKeys)
                    try Self.check(result.saveResults)
                } catch {
                    if firstError == nil { firstError = error }
                }
            }
        }
        try? await refresh()
        if let firstError { throw firstError }
    }

    /// Sets or removes my profile picture in every family I'm in. Kept on this iPhone too, so it shows right away.
    func setMyPhoto(_ jpeg: Data?) async throws {
        MemberPhotos.shared.setMine(jpeg)
        var file: URL?
        if let jpeg {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try jpeg.write(to: url)
            file = url
        }
        for family in families {
            let database = db(for: family)
            let id = CKRecord.ID(recordName: "member-" + myID, zoneID: family.zoneID)
            let record = (try? await database.record(for: id)) ?? CKRecord(recordType: "Member", recordID: id)
            record["userID"] = myID as CKRecordValue
            record["name"] = displayName as CKRecordValue
            record["photo"] = file.map { CKAsset(fileURL: $0) }
            do {
                _ = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys)
            } catch let error as CKError where error.code == .unknownItem || error.code == .invalidArguments || error.code == .serverRejectedRequest {
                throw PhotoNotReady()
            }
        }
        try await refresh()
    }

    struct PhotoNotReady: LocalizedError {
        var errorDescription: String? {
            String(localized: "Your picture is saved on this iPhone. Your family will see it after the next iCloud update to Zusammen.")
        }
    }

    /// Only the person who started the family can rename it. Creates the family's name record if it's missing.
    func renameFamily(_ name: String) async throws {
        guard isOwner, let db = database, let zoneID else { return }
        let id = CKRecord.ID(recordName: "family", zoneID: zoneID)
        var existing = cache["family"]
        if existing == nil { existing = try? await db.record(for: id) }
        let family = existing ?? CKRecord(recordType: "Family", recordID: id)
        family["name"] = name as CKRecordValue
        var records = [family]
        if let share = try await familyShare() {
            share[CKShare.SystemFieldKey.title] = name as CKRecordValue
            records.append(share)
        }
        try await save(records)
        familyName = name
        if let i = families.firstIndex(where: { $0.id == currentFamilyID }) { families[i].name = name }
    }

    /// Only the cook edits a recipe's text. Removing a step also removes its videos.
    func updateRecipe(_ recipe: Recipe, title: String, story: String, ingredients: [String], steps stepTexts: [String],
                      card: Data?, removeCard: Bool) async throws {
        guard recipe.cookID == myID, let record = try await self.record(recipe.id), let zoneID else { return }
        record["title"] = title as CKRecordValue
        record["story"] = story as CKRecordValue
        record["ingredients"] = ingredients.joined(separator: "\n") as CKRecordValue
        if let card {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try card.write(to: file)
            record["card"] = CKAsset(fileURL: file)
            forgetKept(recipe.id + "-card.jpg")
        } else if removeCard {
            record["card"] = nil
            forgetKept(recipe.id + "-card.jpg")
        }
        var records = [record]
        let existing = Rules.steps(steps, recipeID: recipe.id)
        let matches = Rules.matchSteps(existing: existing.map(\.text), new: stepTexts)
        for (index, text) in stepTexts.enumerated() {
            if let match = matches[index], let stepRecord = cache[existing[match].id] {
                stepRecord["text"] = text as CKRecordValue
                stepRecord["position"] = Int64(index + 1) as CKRecordValue
                records.append(stepRecord)
            } else {
                let step = CKRecord(recordType: "Step", recordID: CKRecord.ID(recordName: "step-" + UUID().uuidString, zoneID: zoneID))
                step["recipe"] = CKRecord.Reference(recordID: record.recordID, action: .deleteSelf)
                step["position"] = Int64(index + 1) as CKRecordValue
                step["text"] = text as CKRecordValue
                records.append(step)
            }
        }
        let kept = Set(matches.compactMap { $0 })
        let removed = existing.indices.filter { !kept.contains($0) }.map { existing[$0].id }
        let removedClips = clips.filter { removed.contains($0.stepID) }.map(\.id)
        try await save(records, deleting: removed + removedClips)
    }

    /// "Make my version": a copy under my name that remembers whose recipe it came from.
    func makeMyVersion(of recipe: Recipe) async throws {
        let origin = String(localized: "Adapted from \(recipe.cookName)'s \(recipe.title).")
        try await addRecipe(title: String(localized: "\(recipe.title) (\(displayName)'s version)"),
                            story: recipe.story.isEmpty ? origin : origin + "\n\n" + recipe.story,
                            ingredients: recipe.ingredients,
                            steps: Rules.steps(steps, recipeID: recipe.id).map(\.text),
                            card: nil, adaptedFrom: recipe.id)
    }

    func updateCaption(_ clip: Clip, to caption: String) async throws {
        guard clip.authorID == myID, let record = try await self.record(clip.id) else { return }
        record["caption"] = caption as CKRecordValue
        try await save([record])
    }

    func deleteClip(_ clip: Clip) async throws {
        guard clip.authorID == myID else { return }
        try await save([], deleting: [clip.id])
    }

    // MARK: Newer features (fields added in the December 2026 schema update)

    /// These need the newer iCloud fields. On an older schema they fail with this plain message.
    struct NeedsUpdate: LocalizedError {
        var errorDescription: String? {
            String(localized: "This needs the next iCloud update to Zusammen. Everything else keeps working.")
        }
    }

    private func saveNewer(_ records: [CKRecord]) async throws {
        do {
            try await save(records)
        } catch let error as CKError where error.code == .invalidArguments || error.code == .serverRejectedRequest || error.code == .unknownItem {
            throw NeedsUpdate()
        }
    }

    /// The cook pins one answer as "Watch this first" on a step (and unpins any other).
    func pin(_ clip: Clip, recipe: Recipe) async throws {
        guard recipe.cookID == myID, try await self.record(clip.id) != nil else { return }
        var records: [CKRecord] = []
        for other in clips where other.stepID == clip.stepID {
            guard let r = cache[other.id] else { continue }
            let value: Int64 = other.id == clip.id && !clip.pinned ? 1 : 0
            if (r["pinned"] as? Int64 ?? 0) != value { r["pinned"] = value as CKRecordValue; records.append(r) }
        }
        if !records.isEmpty { try await saveNewer(records) }
    }

    /// The cook hides a question or clip from the step; its author still sees it.
    func setHidden(_ clip: Clip, hidden: Bool, recipe: Recipe) async throws {
        guard recipe.cookID == myID || asker(ofStep: clip.stepID, recipe: recipe) == myID, let r = try await self.record(clip.id) else { return }
        r["hidden"] = (hidden ? 1 : 0) as Int64 as CKRecordValue
        try await saveNewer([r])
    }

    /// The person who started a step's volley (its first clip from someone other than the cook).
    func asker(ofStep stepID: String, recipe: Recipe) -> String? {
        Rules.volley(clips, stepID: stepID).first { $0.authorID != recipe.cookID }?.authorID
    }

    func setQuestionsOff(_ off: Bool, recipe: Recipe) async throws {
        guard recipe.cookID == myID, let r = try await self.record(recipe.id) else { return }
        r["questionsOff"] = (off ? 1 : 0) as Int64 as CKRecordValue
        try await saveNewer([r])
    }

    /// Saves what was said in a clip, transcribed on this iPhone, as its captions.
    func setTranscript(clipID: String, text: String) async {
        guard let r = cache[clipID], !text.isEmpty else { return }
        r["transcript"] = text as CKRecordValue
        try? await saveNewer([r])
    }

    /// Saves the finished-dish photo and every page of the card. Needs the December update, part two.
    func setPhotos(recipeID: String, dish: Data?, removeDish: Bool, pages: [Data]?) async throws {
        guard let r = try await self.record(recipeID) else { return }
        func asset(_ data: Data) throws -> CKAsset {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try data.write(to: file)
            return CKAsset(fileURL: file)
        }
        if let dish { r["dishPhoto"] = try asset(dish) } else if removeDish { r["dishPhoto"] = nil }
        if let pages { r["cardPages"] = try pages.map(asset) as CKRecordValue }
        try await saveNewer([r])
    }

    // MARK: Shared shopping list

    /// Saves list items to the family the list is shared with, which needn't be the family that's open.
    func saveShopping(_ items: [ShoppingList.Item], family familyID: String) async throws {
        guard !items.isEmpty else { return }
        if families.isEmpty, !SampleFamily.isOn { _ = try await connected() }
        guard let family = families.first(where: { $0.id == familyID }) else {
            if SampleFamily.isOn { return }
            // Not sent: the list keeps these as unsent and tries again.
            throw CKError(.networkUnavailable)
        }
        let zoneID = family.zoneID
        let known = familyID == currentFamilyID ? cache : (zoneRecords[familyID] ?? [:])
        let records: [CKRecord] = items.map { item in
            let id = CKRecord.ID(recordName: item.id.hasPrefix("shop-") ? item.id : "shop-" + item.id, zoneID: zoneID)
            let r = known[id.recordName] ?? CKRecord(recordType: "ShoppingItem", recordID: id)
            r["name"] = item.name as CKRecordValue
            r["unit"] = item.unit as CKRecordValue
            r["quantity"] = item.quantity.map { $0 as CKRecordValue }
            r["checked"] = Int64(item.checked ? 1 : 0) as CKRecordValue
            r["recipes"] = item.recipes.joined(separator: "|") as CKRecordValue
            r["addedByName"] = displayName as CKRecordValue
            return r
        }
        if familyID == currentFamilyID {
            try await saveNewer(records)
            sharedListReady = true
        } else {
            let result = try await db(for: family).modifyRecords(saving: records, deleting: [], savePolicy: .changedKeys)
            try Self.check(result.saveResults)
        }
    }

    func deleteShopping(_ ids: [String], family familyID: String) async throws {
        let names = ids.map { $0.hasPrefix("shop-") ? $0 : "shop-" + $0 }
        if familyID == currentFamilyID { try await save([], deleting: names); return }
        guard let family = families.first(where: { $0.id == familyID }) else { return }
        _ = try await db(for: family).modifyRecords(saving: [], deleting: names.map { CKRecord.ID(recordName: $0, zoneID: family.zoneID) })
    }

    /// When the list is shared with a family other than the open one, reads that family's list items too.
    func refreshShopping() async throws {
        guard let familyID = ShoppingList.shared.cloudFamily, familyID != currentFamilyID,
              let family = families.first(where: { $0.id == familyID }) else { return }
        let db = db(for: family)
        var token = zoneTokens[familyID]
        var records = zoneRecords[familyID] ?? [:]
        var more = true
        while more {
            let result = try await db.recordZoneChanges(inZoneWith: family.zoneID, since: token)
            for (_, outcome) in result.modificationResultsByID {
                if case .success(let modification) = outcome { records[modification.record.recordID.recordName] = modification.record }
            }
            for deletion in result.deletions { records[deletion.recordID.recordName] = nil }
            token = result.changeToken
            more = result.moreComing
        }
        zoneTokens[familyID] = token
        zoneRecords[familyID] = records
        let items = records.values.filter { $0.recordType == "ShoppingItem" }.map { record in
            ShoppingList.Item(id: record.recordID.recordName, quantity: record["quantity"] as? Double,
                              unit: record["unit"] as? String ?? "", name: record["name"] as? String ?? "",
                              checked: (record["checked"] as? Int64 ?? 0) != 0, manual: false,
                              recipes: (record["recipes"] as? String ?? "").split(separator: "|").map(String.init).filter { !$0.isEmpty })
        }
        ShoppingList.shared.cloudItems(items, shared: true, family: familyID)
    }

    /// The cook accepts a better wording for a step.
    func updateStepText(_ step: Step, to text: String, recipe: Recipe) async throws {
        guard recipe.cookID == myID, let r = try await self.record(step.id) else { return }
        r["text"] = text as CKRecordValue
        try await save([r])
    }

    /// Copies a recipe and its steps (not its videos) into another family I'm in.
    func copy(_ recipe: Recipe, to family: FamilyRef) async throws {
        let database = db(for: family)
        let zone = family.zoneID
        let recipeID = CKRecord.ID(recordName: "recipe-" + UUID().uuidString, zoneID: zone)
        let record = CKRecord(recordType: "Recipe", recordID: recipeID)
        // The copy is the copier's own recipe in the other family, crediting the cook: the original cook may not be
        // in that family and didn't choose to share there (data safety review, 2026-12-17).
        let origin = recipe.cookID == myID ? "From \(familyTitle)." : "From \(recipe.cookName)'s recipe in \(familyTitle)."
        record["title"] = recipe.title as CKRecordValue
        record["story"] = (recipe.story.isEmpty ? origin : origin + "\n\n" + recipe.story) as CKRecordValue
        record["ingredients"] = recipe.ingredients.joined(separator: "\n") as CKRecordValue
        record["cookName"] = displayName as CKRecordValue
        record["cookID"] = myID as CKRecordValue
        // Links the copy to the first recipe, so All families shows them once while they read the same.
        record["copyOf"] = Rules.copyKey(recipe) as CKRecordValue
        if let card = recipe.cardPhoto, FileManager.default.fileExists(atPath: card.path) {
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try? FileManager.default.copyItem(at: card, to: copy)
            record["card"] = CKAsset(fileURL: copy)
        }
        var records = [record]
        for step in Rules.steps(steps, recipeID: recipe.id) {
            let r = CKRecord(recordType: "Step", recordID: CKRecord.ID(recordName: "step-" + UUID().uuidString, zoneID: zone))
            r["recipe"] = CKRecord.Reference(recordID: recipeID, action: .deleteSelf)
            r["position"] = Int64(step.position) as CKRecordValue
            r["text"] = step.text as CKRecordValue
            records.append(r)
        }
        do {
            try Self.check(try await database.modifyRecords(saving: records, deleting: []).saveResults)
        } catch let error as CKError where record["copyOf"] != nil && (error.code == .invalidArguments || error.code == .serverRejectedRequest) {
            // iCloud's live schema doesn't have the link yet: copy without it. All families still matches it by its
            // title, steps and who added it.
            record["copyOf"] = nil
            try Self.check(try await database.modifyRecords(saving: records, deleting: []).saveResults)
        }
        var shown = Recipe(id: recipeID.recordName, title: recipe.title, story: record["story"] as? String ?? "",
                           ingredients: recipe.ingredients, cookName: displayName, cookID: myID,
                           cardPhoto: recipe.cardPhoto, created: Date())
        shown.copyOf = record["copyOf"] as? String
        shown.updated = Date()
        showCopy(shown, steps: Rules.steps(steps, recipeID: recipe.id).map(\.text), in: family)
        lastGathered = nil
    }

    /// "Change it in both": the same edit, made to this person's copy in another family. Only the person who added
    /// a copy can change it, and removing a step removes that family's videos on it, as an edit there would.
    /// Nothing else moves between families: each copy keeps its own questions, answers and videos.
    func updateCopy(_ copy: FamilyRecipe, title: String, story: String, ingredients: [String], steps stepTexts: [String],
                    card: Data?, removeCard: Bool) async throws {
        guard copy.recipe.cookID == myID, families.contains(where: { $0.id == copy.family.id }) else { return }
        let database = db(for: copy.family)
        let zone = copy.family.zoneID
        // Only the text fields: no photos or videos are downloaded for this.
        var records: [CKRecord] = []
        var token: CKServerChangeToken?
        var more = true
        while more {
            let result = try await database.recordZoneChanges(inZoneWith: zone, since: token,
                                                              desiredKeys: ["title", "story", "ingredients", "cookID", "recipe", "step", "position", "text"])
            for (_, outcome) in result.modificationResultsByID {
                if case .success(let modification) = outcome { records.append(modification.record) }
            }
            token = result.changeToken
            more = result.moreComing
        }
        guard let record = records.first(where: { $0.recordID.recordName == copy.recipe.id }),
              record["cookID"] as? String == myID else { return }
        // Each copy keeps its own "From …" line; only the rest of the story changes.
        let own = Rules.splitOrigin(record["story"] as? String ?? "").origin
        let rest = Rules.splitOrigin(story).rest
        let newStory = own.map { rest.isEmpty ? $0 : $0 + "\n\n" + rest } ?? rest
        record["title"] = title as CKRecordValue
        record["story"] = newStory as CKRecordValue
        record["ingredients"] = ingredients.joined(separator: "\n") as CKRecordValue
        if let card {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try card.write(to: file)
            record["card"] = CKAsset(fileURL: file)
            forgetKept(copy.recipe.id + "-card.jpg")
        } else if removeCard {
            record["card"] = nil
            forgetKept(copy.recipe.id + "-card.jpg")
        }
        let stepRecords = records.filter {
            $0.recordType == "Step" && ($0["recipe"] as? CKRecord.Reference)?.recordID.recordName == copy.recipe.id
        }.sorted { ($0["position"] as? Int64 ?? 0) < ($1["position"] as? Int64 ?? 0) }
        let existing = stepRecords.map { $0["text"] as? String ?? "" }
        let matches = Rules.matchSteps(existing: existing, new: stepTexts)
        var saving = [record]
        for (index, text) in stepTexts.enumerated() {
            if let match = matches[index] {
                let step = stepRecords[match]
                step["text"] = text as CKRecordValue
                step["position"] = Int64(index + 1) as CKRecordValue
                saving.append(step)
            } else {
                let step = CKRecord(recordType: "Step", recordID: CKRecord.ID(recordName: "step-" + UUID().uuidString, zoneID: zone))
                step["recipe"] = CKRecord.Reference(recordID: record.recordID, action: .deleteSelf)
                step["position"] = Int64(index + 1) as CKRecordValue
                step["text"] = text as CKRecordValue
                saving.append(step)
            }
        }
        let kept = Set(matches.compactMap { $0 })
        let removed = Set(stepRecords.indices.filter { !kept.contains($0) }.map { stepRecords[$0].recordID.recordName })
        let removedClips = records.filter {
            $0.recordType == "Clip" && removed.contains(($0["step"] as? CKRecord.Reference)?.recordID.recordName ?? "")
        }.map(\.recordID)
        let deleting = removed.map { CKRecord.ID(recordName: $0, zoneID: zone) } + removedClips
        try Self.check(try await database.modifyRecords(saving: saving, deleting: deleting, savePolicy: .changedKeys).saveResults)
        lastGathered = nil
    }

    /// Everything in every family, for working out who a notification is for.
    func everything() async throws -> [(family: FamilyRef, records: [CKRecord])] {
        var result: [(family: FamilyRef, records: [CKRecord])] = []
        for family in families {
            result.append((family, try await allRecords(in: family.zoneID, db: db(for: family))))
        }
        return result
    }

    func title(ofFamily family: FamilyRef) -> String { title(of: family) }

    // MARK: Cook along

    /// "I'm cooking this": a quiet note the family can open. Returns the session's ID.
    func startCooking(_ recipe: Recipe) async -> String? {
        guard let db = database, let zoneID else { return nil }
        let id = CKRecord.ID(recordName: "cook-" + myID + "-" + recipe.id, zoneID: zoneID)
        let record = (try? await db.record(for: id)) ?? CKRecord(recordType: "CookSession", recordID: id)
        record["recipe"] = CKRecord.Reference(recordID: CKRecord.ID(recordName: recipe.id, zoneID: zoneID), action: .deleteSelf)
        record["cookID"] = myID as CKRecordValue
        record["cookName"] = displayName as CKRecordValue
        record["step"] = Int64(1) as CKRecordValue
        record["done"] = Int64(0) as CKRecordValue
        do {
            _ = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
            return id.recordName
        } catch {
            return nil
        }
    }

    func updateCooking(sessionID: String, step: Int, done: Bool = false) async {
        guard let db = database, let zoneID else { return }
        let id = CKRecord.ID(recordName: sessionID, zoneID: zoneID)
        guard let record = try? await db.record(for: id) else { return }
        record["step"] = Int64(step) as CKRecordValue
        record["done"] = Int64(done ? 1 : 0) as CKRecordValue
        _ = try? await db.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys)
    }

    // MARK: Safety

    func block(_ userID: String, name: String) async {
        BlockList.shared.add(userID, name: name)
        try? await refresh()
    }

    /// What deleting this family would remove, for the confirmation screen.
    var currentFamilyContents: (recipes: Int, videos: Int, people: Int) {
        (recipes.count, clips.count, max(stats[currentFamilyID]?.last ?? 1, people.count))
    }

    /// Deletes a family I started, for everyone in it, or takes me out of a family I joined.
    /// Deleting the zone removes every record in it; for a joined family it removes only my copy of the share.
    func removeFamily(_ family: FamilyRef) async throws {
        _ = try await db(for: family).modifyRecordZones(saving: [], deleting: [family.zoneID])
        forget(family)
        await afterRemoving(family)
    }

    /// My own families with no recipes and nobody else in them, such as ones made before invites worked.
    func emptyFamilies() async -> [FamilyRef] {
        // The in-memory sample family never touches iCloud (the simulator build has no iCloud and would stop here).
        if SampleFamily.isOn { return [] }
        var empty: [FamilyRef] = []
        for family in families where family.isOwner {
            guard let records = try? await allRecords(in: family.zoneID, db: db(for: family)) else { continue }
            let hasRecipes = records.contains { $0.recordType == "Recipe" }
            let others = records.compactMap { $0 as? CKShare }.first?.participants.filter { $0.role != .owner }.count ?? 0
            if !hasRecipes && others == 0 { empty.append(family) }
        }
        return empty
    }

    /// Deletes the given empty families. Checks each again first, so a family that gained a recipe is kept.
    func removeEmptyFamilies(_ chosen: [FamilyRef]) async throws -> Int {
        let found = await emptyFamilies()
        let stillEmpty = Set(found.map(\.id))
        let targets = chosen.filter { $0.isOwner && stillEmpty.contains($0.id) }
        guard !targets.isEmpty else { return 0 }
        _ = try await container.privateCloudDatabase.modifyRecordZones(saving: [], deleting: targets.map(\.zoneID))
        let current = families.first { $0.id == currentFamilyID }
        for family in targets { forget(family) }
        if let current, targets.contains(current) { await afterRemoving(current) }
        return targets.count
    }

    private func forget(_ family: FamilyRef) {
        families.removeAll { $0.id == family.id }
        stats[family.id] = nil
        UserDefaults.standard.set(stats, forKey: "familyStats")
        nicknames[family.id] = nil
        UserDefaults.standard.set(nicknames, forKey: "familyNicknames")
        zoneTokens[family.id] = nil
        zoneRecords[family.id] = nil
        try? FileManager.default.removeItem(at: snapshotFile(family.id))
    }

    private func afterRemoving(_ family: FamilyRef) async {
        guard family.id == currentFamilyID else { return }
        recipes = []; steps = []; clips = []; made = []; cooking = []; people = []; cache = [:]
        if let next = families.first {
            await switchTo(next)
        } else {
            UserDefaults.standard.removeObject(forKey: "currentFamily")
            currentFamilyID = ""
            phase = .needsFamily
        }
    }

    /// Removes everything I've added in every family, leaves families I joined, and, if I choose, closes the
    /// families I started (which removes them for everyone). Returns to first run.
    func deleteEverything(closeMyFamilies: Bool) async throws {
        for family in families {
            let database = db(for: family)
            if family.isOwner && closeMyFamilies {
                _ = try await database.modifyRecordZones(saving: [], deleting: [family.zoneID])
                continue
            }
            let mine = try await allRecords(in: family.zoneID, db: database).filter { record in
                switch record.recordType {
                case "Recipe": return record["cookID"] as? String == myID
                case "Clip": return record["authorID"] as? String == myID
                case "Member": return record["userID"] as? String == myID
                case "CookSession": return record["cookID"] as? String == myID
                case "ShoppingItem": return record["addedByName"] as? String == displayName
                default: return false
                }
            }.map(\.recordID)
            if !mine.isEmpty {
                _ = try await database.modifyRecords(saving: [], deleting: mine)
            }
            if !family.isOwner {
                // Deleting a shared zone from my shared database takes me out of that family.
                _ = try await database.modifyRecordZones(saving: [], deleting: [family.zoneID])
            }
        }
        MemberPhotos.shared.setMine(nil)
        ShoppingList.shared.clearAll()
        UserDefaults.standard.removeObject(forKey: "currentFamily")
        displayName = ""
        recipes = []; steps = []; clips = []; cooking = []; cache = [:]
        await load()
    }

    // MARK: Notifications

    private func subscribeToChanges() async {
        for (db, id) in [(container.privateCloudDatabase, "family-private"), (container.sharedCloudDatabase, "family-shared")] {
            let subscription = CKDatabaseSubscription(subscriptionID: id)
            // Silent: the app works out who the change is for and words the notification itself (Notifier).
            let info = CKSubscription.NotificationInfo()
            info.shouldSendContentAvailable = true
            subscription.notificationInfo = info
            _ = try? await db.save(subscription)
        }
    }

    // MARK: Words

    static func accountMessage(_ status: CKAccountStatus) -> String {
        switch status {
        case .noAccount:
            return String(localized: "Zusammen keeps your family's recipes in iCloud. Open Settings, tap your name at the top, and sign in to iCloud, then come back.")
        case .restricted:
            return String(localized: "iCloud is restricted on this iPhone, for example by Screen Time or a work profile, so Zusammen can't open your family.")
        case .temporarilyUnavailable:
            return String(localized: "iCloud isn't ready yet. Check that you're signed in to iCloud in Settings, then try again.")
        default:
            return String(localized: "Zusammen couldn't check your iCloud account. Make sure you're online and signed in to iCloud, then try again.")
        }
    }

    /// The last problem's technical details, for Settings > Copy problem details. Never shown on screen.
    nonisolated(unsafe) static var lastProblem = ""

    static func friendly(_ error: Error) -> String {
        lastProblem = "\(Date().formatted(.iso8601)) \(String(describing: error))"
        if let ck = error as? CKError {
            switch ck.code {
            case .networkUnavailable, .networkFailure:
                return String(localized: "You seem to be offline. Try again when you have a connection.")
            case .quotaExceeded:
                return String(localized: "The family's iCloud storage is full, so new videos can't be saved yet.")
            case .notAuthenticated:
                return String(localized: "You're not signed in to iCloud.")
            case .participantMayNeedVerification:
                return String(localized: "Apple needs to confirm this invite is for you. Open the link again from Messages or Mail.")
            case .invalidArguments, .serverRejectedRequest:
                return String(localized: "iCloud couldn't save that. Try again in a moment. If it keeps happening, Settings has the details to send us.")
            default:
                return String(localized: "iCloud couldn't finish that. Try again in a moment.")
            }
        }
        return error.localizedDescription
    }
}

/// How far a video upload has got (0 to 1), or nil.
@MainActor
final class UploadMeter: ObservableObject {
    @Published var progress: Double?
}
