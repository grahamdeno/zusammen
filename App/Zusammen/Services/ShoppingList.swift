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

    private let file: URL

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        file = support.appendingPathComponent("shopping.json")
        if let data = try? Data(contentsOf: file),
           let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            items = saved.items
            planned = saved.planned
        }
    }

    private struct Saved: Codable {
        var items: [Item]
        var planned: [Planned]
    }

    /// Whether the list is the family's shared one.
    @Published private(set) var isShared = false

    /// The family's list from iCloud replaces the local one once it's shared.
    func cloudItems(_ cloud: [Item], shared: Bool) {
        guard shared else { return }
        isShared = true
        items = cloud.sorted { !$0.checked && $1.checked }
        persist()
    }

    private func push(_ changed: [Item]) {
        Task {
            do {
                try await CloudStore.shared.saveShopping(changed)
                isShared = true
            } catch {
                // Older iCloud schema: the list stays on this phone.
            }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(Saved(items: items, planned: planned)) {
            try? data.write(to: file, options: .atomic)
        }
    }

    func isPlanned(_ recipe: Recipe) -> Bool { planned.contains { $0.id == recipe.id } }

    /// Adds a recipe to the plan and its ingredients to the list, merging what's already there.
    func add(_ recipe: Recipe, when: String) {
        if let i = planned.firstIndex(where: { $0.id == recipe.id }) {
            planned[i].when = when
        } else {
            planned.append(Planned(id: recipe.id, title: recipe.title, when: when))
        }
        var open = items.filter { !$0.checked }
        for line in recipe.ingredients {
            let next = Rules.parseIngredient(Rules.tidyUnits(line))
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
        if isShared { Task { try? await CloudStore.shared.deleteShopping(gone) } }
    }

    func clearAll() {
        let gone = items.map(\.id)
        items = []
        planned = []
        persist()
        if isShared { Task { try? await CloudStore.shared.deleteShopping(gone) } }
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

    static func label(_ factor: Double) -> String { factor == 0.5 ? "Half" : factor == 1 ? "1×" : factor == 2 ? "Double" : factor == 3 ? "Triple" : "\(Int(factor))×" }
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
                        .foregroundStyle(selected ? .white : Theme.pine)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(selected ? Theme.pineFill : Theme.paper, in: Capsule())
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
