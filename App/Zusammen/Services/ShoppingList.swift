import Foundation
import SwiftUI

/// The shopping list and the light plan ("cooking soon"). Kept on this iPhone for now; a shared family list needs
/// a CloudKit record type later.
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
            let next = Rules.parseIngredient(line)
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
    }

    func removeFromPlan(_ planned: Planned) {
        self.planned.removeAll { $0.id == planned.id }
        persist()
    }

    func addManual(_ text: String) {
        let parsed = Rules.parseIngredient(text)
        items.insert(Item(quantity: parsed.quantity, unit: parsed.unit, name: parsed.name.isEmpty ? text : parsed.name, manual: true),
                     at: 0)
        persist()
    }

    func toggle(_ item: Item) {
        guard let i = items.firstIndex(of: item) else { return }
        items[i].checked.toggle()
        persist()
    }

    func clearChecked() {
        items.removeAll { $0.checked }
        persist()
    }

    func clearAll() {
        items = []
        planned = []
        persist()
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

    static func label(_ factor: Double) -> String { factor == 0.5 ? "½×" : "\(Int(factor))×" }
}

/// The ½× 1× 2× 3× control.
struct ServingsPicker: View {
    let recipeID: String
    @ObservedObject private var servings = Servings.shared

    var body: some View {
        HStack(spacing: 6) {
            Text("Make").font(.subheadline).foregroundStyle(Theme.muted)
            ForEach(Servings.choices, id: \.self) { factor in
                let selected = servings.factor(recipeID) == factor
                Button(Servings.label(factor)) { servings.set(factor, for: recipeID) }
                    .font(.subheadline.weight(selected ? .bold : .regular))
                    .foregroundStyle(selected ? .white : Theme.pine)
                    .frame(minWidth: 44, minHeight: 36)
                    .background(selected ? Theme.pineFill : Theme.paper, in: Capsule())
                    .overlay(Capsule().stroke(selected ? .clear : Theme.line))
                    .accessibilityLabel("Make \(Servings.label(factor)) the recipe")
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
