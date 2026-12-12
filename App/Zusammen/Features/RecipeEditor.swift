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
    @State private var dishItem: PhotosPickerItem?
    @State private var dishData: Data?
    @State private var removeDish = false
    @State private var betterLight = true
    @State private var plainBackground = false
    @State private var smartCrop = true
    @State private var arrangingIngredients = false
    @State private var arrangingSteps = false
    @State private var takingDishPhoto = false
    @State private var scanning = false
    @State private var pages: [Data] = []
    @State private var note: String?
    @State private var original = ""
    @State private var confirmDiscard = false

    /// Anything typed, picked or removed since the editor opened, so closing never silently loses it.
    private var changed: Bool {
        [title, story, ingredients, stepsText].joined(separator: "\u{1}") != original
            || cardData != nil || dishData != nil || !pages.isEmpty || removeCard || removeDish
    }

    private var hasCard: Bool { cardData != nil || (editing?.cardPhoto != nil && !removeCard) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if editing == nil {
                        Text("For everyone in \(store.familyTitle).")
                            .font(.subheadline).foregroundStyle(Theme.muted)
                        importCard
                    }

                    section("Recipe") {
                        input("Name, like Sunday pot roast", text: $title)
                        input("The story behind it (optional)", text: $story, lines: 2...6)
                    }

                    section("The finished dish") {
                        HStack(spacing: 12) {
                            Button {
                                takingDishPhoto = true
                            } label: {
                                Text("Take a photo")
                                    .font(.subheadline.bold()).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.pineFill, in: Capsule())
                            }
                            PhotosPicker(selection: $dishItem, matching: .images) {
                                Text("Choose one")
                                    .font(.subheadline.bold()).foregroundStyle(Theme.pine)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.paper, in: Capsule())
                                    .overlay(Capsule().stroke(Theme.line))
                            }
                            if dishData != nil || (editing?.dishPhoto != nil && !removeDish) {
                                Button { dishData = nil; dishItem = nil; removeDish = true } label: {
                                    Text("Remove").font(.subheadline).foregroundStyle(Theme.hearth).frame(minHeight: 44).contentShape(Rectangle())
                                }
                            }
                        }
                        if dishData != nil {
                            Toggle("Smart crop", isOn: $smartCrop).tint(Theme.pineFill)
                            Toggle("Better light", isOn: $betterLight).tint(Theme.pineFill)
                            Toggle("Plain background", isOn: $plainBackground).tint(Theme.pineFill)
                        }
                        Text("Tip: near a window, no flash, from above. Fixes happen on this iPhone. Without a photo, the card or the cook's face is shown.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    section("The original card") {
                        if CardScanner.isAvailable {
                            Button {
                                scanning = true
                            } label: {
                                Text(pages.isEmpty ? "Scan the card (any number of pages)" : "Scan again (\(pages.count) \(pages.count == 1 ? "page" : "pages") scanned)")
                                    .font(.subheadline.bold()).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.pineFill, in: Capsule())
                            }
                        }
                        HStack(spacing: 12) {
                            PhotosPicker(selection: $cardItem, matching: .images) {
                                Text(hasCard ? "Change photo" : "Add a photo of the card")
                                    .font(.subheadline.bold()).foregroundStyle(Theme.pine)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.paper, in: Capsule())
                                    .overlay(Capsule().stroke(Theme.line))
                            }
                            if hasCard {
                                Button { cardData = nil; cardItem = nil; removeCard = true } label: {
                                    Text("Remove").font(.subheadline).foregroundStyle(Theme.hearth).frame(minHeight: 44).contentShape(Rectangle())
                                }
                            }
                        }
                        if cardData != nil {
                            Button {
                                Task { await readCard() }
                            } label: {
                                Group {
                                    if reading { ProgressView() } else { Text("Read the card into steps").font(.subheadline.bold()) }
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                        }
                        Text("The card stays with the recipe. Reading it happens on this iPhone. Lines marked [check] were hard to read; fix them before saving.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    section("Ingredients") {
                        QuickAddLine(placeholder: "Add one, like 2 tbsp mustard, sharp", parsesIngredients: true) { lines in
                            ingredients = (Rules.lines(from: ingredients) + lines).joined(separator: "\n")
                        }
                        input("One ingredient per line", text: $ingredients, lines: 4...14)
                        if Rules.lines(from: ingredients).count > 1 {
                            Button { arrangingIngredients = true } label: {
                                Text("Arrange ingredients").font(.subheadline.bold()).foregroundStyle(Theme.pine).frame(minHeight: 44).contentShape(Rectangle())
                            }
                        }
                    }

                    section("Steps") {
                        QuickAddLine(placeholder: "Add the next step") { lines in
                            stepsText = (Rules.lines(from: stepsText) + lines).joined(separator: "\n")
                        }
                        input("One step per line", text: $stepsText, lines: 4...18)
                        if Rules.lines(from: stepsText).count > 1 {
                            Button { arrangingSteps = true } label: {
                                Text("Arrange steps").font(.subheadline.bold()).foregroundStyle(Theme.pine).frame(minHeight: 44).contentShape(Rectangle())
                            }
                        }
                        Text(editing == nil ? "Each line becomes a step your family can ask you about."
                                            : "Changing a line keeps its videos. Removing a step removes its videos too.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    if let note { Text(note).font(.footnote).foregroundStyle(Theme.muted) }
                    if let error { Text(error).foregroundStyle(Theme.hearth) }
                }
                .padding(20)
            }
            .background(Theme.cream)
            .navigationTitle(editing == nil ? "Add a recipe" : "Edit recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if changed { confirmDiscard = true } else { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else {
                        Button(editing == nil ? "Add" : "Save") { Task { await save() } }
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
            .interactiveDismissDisabled(changed)
            .confirmationDialog(editing == nil ? "Discard this recipe?" : "Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button(editing == nil ? "Discard recipe" : "Discard changes", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .onChange(of: dishItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) {
                        dishData = MediaTools.jpeg(data)
                        removeDish = false
                    }
                }
            }
            .sheet(isPresented: $arrangingIngredients) { ArrangeLinesSheet(title: "Arrange ingredients", text: $ingredients) }
            .sheet(isPresented: $arrangingSteps) { ArrangeLinesSheet(title: "Arrange steps", text: $stepsText) }
            .fullScreenCover(isPresented: $takingDishPhoto) {
                DishCamera { data in
                    takingDishPhoto = false
                    if let data { dishData = MediaTools.jpeg(data) ?? data; removeDish = false }
                }
            }
            .fullScreenCover(isPresented: $scanning) {
                CardScanner { scanned in
                    scanning = false
                    guard !scanned.isEmpty else { return }
                    pages = scanned
                    cardData = scanned.first
                    removeCard = false
                    Task {
                        reading = true
                        let lines = await MediaTools.readPages(scanned)
                        reading = false
                        if !lines.isEmpty {
                            stepsText = (stepsText.trimmed.isEmpty ? "" : stepsText + "\n") + lines.joined(separator: "\n")
                        }
                    }
                }
                .ignoresSafeArea()
            }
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
                    Group {
                        if importing { ProgressView().tint(Theme.pineFill) } else { Text("Import").font(.headline) }
                    }
                    .foregroundStyle(Theme.pineFill)
                    .padding(.horizontal, 16).frame(minHeight: 46)
                    .background(Color.white, in: Capsule())
                    .contentShape(Capsule())
                }
                .disabled(link.trimmed.isEmpty || importing)
            }
            if let importNote {
                Text(importNote).font(.subheadline.bold()).foregroundStyle(.white)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .padding(18)
        .background(Theme.pineFill, in: RoundedRectangle(cornerRadius: 16))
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
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let recipe = editing else { original = ["", "", "", ""].joined(separator: "\u{1}"); return }
        title = recipe.title
        story = recipe.story
        ingredients = recipe.ingredients.joined(separator: "\n")
        stepsText = Rules.steps(store.steps, recipeID: recipe.id).map(\.text).joined(separator: "\n")
        original = [title, story, ingredients, stepsText].joined(separator: "\u{1}")
    }

    @State private var sourceURL = ""
    @State private var importNote: String?

    private func importFromWeb() async {
        importing = true
        defer { importing = false }
        do {
            let recipe = try await RecipeImporter.importRecipe(from: link)
            sourceURL = link.trimmed
            title = recipe.title
            story = recipe.story
            ingredients = recipe.ingredients.joined(separator: "\n")
            stepsText = recipe.steps.joined(separator: "\n")
            error = nil
            importNote = "Read \(recipe.ingredients.count) ingredients and \(recipe.steps.count) steps. Check them below, then tap Add."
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
        let cleanSteps = Rules.lines(from: stepsText).map { $0.replacingOccurrences(of: MediaTools.checkMark, with: "") }
        let cleanIngredients = Rules.lines(from: ingredients).map { $0.replacingOccurrences(of: MediaTools.checkMark, with: "") }
        do {
            var recipeID = editing?.id
            if let recipe = editing {
                try await store.updateRecipe(recipe, title: title.trimmed, story: story.trimmed,
                                             ingredients: cleanIngredients, steps: cleanSteps,
                                             card: card, removeCard: removeCard)
            } else {
                recipeID = try await store.addRecipe(title: title.trimmed, story: story.trimmed,
                                                     ingredients: cleanIngredients, steps: cleanSteps,
                                                     card: card, sourceURL: sourceURL)
            }
            if let recipeID, dishData != nil || removeDish || pages.count > 1 {
                do {
                    var dish = dishData
                    if let original = dishData {
                        let fixed = await MediaTools.enhanceDish(original, betterLight: betterLight, plainBackground: plainBackground, smartCrop: smartCrop)
                        dish = MediaTools.jpeg(fixed) ?? original
                    }
                    try await store.setPhotos(recipeID: recipeID, dish: dish, removeDish: removeDish,
                                              pages: pages.count > 1 ? pages : nil)
                } catch {
                    note = error.localizedDescription
                    return
                }
            }
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}
