import Foundation
import SwiftUI

/// The shopping list and the light plan ("cooking soon"). The list is shared with the current family through iCloud
/// once the schema has the ShoppingItem type; until then it stays on this iPhone. The plan stays on this iPhone.
@MainActor
final class ShoppingList: ObservableObject {
    static let shared = ShoppingList()

    struct Item: Codable, Identifiable, Hashable {
        var id = UUID().uuidString
        var quantity: Double?
        var unit: String
        var name: String
        var checked = false
        var manual = false
        var recipes: [String] = []

        var text: String { Rules.describe(Rules.Ingredient(quantity: quantity, unit: unit, name: name)) }
    }

    struct Planned: Codable, Identifiable, Hashable {
        var id: String
        var title: String
        var when: String
    }

    @Published private(set) var items: [Item] = []
    @Published private(set) var planned: [Planned] = []

    /// One list per family, so one family's items never go to another's iCloud (data safety review, 2026-12-17).
    private var file: URL
    private var familyID = ""
    /// Items changed on this phone that iCloud hasn't confirmed yet (offline in the shop). They win over iCloud's copy
    /// and are sent again until they go through.
    private var unsent: Set<String> = []

    private init() {
        file = Self.url(for: "")
    }

    /// Which family the one shopping list is shared with (1.1). Nil: the open family's list, as in 1.0. Empty: only on
    /// this iPhone. A family's id: that family's list, whichever family is open, so ingredients from any family's
    /// recipe land on the list this person shops from (Graham, 2026-12-20). Kept on this iPhone.
    @Published private(set) var sharedWith: String? = UserDefaults.standard.string(forKey: "shoppingSharedWith")
    private var openFamily = ""

    /// The family whose iCloud holds the list, or nil when it stays on this iPhone.
    var cloudFamily: String? { sharedWith == "" ? nil : familyID }

    func setSharedWith(_ value: String?) {
        sharedWith = value
        UserDefaults.standard.set(value, forKey: "shoppingSharedWith")
        let current = openFamily
        familyID = "\u{0}"   // forces use() to reload
        use(family: current)
        Task { try? await CloudStore.shared.refreshShopping() }
    }

    private static func url(for familyID: String) -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let safe = familyID.isEmpty ? "" : "-" + String(familyID.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" })
        return support.appendingPathComponent("shopping\(safe).json")
    }

    /// Switches to a family's own list.
    func use(family open: String) {
        openFamily = open
        let id = sharedWith == "" ? "this-iphone" : (sharedWith ?? open)
        guard id != familyID else { return }
        familyID = id
        file = Self.url(for: id)
        isShared = false
        items = []; planned = []; unsent = []
        // The list from before lists were per family moves to the first family opened.
        let legacy = Self.url(for: "")
        if !FileManager.default.fileExists(atPath: file.path), FileManager.default.fileExists(atPath: legacy.path) {
            try? FileManager.default.moveItem(at: legacy, to: file)
        }
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            items = saved.items
            planned = saved.planned
            unsent = Set(saved.unsent ?? [])
        }
    }

    private struct Saved: Codable {
        var items: [Item]
        var planned: [Planned]
        var unsent: [String]?
    }

    /// Whether the list is the family's shared one.
    @Published private(set) var isShared = false

    /// The family's list from iCloud replaces the local one once it's shared.
    func cloudItems(_ cloud: [Item], shared: Bool, family: String) {
        guard shared, family == familyID, cloudFamily != nil else { return }
        if !isShared { isShared = true }
        // What this phone changed but couldn't send yet stays as this phone has it.
        let local = items.filter { unsent.contains($0.id) }
        let localIDs = Set(local.map(\.id))
        // iCloud sends items in no set order: keep the order already on screen, new items after, unchecked first.
        let position = Dictionary(items.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        let incoming = cloud.filter { !localIDs.contains($0.id) }
            .sorted { (position[$0.id] ?? Int.max, $0.id) < (position[$1.id] ?? Int.max, $1.id) }
        let merged = incoming + local
        let ordered = merged.filter { !$0.checked } + merged.filter(\.checked)
        // Unchanged: no redraw, no rewrite.
        guard ordered != items else { if !local.isEmpty { push(local) }; return }
        items = ordered
        persist()
        if !local.isEmpty { push(local) }
    }

    private func push(_ changed: [Item]) {
        // Kept on this iPhone only: nothing to send.
        guard let family = cloudFamily else { persist(); return }
        unsent.formUnion(changed.map(\.id))
        persist()
        Task {
            do {
                try await CloudStore.shared.saveShopping(changed, family: family)
                isShared = true
                unsent.subtract(changed.map(\.id))
                persist()
            } catch {
                // Offline or an older iCloud schema: kept on this phone and sent again later.
            }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(Saved(items: items, planned: planned, unsent: Array(unsent))) {
            try? data.write(to: file, options: .atomic)
        }
    }

    func isPlanned(_ recipe: Recipe) -> Bool { planned.contains { $0.id == recipe.id } }

    /// Adds a recipe to the plan and its ingredients to the list, merging what's already there.
    private var beforeAdd: (items: [Item], planned: [Planned])?

    /// Puts the list back as it was before the last recipe was added.
    func undoLastAdd() {
        guard let before = beforeAdd else { return }
        let added = items.map(\.id).filter { id in !before.items.contains { $0.id == id } }
        let restored = before.items.filter { old in items.contains { $0.id == old.id && $0 != old } }
        items = before.items
        planned = before.planned
        beforeAdd = nil
        persist()
        if isShared, !added.isEmpty { Task { if let family = cloudFamily { try? await CloudStore.shared.deleteShopping(added, family: family) } } }
        if !restored.isEmpty { push(restored) }
    }

    func add(_ recipe: Recipe, when: String) {
        beforeAdd = (items, planned)
        if let i = planned.firstIndex(where: { $0.id == recipe.id }) {
            planned[i].when = when
        } else {
            planned.append(Planned(id: recipe.id, title: recipe.title, when: when))
        }
        var open = items.filter { !$0.checked }
        // Half, Double or Triple on the recipe carries to the list.
        let factor = Servings.shared.factor(recipe.id)
        for line in recipe.ingredients {
            let next = Rules.parseIngredient(Rules.tidyUnits(Rules.scaled(line, by: factor)))
            guard !next.name.isEmpty else { continue }
            if let i = open.firstIndex(where: { $0.name == next.name && $0.unit == next.unit }) {
                if let a = open[i].quantity, let b = next.quantity { open[i].quantity = a + b }
                else if open[i].quantity == nil { open[i].quantity = next.quantity }
                if !open[i].recipes.contains(recipe.title) { open[i].recipes.append(recipe.title) }
            } else {
                open.append(Item(quantity: next.quantity, unit: next.unit, name: next.name, recipes: [recipe.title]))
            }
        }
        let updated = open + items.filter { $0.checked }
        items = updated
        persist()
        push(open)
    }

    func removeFromPlan(_ planned: Planned) {
        self.planned.removeAll { $0.id == planned.id }
        persist()
    }

    func addManual(_ text: String) {
        let parsed = Rules.parseIngredient(text)
        let item = Item(quantity: parsed.quantity, unit: parsed.unit, name: parsed.name.isEmpty ? text : parsed.name, manual: true)
        items.insert(item, at: 0)
        persist()
        push([item])
    }

    // MARK: Aisles you've corrected

    /// Aisles chosen by hand, by item name, remembered on this iPhone.
    @Published private(set) var aisleChoices: [String: String] = UserDefaults.standard.dictionary(forKey: "aisleChoices") as? [String: String] ?? [:]

    private static func aisleKey(_ name: String) -> String { name.lowercased().trimmingCharacters(in: .whitespaces) }

    /// The aisle you picked for this item before, or the automatic guess.
    func aisle(for item: Item) -> String {
        aisleChoices[Self.aisleKey(item.name)] ?? Rules.aisle(for: item.name)
    }

    /// Fixes an item's wording and aisle. The aisle is remembered for that item from now on.
    func edit(_ item: Item, text: String, aisle: String) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        let parsed = Rules.parseIngredient(text)
        items[i].quantity = parsed.quantity
        items[i].unit = parsed.unit
        items[i].name = parsed.name.isEmpty ? text : parsed.name
        let key = Self.aisleKey(items[i].name)
        if aisle == Rules.aisle(for: items[i].name) { aisleChoices[key] = nil } else { aisleChoices[key] = aisle }
        UserDefaults.standard.set(aisleChoices, forKey: "aisleChoices")
        persist()
        push([items[i]])
    }

    func toggle(_ item: Item) {
        guard let i = items.firstIndex(of: item) else { return }
        items[i].checked.toggle()
        persist()
        push([items[i]])
    }

    func clearChecked() {
        let gone = items.filter { $0.checked }.map(\.id)
        items.removeAll { $0.checked }
        persist()
        if isShared { Task { if let family = cloudFamily { try? await CloudStore.shared.deleteShopping(gone, family: family) } } }
    }

    func clearAll() {
        let gone = items.map(\.id)
        items = []
        planned = []
        persist()
        if isShared { Task { if let family = cloudFamily { try? await CloudStore.shared.deleteShopping(gone, family: family) } } }
    }
}

/// How many times a recipe is being made (½×, 1×, 2×, 3×), remembered per recipe on this iPhone.
@MainActor
final class Servings: ObservableObject {
    static let shared = Servings()
    @Published private var factors: [String: Double] = UserDefaults.standard.dictionary(forKey: "servings") as? [String: Double] ?? [:]
    static let choices: [Double] = [0.5, 1, 2, 3]

    func factor(_ recipeID: String) -> Double { factors[recipeID] ?? 1 }

    func set(_ factor: Double, for recipeID: String) {
        factors[recipeID] = factor == 1 ? nil : factor
        UserDefaults.standard.set(factors, forKey: "servings")
    }

    static func label(_ factor: Double) -> String {
        factor == 0.5 ? String(localized: "Half") : factor == 1 ? "1×" : factor == 2 ? String(localized: "Double")
            : factor == 3 ? String(localized: "Triple") : "\(Int(factor))×"
    }
}

/// The ½× 1× 2× 3× control.
struct ServingsPicker: View {
    let recipeID: String
    @ObservedObject private var servings = Servings.shared

    var body: some View {
        HStack(spacing: 6) {
            Text("Amount").font(.subheadline).foregroundStyle(Theme.muted)
            ForEach(Servings.choices, id: \.self) { factor in
                let selected = servings.factor(recipeID) == factor
                Button { servings.set(factor, for: recipeID) } label: {
                    Text(Servings.label(factor))
                        .font(.subheadline.weight(selected ? .bold : .regular))
                        .foregroundStyle(selected ? .white : Theme.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(selected ? Theme.accentFill : Theme.card, in: Capsule())
                        .overlay(Capsule().stroke(selected ? .clear : Theme.line))
                        .contentShape(Capsule())
                }
                    .accessibilityLabel("Amount: \(Servings.label(factor))")
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .tickFeedback(servings.factor(recipeID))
        .animation(.snappy(duration: 0.2), value: servings.factor(recipeID))
    }
}
