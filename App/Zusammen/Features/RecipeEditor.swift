import PhotosUI
import SwiftUI

/// Adding a new recipe, or editing one you added. Only the cook can edit a recipe's text.
struct RecipeEditor: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let editing: Recipe?
    /// Which of the three ways in was chosen from Add: scan a card, a link, or typing.
    enum Start: Identifiable {
        case type, scan, link
        var id: Self { self }
    }
    var start: Start = .type
    /// "Make my version": starts filled in with someone else's recipe; saved as yours, linked to theirs.
    var adapting: Recipe? = nil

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
    /// This recipe in the person's other families, reading the same: asked about on Save (1.1 story 5).
    @State private var copiesElsewhere: [CloudStore.FamilyRecipe] = []
    /// The family this recipe is being written for.
    @State private var family: String?
    @State private var error: String?
    @State private var loaded = false
    @State private var dishItem: PhotosPickerItem?
    @State private var dishData: Data?
    @State private var removeDish = false
    @State private var betterLight = true
    @State private var plainBackground = false
    @State private var smartCrop = true
    @State private var takingDishPhoto = false
    @State private var scanning = false
    @State private var pages: [Data] = []
    @State private var note: String?
    @State private var original = ""
    @State private var createdID: String?
    @State private var restoredDraft = false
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
                        if reading {
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("Reading your card…").font(.headline).foregroundStyle(Theme.ink)
                            }
                            .frame(maxWidth: .infinity, minHeight: 64)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                        }
                        Text("For everyone in \(store.familyTitle).")
                            .font(.subheadline).foregroundStyle(Theme.muted)
                        if restoredDraft {
                            HStack {
                                Text("Your unsaved recipe is back.").font(.subheadline).foregroundStyle(Theme.ink)
                                Spacer()
                                Button("Start fresh") {
                                    title = ""; story = ""; ingredients = ""; stepsText = ""
                                    Self.clearDraft(); restoredDraft = false
                                }
                                .buttonStyle(TextButtonStyle())
                            }
                            .padding(.horizontal, 14)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                        }
                        if start == .link || !link.isEmpty { importCard }
                    }

                    section("Recipe") {
                        input(String(localized: "Name, like Sunday pot roast"), text: $title)
                        input(String(localized: "The story behind it (optional)"), text: $story, lines: 2...6)
                    }

                    section(String(localized: "The finished dish")) {
                        HStack(spacing: 12) {
                            Button {
                                takingDishPhoto = true
                            } label: {
                                Text("Take a photo")
                                    .font(.subheadline.bold()).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.accentFill, in: Capsule())
                            }
                            PhotosPicker(selection: $dishItem, matching: .images) {
                                Text("Choose one")
                                    .font(.subheadline.bold()).foregroundStyle(Theme.accent)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.card, in: Capsule())
                                    .overlay(Capsule().stroke(Theme.line))
                            }
                            if dishData != nil || (editing?.dishPhoto != nil && !removeDish) {
                                Button { dishData = nil; dishItem = nil; removeDish = true } label: {
                                    Text("Remove").font(.subheadline).foregroundStyle(Theme.danger).frame(minHeight: 44).contentShape(Rectangle())
                                }
                            }
                        }
                        if dishData != nil {
                            Toggle("Improve the photo", isOn: Binding(get: { betterLight }, set: { betterLight = $0; smartCrop = $0 }))
                                .tint(Theme.accentFill)
                            Text(betterLight ? String(localized: "Brightened and framed on this iPhone. Turn off to use the original.") : String(localized: "Using the original photo."))
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                        Text("Tip: near a window, no flash, from above. Fixes happen on this iPhone. Without a photo, the card or the cook's face is shown.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    section(String(localized: "The original card")) {
                        if CardScanner.isAvailable {
                            Button {
                                scanning = true
                            } label: {
                                Text(pages.isEmpty ? "Scan the card (any number of pages)" : "Scan again (\(pages.count) \(pages.count == 1 ? "page" : "pages") scanned)")
                                    .font(.subheadline.bold()).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.accentFill, in: Capsule())
                            }
                        }
                        HStack(spacing: 12) {
                            PhotosPicker(selection: $cardItem, matching: .images) {
                                Text(hasCard ? String(localized: "Change photo") : String(localized: "Add a photo of the card"))
                                    .font(.subheadline.bold()).foregroundStyle(Theme.accent)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Theme.card, in: Capsule())
                                    .overlay(Capsule().stroke(Theme.line))
                            }
                            if hasCard {
                                Button { cardData = nil; cardItem = nil; removeCard = true } label: {
                                    Text("Remove").font(.subheadline).foregroundStyle(Theme.danger).frame(minHeight: 44).contentShape(Rectangle())
                                }
                            }
                        }
                        if cardData != nil {
                            Button {
                                Task { await readCard() }
                            } label: {
                                Group {
                                    if reading { ProgressView() } else { Text("Read the card").font(.subheadline.bold()) }
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                        }
                        Text("The card stays with the recipe. Reading it happens on this iPhone. Card lines go to Ingredients or Steps; lines that were hard to read are highlighted.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    section("Ingredients") {
                        LineRows(text: $ingredients, placeholder: String(localized: "Like 2 tbsp mustard"), addLabel: String(localized: "Add an ingredient"))
                        Text("Paste several lines at once and each becomes a row. Drag a row's handle to move it.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    section("Steps") {
                        LineRows(text: $stepsText, numbered: true, placeholder: String(localized: "What to do"), addLabel: String(localized: "Add a step"))
                        Text(editing == nil ? "Each line becomes a step your family can ask you about."
                                            : String(localized: "Changing a line keeps its videos. Removing a step removes its videos too."))
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }

                    if let note { Text(note).font(.footnote).foregroundStyle(Theme.muted) }
                    if let error { Text(error).foregroundStyle(Theme.danger) }
                }
                .padding(20)
            }
            .background(Theme.ground)
            .navigationTitle(adapting.map { "Your version of \($0.title)" } ?? (editing == nil ? "Add a recipe" : "Edit recipe"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if changed { confirmDiscard = true } else { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else {
                        Button(editing == nil ? "Add" : "Save") {
                            // Also in another family: ask whether the change goes to every copy or only this one.
                            if let editing, !store.otherCopies(of: editing.id).isEmpty {
                                copiesElsewhere = store.otherCopies(of: editing.id)
                            } else {
                                Task { await save() }
                            }
                        }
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
            // A new recipe is kept as a draft on every change, so closing the app or a phone call loses nothing.
            .onChange(of: [title, story, ingredients, stepsText]) { _, fields in
                guard editing == nil, adapting == nil, loaded else { return }
                if fields.allSatisfy({ $0.trimmed.isEmpty }) { Self.clearDraft() }
                else { UserDefaults.standard.set(fields, forKey: Self.draftKey) }
            }
            .confirmationDialog(copiesElsewhere.count == 1 ? String(localized: "Change it in both families?")
                                                           : String(localized: "Change it in all \(copiesElsewhere.count + 1) families?"),
                                isPresented: Binding(get: { !copiesElsewhere.isEmpty }, set: { if !$0 { copiesElsewhere = [] } }),
                                titleVisibility: .visible, presenting: copiesElsewhere) { copies in
                Button(copies.count == 1 ? String(localized: "Change it in both") : String(localized: "Change it in all \(copies.count + 1)")) {
                    Task { await save(alsoIn: copies) }
                }
                Button("Only in \(store.familyTitle)") { Task { await save() } }
                Button("Keep editing", role: .cancel) {}
            } message: { copies in
                Text("This recipe is also in \(ListFormatter.localizedString(byJoining: copies.map { store.title(of: $0.family) })). Their questions and videos stay with them either way.")
            }
            .confirmationDialog(editing == nil ? "Discard this recipe?" : "Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button(editing == nil ? "Discard recipe" : "Discard changes", role: .destructive) {
                    if editing == nil { Self.clearDraft() }
                    dismiss()
                }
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
                        if !lines.isEmpty { file(lines) }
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
                        if importing { ProgressView().tint(Theme.accentFill) } else { Text("Import").font(.headline) }
                    }
                    .foregroundStyle(Theme.accentFill)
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
            // Here, beside Import, not at the bottom of the form where it can't be seen.
            if let importError {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
                    Text(importError).fixedSize(horizontal: false, vertical: true)
                }
                .font(.subheadline.bold()).foregroundStyle(.white)
            }
        }
        .padding(18)
        .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 16))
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

    static let draftKey = "recipeDraft"
    static func clearDraft() { UserDefaults.standard.removeObject(forKey: draftKey) }

    private func load() {
        guard !loaded else { return }
        loaded = true
        family = store.openFamilyID
        if let source = adapting {
            title = source.title
            story = ""
            ingredients = source.ingredients.joined(separator: "\n")
            stepsText = Rules.steps(store.steps, recipeID: source.id).map(\.text).joined(separator: "\n")
            original = [title, story, ingredients, stepsText].joined(separator: "\u{1}")
            return
        }
        if editing == nil {
            switch start {
            case .scan: if CardScanner.isAvailable { scanning = true }
            case .link:
                if let url = UIPasteboard.general.url {
                    link = url.absoluteString
                    Task { await importFromWeb() }
                }
            case .type: break
            }
        }
        guard let recipe = editing else {
            original = ["", "", "", ""].joined(separator: "\u{1}")
            if let draft = UserDefaults.standard.stringArray(forKey: Self.draftKey), draft.count == 4 {
                title = draft[0]; story = draft[1]; ingredients = draft[2]; stepsText = draft[3]
                restoredDraft = true
            }
            return
        }
        title = recipe.title
        story = recipe.story
        ingredients = recipe.ingredients.joined(separator: "\n")
        stepsText = Rules.steps(store.steps, recipeID: recipe.id).map(\.text).joined(separator: "\n")
        original = [title, story, ingredients, stepsText].joined(separator: "\u{1}")
    }

    @State private var sourceURL = ""
    @State private var importNote: String?
    @State private var importError: String?

    private func importFromWeb() async {
        importing = true
        importNote = nil
        importError = nil
        defer { importing = false }
        do {
            let recipe = try await RecipeImporter.importRecipe(from: link)
            sourceURL = link.trimmed
            title = recipe.title
            story = recipe.story
            ingredients = recipe.ingredients.joined(separator: "\n")
            stepsText = recipe.steps.joined(separator: "\n")
            error = nil
            importNote = String(localized: "Read \(recipe.ingredients.count) ingredients and \(recipe.steps.count) steps. Check them below, then tap Add.")
        } catch {
            let problem = error.localizedDescription
            importError = problem
            UIAccessibility.post(notification: .announcement, argument: problem)
        }
    }

    private func readCard() async {
        guard let cardData else { return }
        reading = true
        let lines = await MediaTools.readCard(cardData)
        reading = false
        if lines.isEmpty {
            error = String(localized: "No text could be read from that photo. You can type the steps instead.")
        } else {
            file(lines)
        }
    }

    /// Lines read from a card: ingredient-looking lines (an amount and a few words) go to Ingredients, the rest to Steps.
    private func file(_ lines: [String]) {
        let split = Rules.sortCardLines(lines)
        if !split.ingredients.isEmpty {
            ingredients = (Rules.lines(from: ingredients) + split.ingredients).joined(separator: "\n")
        }
        if !split.steps.isEmpty {
            stepsText = (Rules.lines(from: stepsText) + split.steps).joined(separator: "\n")
        }
    }

    private func save(alsoIn copies: [CloudStore.FamilyRecipe] = []) async {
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
                var missed: [String] = []
                for copy in copies {
                    do {
                        try await store.updateCopy(copy, title: title.trimmed, story: story.trimmed,
                                                   ingredients: cleanIngredients, steps: cleanSteps,
                                                   card: card, removeCard: removeCard)
                    } catch {
                        missed.append(store.title(of: copy.family))
                    }
                }
                if !missed.isEmpty {
                    note = String(localized: "Saved here, but not yet in \(ListFormatter.localizedString(byJoining: missed)). Tap Save to try again.")
                    return
                }
            } else if let createdID {
                // The recipe saved on an earlier tap and only its photo failed: don't add it twice.
                recipeID = createdID
            } else {
                recipeID = try await store.addRecipe(title: title.trimmed, story: story.trimmed,
                                                     ingredients: cleanIngredients, steps: cleanSteps,
                                                     card: card, sourceURL: sourceURL, adaptedFrom: adapting?.id ?? "", family: family)
                createdID = recipeID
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
                    note = String(localized: "The recipe is saved, but its photo didn't upload. Tap \(editing == nil ? "Add" : "Save") to try the photo again.")
                    return
                }
            }
            if editing == nil {
                if adapting == nil { Self.clearDraft() }
                // Land on the new recipe.
                if let recipeID { NotificationCenter.default.post(name: .zusammenOpenRecipe, object: recipeID) }
                // Asked when it's clearly useful: so you hear when someone asks about your recipe.
                Notifications.ask()
            }
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}
