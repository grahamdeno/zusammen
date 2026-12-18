import CloudKit
import Foundation

/// A made-up family that lives only in memory, for the simulator walkthrough (UI tests). The simulator on GitHub
/// can't sign in to iCloud, so the walkthrough launches the app with `-sampleFamily` (a family with recipes) or
/// `-firstLaunch` (no family yet) and nothing is read from or written to iCloud. Never used in a normal launch.
/// All names and recipes here are invented.
enum SampleFamily {
    static var isOn: Bool { arguments.contains("-sampleFamily") || arguments.contains("-firstLaunch") }
    static var startsEmpty: Bool { arguments.contains("-firstLaunch") }
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }

    static let me = "sample-me"

    static func zone(_ name: String) -> CKRecordZone.ID {
        CKRecordZone.ID(zoneName: "Family-sample-" + name, ownerName: CKCurrentUserDefaultName)
    }

    static func families() -> [CloudStore.FamilyRef] {
        [CloudStore.FamilyRef(zoneID: zone("hale"), isOwner: true, name: "The Hale Family"),
         CloudStore.FamilyRef(zoneID: zone("oma"), isOwner: false, name: "Oma's Kitchen")]
    }

    static let people: [CloudStore.Person] = [
        CloudStore.Person(id: me, name: "Sam", isFounder: true),
        CloudStore.Person(id: "sample-oma", name: "Oma"),
        CloudStore.Person(id: "sample-lisa", name: "Aunt Lisa"),
        CloudStore.Person(id: "sample-ben", name: "Ben"),
    ]

    static func recipes() -> (recipes: [Recipe], steps: [Step], clips: [Clip]) {
        let now = Date()
        func recipe(_ id: String, _ title: String, by cook: String, _ cookName: String, days: Double,
                    story: String, ingredients: [String], steps: [String]) -> (Recipe, [Step]) {
            let r = Recipe(id: id, title: title, story: story, ingredients: ingredients, cookName: cookName, cookID: cook,
                           cardPhoto: nil, created: now.addingTimeInterval(-days * 86400))
            let s = steps.enumerated().map { Step(id: "\(id)-s\($0.offset + 1)", recipeID: id, position: $0.offset + 1, text: $0.element) }
            return (r, s)
        }
        let all = [
            recipe("r-cake", "Apple Cake", by: "sample-oma", "Oma", days: 1,
                   story: "Every birthday since 1971.",
                   ingredients: ["4 apples, peeled and sliced", "1 cup sugar", "2 cups flour", "3 eggs", "1 tsp cinnamon", "½ cup butter, melted"],
                   steps: ["Heat the oven to 350°F and butter a round pan.",
                           "Whisk the eggs and sugar until pale, then stir in the butter.",
                           "Fold in the flour and cinnamon, then the apples, gently.",
                           "Bake 45 minutes, until a skewer comes out clean."]),
            recipe("r-tuna", "Tuna Salad", by: me, "Sam", days: 3,
                   story: "",
                   ingredients: ["2 cans tuna, drained", "1 tbsp lemon juice", "¼ cup red onion, diced", "½ cup light mayo", "1 tbsp wasabi paste"],
                   steps: ["In a bowl combine tuna, lemon juice and red onion.",
                           "In a small bowl mix together the mayo and wasabi.",
                           "Fold the dressing into the tuna and enjoy."]),
            recipe("r-beans", "Green Bean Casserole", by: "sample-lisa", "Aunt Lisa", days: 6,
                   story: "Thanksgiving only.",
                   ingredients: ["1 lb green beans", "1 can mushroom soup", "1 cup fried onions", "½ cup milk"],
                   steps: ["Mix the beans, soup and milk in a dish.", "Top with the onions and bake 25 minutes."]),
            recipe("r-roast", "Sunday Pot Roast", by: "sample-oma", "Oma", days: 12,
                   story: "The smell of every Sunday afternoon.",
                   ingredients: ["3 lb chuck roast", "1 tbsp salt", "2 onions, quartered", "4 carrots", "1 lb small potatoes", "2 cups beef broth"],
                   steps: ["Salt the roast well and let it sit 30 minutes.",
                           "Brown it hard on every side in a heavy pot.",
                           "Add the onions, carrots, potatoes and broth.",
                           "Cover and cook at 300°F for 3 hours, until it falls apart."]),
            recipe("r-quesadilla", "Tex-Mex Quesadilla", by: me, "Sam", days: 9,
                   story: "",
                   ingredients: ["2 cups shredded Monterey Jack", "8 flour tortillas", "2 tbsp sour cream", "2 tbsp chopped cilantro", "Kosher salt"],
                   steps: ["Stir in the cilantro and sour cream. Season with kosher salt.",
                           "Fill the tortillas with the cheese and fold.",
                           "Cook each side 3 minutes until golden."]),
        ]
        var clips = [
            Clip(id: "c-q1", recipeID: "r-cake", stepID: "r-cake-s3", authorName: "Ben", authorID: "sample-ben",
                 caption: "How gently is gently?", video: nil, created: now.addingTimeInterval(-3600)),
            Clip(id: "c-q2", recipeID: "r-tuna", stepID: "r-tuna-s2", authorName: "Aunt Lisa", authorID: "sample-lisa",
                 caption: "Is the wasabi strong? Kids are coming.", video: nil, created: now.addingTimeInterval(-7200)),
        ]
        // App Store screenshots only: public sample photos and a short answer video, passed in by the screenshot run.
        // Paths on the Mac running the simulator; never set in a normal launch.
        let env = ProcessInfo.processInfo.environment
        var recipes = all.map(\.0)
        if let folder = env["SAMPLE_PHOTOS"] {
            let files = ["r-cake": "apple-cake", "r-tuna": "tuna-salad", "r-beans": "green-bean-casserole",
                         "r-quesadilla": "quesadilla", "r-roast": "pot-roast"]
            for i in recipes.indices {
                guard let name = files[recipes[i].id] else { continue }
                let url = URL(fileURLWithPath: folder).appendingPathComponent(name + ".jpg")
                if FileManager.default.fileExists(atPath: url.path) { recipes[i].dishPhoto = url }
            }
        }
        if let video = env["SAMPLE_VIDEO"], FileManager.default.fileExists(atPath: video) {
            clips.append(Clip(id: "c-a1", recipeID: "r-cake", stepID: "r-cake-s3", authorName: "Oma", authorID: "sample-oma",
                              caption: "", video: URL(fileURLWithPath: video), created: now.addingTimeInterval(-1800),
                              transcript: "Like this, see? Turn the bowl and lift from the bottom. If you stir, the apples break."))
        }
        return (recipes, all.flatMap(\.1), clips)
    }
}

extension CloudStore {
    /// Fills the store from the sample family instead of iCloud.
    func loadSample() {
        myID = SampleFamily.me
        MemberPhotos.shared.myID = myID
        if displayName.isEmpty { displayName = "Sam" }
        if SampleFamily.startsEmpty && families.isEmpty {
            phase = .needsFamily
            return
        }
        if families.isEmpty { families = SampleFamily.families() }
        let family = families.first { $0.id == currentFamilyID } ?? families[0]
        currentFamilyID = family.id
        ShoppingList.shared.use(family: family.id)
        familyName = family.name
        isOwner = family.isOwner
        let sample = SampleFamily.recipes()
        let zone = family.zoneID.zoneName
        recipes = zone.hasSuffix("hale") ? sample.recipes : zone.hasSuffix("oma") ? Array(sample.recipes.prefix(1)) : []
        steps = sample.steps
        clips = zone.hasSuffix("hale") ? sample.clips : []
        people = zone.hasSuffix("hale") || zone.hasSuffix("oma") ? SampleFamily.people : [SampleFamily.people[0]]
        for person in people { MemberPhotos.shared.set(userID: person.id, name: person.name, photo: nil) }
        phase = .ready
    }

    /// Starts a new, empty family in memory.
    func startSampleFamily(named name: String) {
        let family = CloudStore.FamilyRef(zoneID: SampleFamily.zone("new-" + UUID().uuidString), isOwner: true, name: name)
        families.append(family)
        currentFamilyID = family.id
        loadSample()
    }

    /// Adds a recipe to the sample family in memory.
    func addSampleRecipe(title: String, story: String, ingredients: [String], steps stepTexts: [String]) -> String {
        let id = "r-" + UUID().uuidString
        recipes.insert(Recipe(id: id, title: title, story: story, ingredients: ingredients, cookName: displayName,
                              cookID: myID, cardPhoto: nil, created: Date()), at: 0)
        steps += stepTexts.enumerated().map { Step(id: "\(id)-s\($0.offset + 1)", recipeID: id, position: $0.offset + 1, text: $0.element) }
        return id
    }
}
