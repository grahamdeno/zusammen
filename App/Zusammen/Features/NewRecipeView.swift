import PhotosUI
import SwiftUI

struct NewRecipeView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var story = ""
    @State private var ingredients = ""
    @State private var stepsText = ""
    @State private var cardItem: PhotosPickerItem?
    @State private var cardData: Data?
    @State private var reading = false
    @State private var saving = false
    @State private var error: String?
    @State private var link = ""
    @State private var importing = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Paste a recipe's web address", text: $link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        Task { await importFromWeb() }
                    } label: {
                        if importing { ProgressView() } else { Label("Import from the website", systemImage: "square.and.arrow.down") }
                    }
                    .disabled(link.trimmed.isEmpty || importing)
                } header: {
                    Text("From a website")
                } footer: {
                    Text("Zusammen reads the recipe from the page and fills in the form below. Check it before you share.")
                }
                Section("Recipe") {
                    TextField("Name, like Sunday pot roast", text: $title)
                    TextField("The story behind it (optional)", text: $story, axis: .vertical)
                        .lineLimit(2...5)
                }
                Section {
                    PhotosPicker(selection: $cardItem, matching: .images) {
                        Label(cardData == nil ? "Add a photo of the card" : "Change the card photo", systemImage: "photo")
                    }
                    if cardData != nil {
                        Button {
                            Task { await readCard() }
                        } label: {
                            if reading { ProgressView() } else { Label("Read the card into steps", systemImage: "text.viewfinder") }
                        }
                    }
                } header: {
                    Text("Original card")
                } footer: {
                    Text("The photo is kept with the recipe. Reading it happens on this iPhone; check the text before saving.")
                }
                Section {
                    TextField("One ingredient per line", text: $ingredients, axis: .vertical)
                        .lineLimit(4...12)
                } header: { Text("Ingredients") }
                Section {
                    TextField("One step per line", text: $stepsText, axis: .vertical)
                        .lineLimit(4...16)
                } header: { Text("Steps") } footer: {
                    Text("Each line becomes a step your family can ask you about.")
                }
                if let error {
                    Section { Text(error).foregroundStyle(Theme.hearth) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle("Add a recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else {
                        Button("Share") { Task { await save() } }
                            .disabled(title.trimmed.isEmpty || Rules.lines(from: stepsText).isEmpty)
                    }
                }
            }
            .onChange(of: cardItem) { _, item in
                Task { cardData = try? await item?.loadTransferable(type: Data.self) }
            }
        }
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
        do {
            try await store.addRecipe(
                title: title.trimmed,
                story: story.trimmed,
                ingredients: Rules.lines(from: ingredients),
                steps: Rules.lines(from: stepsText),
                card: cardData.flatMap { MediaTools.jpeg($0) })
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}
