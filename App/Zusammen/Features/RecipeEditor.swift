import PhotosUI
import SwiftUI

/// Adding a new recipe, or editing one you added. Only the cook can edit a recipe's text.
struct RecipeEditor: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let editing: Recipe?

    @State private var title = ""
    @State private var story = ""
    @State private var ingredients = ""
    @State private var stepsText = ""
    @State private var cardItem: PhotosPickerItem?
    @State private var cardData: Data?
    @State private var removeCard = false
    @State private var link = ""
    @State private var importing = false
    @State private var reading = false
    @State private var saving = false
    @State private var error: String?
    @State private var loaded = false

    private var hasCard: Bool { cardData != nil || (editing?.cardPhoto != nil && !removeCard) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if editing == nil { importCard }

                    section("Recipe") {
                        input("Name, like Sunday pot roast", text: $title)
                        input("The story behind it (optional)", text: $story, lines: 2...6)
                    }

                    section("The original card") {
                        HStack(spacing: 12) {
                            PhotosPicker(selection: $cardItem, matching: .images) {
                                Text(hasCard ? "Change photo" : "Add a photo of the card")
                                    .font(.subheadline.bold()).foregroundStyle(Theme.pine)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.paper, in: Capsule())
                                    .overlay(Capsule().stroke(Theme.line))
                            }
                            if hasCard {
                                Button("Remove") { cardData = nil; cardItem = nil; removeCard = true }
                                    .font(.subheadline).foregroundStyle(Theme.hearth).frame(minHeight: 44)
                            }
                        }
                        if cardData != nil {
                            Button {
                                Task { await readCard() }
                            } label: {
                                if reading { ProgressView() } else { Text("Read the card into steps").font(.subheadline.bold()) }
                            }
                            .frame(minHeight: 44)
                        }
                        Text("The photo stays with the recipe. Reading it happens on this iPhone; check the text before saving.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    section("Ingredients") {
                        input("One ingredient per line", text: $ingredients, lines: 4...14)
                    }

                    section("Steps") {
                        input("One step per line", text: $stepsText, lines: 4...18)
                        Text(editing == nil ? "Each line becomes a step your family can ask you about."
                                            : "Changing a line keeps its videos. Removing a step removes its videos too.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    if let error { Text(error).foregroundStyle(Theme.hearth) }
                }
                .padding(20)
            }
            .background(Theme.cream)
            .navigationTitle(editing == nil ? "Add a recipe" : "Edit recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else {
                        Button(editing == nil ? "Share" : "Save") { Task { await save() } }
                            .disabled(title.trimmed.isEmpty || Rules.lines(from: stepsText).isEmpty)
                    }
                }
            }
            .onChange(of: cardItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) {
                        cardData = data
                        removeCard = false
                    }
                }
            }
            .onAppear(perform: load)
        }
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Found it online?").font(.heading(18)).foregroundStyle(.white)
            Text("Paste the recipe's web address and the rest fills in.").font(.subheadline).foregroundStyle(.white.opacity(0.9))
            HStack(spacing: 8) {
                TextField("Web address", text: $link)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(12)
                    .foregroundStyle(Color(UIColor(hex: 0x1D1A16)))
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                Button {
                    Task { await importFromWeb() }
                } label: {
                    if importing { ProgressView().tint(Theme.pineFill) } else { Text("Import").font(.headline) }
                }
                .foregroundStyle(Theme.pineFill)
                .padding(.horizontal, 16).frame(minHeight: 46)
                .background(Theme.gold, in: Capsule())
                .disabled(link.trimmed.isEmpty || importing)
            }
        }
        .padding(18)
        .background(Theme.pineFill, in: RoundedRectangle(cornerRadius: 24))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.heading(18)).foregroundStyle(Theme.ink)
            content()
        }
    }

    private func input(_ prompt: String, text: Binding<String>, lines: ClosedRange<Int> = 1...1) -> some View {
        TextField(prompt, text: text, axis: .vertical)
            .lineLimit(lines)
            .padding(14)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
    }

    private func load() {
        guard !loaded, let recipe = editing else { return }
        loaded = true
        title = recipe.title
        story = recipe.story
        ingredients = recipe.ingredients.joined(separator: "\n")
        stepsText = Rules.steps(store.steps, recipeID: recipe.id).map(\.text).joined(separator: "\n")
    }

    private func importFromWeb() async {
        importing = true
        defer { importing = false }
        do {
            let recipe = try await RecipeImporter.importRecipe(from: link)
            title = recipe.title
            story = recipe.story
            ingredients = recipe.ingredients.joined(separator: "\n")
            stepsText = recipe.steps.joined(separator: "\n")
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func readCard() async {
        guard let cardData else { return }
        reading = true
        let lines = await MediaTools.readCard(cardData)
        reading = false
        if lines.isEmpty {
            error = "No text could be read from that photo. You can type the steps instead."
        } else {
            stepsText = (stepsText.trimmed.isEmpty ? "" : stepsText + "\n") + lines.joined(separator: "\n")
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let card = cardData.flatMap { MediaTools.jpeg($0) }
        do {
            if let recipe = editing {
                try await store.updateRecipe(recipe, title: title.trimmed, story: story.trimmed,
                                             ingredients: Rules.lines(from: ingredients), steps: Rules.lines(from: stepsText),
                                             card: card, removeCard: removeCard)
            } else {
                try await store.addRecipe(title: title.trimmed, story: story.trimmed,
                                          ingredients: Rules.lines(from: ingredients), steps: Rules.lines(from: stepsText),
                                          card: card)
            }
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}
