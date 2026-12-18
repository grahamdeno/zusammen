import SwiftUI

/// What's cooking soon, and the list for the store. Same items merge; checked items stay, quietly, so a mistake can
/// be unchecked.
struct ShoppingView: View {
    @ObservedObject private var list = ShoppingList.shared
    @Environment(\.dismiss) private var dismiss
    @State private var newItem = ""
    @State private var confirmClear = false
    @State private var lastChecked: ShoppingList.Item?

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
                                    Button { list.removeFromPlan(plan) } label: {
                                        Text("Remove").font(.subheadline).foregroundStyle(Theme.hearth).frame(minHeight: 44).contentShape(Rectangle())
                                    }
                                }
                                .padding(.horizontal, 16).padding(.vertical, 6)
                                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Shopping list").font(.heading(20)).foregroundStyle(Theme.ink)
                        HStack(spacing: 8) {
                            TextField("Add something, like flowers for the table", text: $newItem)
                                .padding(12)
                                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                                .onSubmit(addItem)
                            Button { addItem() } label: {
                                Text("Add").font(.headline).foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 46).background(Theme.pineFill, in: Capsule()).contentShape(Rectangle())
                            }
                                .disabled(newItem.trimmed.isEmpty)
                        }
                        if list.items.isEmpty {
                            Text("Nothing on the list. Open a recipe and choose \"Add to shopping list\".")
                                .foregroundStyle(Theme.muted).padding(.vertical, 20)
                        } else {
                            ForEach(Rules.aisles, id: \.self) { aisle in
                                let rows = list.items.filter { Rules.aisle(for: $0.name) == aisle }
                                if !rows.isEmpty {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(aisle.uppercased()).font(.caption.bold()).tracking(1).foregroundStyle(Theme.muted)
                                            .accessibilityAddTraits(.isHeader)
                                        VStack(spacing: 0) {
                                            ForEach(rows) { item in row(item) }
                                        }
                                        .padding(.horizontal, 16)
                                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                            Text("The same item in the same unit is added together. Different units stay as separate lines. "
                                 + (list.isShared ? String(localized: "Everyone in the family shares this list.") : String(localized: "This list is on this iPhone only for now.")))
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.cream)
            .overlay(alignment: .bottom) {
                if let lastChecked {
                    HStack {
                        Text("Checked off \(lastChecked.name)").font(.subheadline).foregroundStyle(.white)
                        Spacer()
                        Button {
                            if let current = list.items.first(where: { $0.id == lastChecked.id }), current.checked { list.toggle(current) }
                            self.lastChecked = nil
                        } label: {
                            Text("Undo").font(.subheadline.bold()).foregroundStyle(Color(UIColor(hex: 0xD7A6DB)))
                                .frame(minWidth: 60, minHeight: 44).contentShape(Rectangle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .glassBar(tint: Color(UIColor(hex: 0x1A1220)))
                    .padding(16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: lastChecked.id) {
                        try? await Task.sleep(for: .seconds(4))
                        if self.lastChecked?.id == lastChecked.id { self.lastChecked = nil }
                    }
                }
            }
            .animation(.easeOut(duration: 0.2), value: lastChecked?.id)
            .navigationTitle("Plan and shop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Clear") {
                        Button("Clear checked items") { list.clearChecked() }
                        Button("Clear everything", role: .destructive) { confirmClear = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Clear the plan and the whole list?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear everything", role: .destructive) { list.clearAll() }
            }
        }
    }

    private func row(_ item: ShoppingList.Item) -> some View {
        VStack(spacing: 0) {
            Button {
                let wasChecked = item.checked
                list.toggle(item)
                lastChecked = wasChecked ? nil : item
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                        .font(.title3).foregroundStyle(item.checked ? Theme.pine : Theme.muted.opacity(0.6))
                        .contentTransition(.symbolEffect(.replace))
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
            .accessibilityValue(item.checked ? String(localized: "In the cart") : String(localized: "Still to get"))
            Divider().overlay(Theme.line)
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
            Button { onDone(nil) } label: {
                Text("Cancel").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
        }
        .padding(24)
        .background(Theme.cream)
        .presentationDetents([.large])
    }
}
