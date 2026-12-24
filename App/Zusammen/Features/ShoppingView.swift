import SwiftUI

/// What's cooking soon, and the list for the store. Same items merge; checked items stay, quietly, so a mistake can
/// be unchecked.
struct ShoppingView: View {
    @ObservedObject private var list = ShoppingList.shared
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var newItem = ""
    @State private var confirmClear = false
    @State private var lastChecked: ShoppingList.Item?
    @State private var fixing: ShoppingList.Item?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if store.families.count > 1 { sharedWithRow }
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
                                        Text("Remove").font(.subheadline).foregroundStyle(Theme.danger).frame(minHeight: 44).contentShape(Rectangle())
                                    }
                                }
                                .padding(.horizontal, 16).padding(.vertical, 6)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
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
                                Text("Add").font(.headline).foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 46).background(Theme.accentFill, in: Capsule()).contentShape(Rectangle())
                            }
                                .disabled(newItem.trimmed.isEmpty)
                        }
                        if list.items.isEmpty {
                            Text("Nothing on the list. Open a recipe and choose \"Add to shopping list\".")
                                .foregroundStyle(Theme.muted).padding(.vertical, 20)
                        } else {
                            ForEach(Rules.aisles, id: \.self) { aisle in
                                let rows = list.items.filter { list.aisle(for: $0) == aisle }
                                if !rows.isEmpty {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(aisle.uppercased()).font(.caption.bold()).tracking(1).foregroundStyle(Theme.muted)
                                            .accessibilityAddTraits(.isHeader)
                                        VStack(spacing: 0) {
                                            ForEach(rows) { item in row(item) }
                                        }
                                        .padding(.horizontal, 16)
                                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                            Text(list.isShared ? String(localized: "Everyone in the family shares this list.") : String(localized: "This list is on this iPhone only for now."))
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.ground)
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
            .navigationTitle("Shopping list")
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
            .sheet(item: $fixing) { item in
                FixItemSheet(item: item, aisle: list.aisle(for: item)) { text, aisle in list.edit(item, text: text, aisle: aisle) }
                    .presentationDetents([.medium, .large])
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
                        .font(.title3).foregroundStyle(item.checked ? Theme.accent : Theme.muted.opacity(0.6))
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
            // Press and hold to fix the wording or the aisle; a tap still ticks it off.
            .contextMenu {
                Button { fixing = item } label: { Label("Fix wording or aisle", systemImage: "pencil") }
            }
            .accessibilityAction(named: Text("Fix wording or aisle")) { fixing = item }
            Divider().overlay(Theme.line)
        }
    }

    private func addItem() {
        guard !newItem.trimmed.isEmpty else { return }
        list.addManual(newItem.trimmed)
        newItem = ""
    }
}

extension ShoppingView {
    /// One list for the person who shops, shared with one family they choose, or kept on this iPhone.
    var sharedWithRow: some View {
        let current = list.sharedWith
        let name = current == "" ? String(localized: "Only this iPhone")
            : store.families.first { $0.id == current }.map { store.title(of: $0) } ?? String(localized: "This family")
        return Menu {
            ForEach(store.families) { family in
                Button { list.setSharedWith(family.id) } label: {
                    if family.id == current { Label(store.title(of: family), systemImage: "checkmark") } else { Text(store.title(of: family)) }
                }
            }
            Divider()
            Button { list.setSharedWith("") } label: {
                if current == "" { Label("Only this iPhone", systemImage: "checkmark") } else { Text("Only this iPhone") }
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("Shared with").foregroundStyle(Theme.muted)
                    Text(name).bold().foregroundStyle(Theme.accent)
                    Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(Theme.accent).accessibilityHidden(true)
                }
                .font(.subheadline)
                Text(current == "" ? String(localized: "No one else sees this list.")
                                   : String(localized: "One list for every family's recipes. Only \(name) can see and change it."))
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Shopping list shared with \(name)")
    }
}

/// Fix an item's wording, or move it to the aisle it really belongs in.
struct FixItemSheet: View {
    let item: ShoppingList.Item
    @State var aisle: String
    let onSave: (String, String) -> Void
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    init(item: ShoppingList.Item, aisle: String, onSave: @escaping (String, String) -> Void) {
        self.item = item
        _aisle = State(initialValue: aisle)
        self.onSave = onSave
        _text = State(initialValue: item.text)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("Item", text: $text, axis: .vertical)
                        .padding(12)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                    Text("Aisle").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                        .accessibilityAddTraits(.isHeader)
                    FlowRow(spacing: 8) {
                        ForEach(Rules.aisles, id: \.self) { choice in
                            Button { aisle = choice } label: {
                                Text(choice).font(.subheadline.weight(choice == aisle ? .bold : .regular))
                                    .foregroundStyle(choice == aisle ? .white : Theme.ink)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(choice == aisle ? Theme.accentFill : Theme.card, in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(choice == aisle ? .isSelected : [])
                        }
                    }
                    Text("Remembered on this iPhone for this item.").font(.footnote).foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
            .background(Theme.ground)
            .navigationTitle(item.name.capitalized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(text.trimmed, aisle); dismiss() }
                        .disabled(text.trimmed.isEmpty)
                }
            }
        }
    }
}

