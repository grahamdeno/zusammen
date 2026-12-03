import SwiftUI

/// What's cooking soon, and the list for the store. Same items merge; checked items stay, quietly, so a mistake can
/// be unchecked.
struct ShoppingView: View {
    @ObservedObject private var list = ShoppingList.shared
    @Environment(\.dismiss) private var dismiss
    @State private var newItem = ""
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !list.planned.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Cooking soon").font(.heading(20)).foregroundStyle(Theme.ink)
                            ForEach(list.planned) { plan in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(plan.title).font(.headline).foregroundStyle(Theme.ink)
                                        Text(plan.when).font(.caption).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Button("Remove") { list.removeFromPlan(plan) }
                                        .font(.subheadline).foregroundStyle(Theme.hearth).frame(minHeight: 44)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 6)
                                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 16))
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Shopping list").font(.heading(20)).foregroundStyle(Theme.ink)
                        HStack(spacing: 8) {
                            TextField("Add something, like flowers for the table", text: $newItem)
                                .padding(12)
                                .background(Theme.field, in: RoundedRectangle(cornerRadius: 14))
                                .onSubmit(addItem)
                            Button("Add", action: addItem)
                                .font(.headline).foregroundStyle(.white)
                                .padding(.horizontal, 16).frame(minHeight: 46)
                                .background(Theme.pineFill, in: Capsule())
                                .disabled(newItem.trimmed.isEmpty)
                        }
                        if list.items.isEmpty {
                            Text("Nothing on the list. Open a recipe and choose \"Add to shopping list\".")
                                .foregroundStyle(Theme.muted).padding(.vertical, 20)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(list.items) { item in
                                    Button { list.toggle(item) } label: {
                                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                                            Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                                                .font(.title3).foregroundStyle(item.checked ? Theme.pine : Theme.muted.opacity(0.6))
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.text)
                                                    .foregroundStyle(item.checked ? Theme.muted : Theme.ink)
                                                    .strikethrough(item.checked, color: Theme.muted)
                                                if !item.recipes.isEmpty {
                                                    Text(item.recipes.joined(separator: ", ")).font(.caption).foregroundStyle(Theme.muted)
                                                }
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.vertical, 10)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(item.text)
                                    .accessibilityValue(item.checked ? "In the cart" : "Still to get")
                                    Divider().overlay(Theme.line)
                                }
                            }
                            .padding(.horizontal, 16)
                            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 20))
                            Text("The same item in the same unit is added together. Different units stay as separate lines. "
                                 + (list.isShared ? "Everyone in the family shares this list." : "This list is on this iPhone only for now."))
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.cream)
            .navigationTitle("Plan and shop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Clear") {
                        Button("Clear checked items") { list.clearChecked() }
                        Button("Clear everything", role: .destructive) { confirmClear = true }
                    }
                }
            }
            .confirmationDialog("Clear the plan and the whole list?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear everything", role: .destructive) { list.clearAll() }
            }
        }
    }

    private func addItem() {
        guard !newItem.trimmed.isEmpty else { return }
        list.addManual(newItem.trimmed)
        newItem = ""
    }
}

/// Picks when you're cooking a recipe and adds its ingredients to the list.
struct AddToPlanSheet: View {
    let recipe: Recipe
    let onDone: (String?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("When are you cooking it?").font(.display(24, relativeTo: .title2)).foregroundStyle(Theme.pine)
            Text("Its ingredients go on your shopping list, added to anything that's already there.").foregroundStyle(Theme.muted)
            ForEach(["Tonight", "Tomorrow", "This weekend", "Next week", "Just shopping"], id: \.self) { when in
                Button(when) { onDone(when) }.buttonStyle(SecondaryButtonStyle())
            }
            Button("Cancel") { onDone(nil) }.frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(24)
        .background(Theme.cream)
        .presentationDetents([.large])
    }
}
