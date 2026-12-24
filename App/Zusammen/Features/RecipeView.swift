import SwiftUI
import UIKit

/// A recipe, laid out like a good cookbook page: big picture, the people behind it, ingredients you can tick off,
/// and steps that show who has explained them on video.
/// One recipe in a family tree of versions, and how far it is from the original.
struct VersionNode: Hashable {
    let recipe: Recipe
    let depth: Int
}

struct RecipeView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    /// Opened from All families and in more than one family: this recipe in each, for the family chips.
    var copies: [CloudStore.FamilyRecipe] = []
    var onPickCopy: ((CloudStore.FamilyRecipe) -> Void)? = nil

    @State private var openStep: Step?
    @State private var nextTimeNote = ""
    @State private var confirmBlock = false
    @State private var savedPlace: CookPlace.Place?
    @State private var toast: String?
    @State private var toastUndo: (() -> Void)?
    @State private var noteEditing = false
    @State private var adapting = false
    @State private var showCard = false
    @State private var confirmDelete = false
    @State private var cooking = false
    @ObservedObject private var timers = CookTimers.shared
    @State private var editingRecipe = false
    @State private var checked: Set<String> = []
    @State private var message: String?
    @State private var handwriting: UIImage?
    @ObservedObject private var shopping = ShoppingList.shared
    @ObservedObject private var servings = Servings.shared
    @State private var copying = false

    /// The latest copy, so edits show straight away.
    private var live: Recipe { store.recipes.first { $0.id == recipe.id } ?? recipe }
    private var steps: [Step] { Rules.steps(store.steps, recipeID: recipe.id) }
    private var clips: [Clip] { store.clips(for: recipe.id) }
    private var isMine: Bool { live.cookID == store.myID }

    var body: some View {
        content
            .tickFeedback(checked)
            .task(id: live.cardPages.first ?? live.cardPhoto) {
                if let card = live.cardPages.first ?? live.cardPhoto {
                    handwriting = await MediaTools.handwrittenTitle(card: card, recipeID: live.id)
                }
            }
    }

    /// Every version of this recipe in the family: the original at the top, adaptations indented under what they came from.
    @ViewBuilder private var versionsSection: some View {
        let root = rootRecipe(of: live)
        let tree = flatten(root, depth: 0)
        if tree.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text("Versions in the family").font(.heading(20)).foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(tree, id: \.recipe.id) { node in
                        let here = node.recipe.id == live.id
                        Group {
                            if here {
                                versionRow(node, here: true)
                            } else {
                                NavigationLink(value: node.recipe) { versionRow(node, here: false) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func versionRow(_ node: VersionNode, here: Bool) -> some View {
        HStack(spacing: 10) {
            Circle()
                .strokeBorder(Theme.accent, lineWidth: 2)
                .background(Circle().fill(node.depth == 0 ? Theme.accent : Color.clear))
                .frame(width: 14, height: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(node.depth == 0 ? "\(node.recipe.cookName)'s original" : "\(node.recipe.cookName)'s version")
                    .font(.subheadline.bold()).foregroundStyle(Theme.ink)
                Text(here ? String(localized: "You're here") : node.recipe.title).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, CGFloat(min(node.depth, 4)) * 18)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private func rootRecipe(of recipe: Recipe) -> Recipe {
        var current = recipe
        var seen: Set<String> = [recipe.id]
        while let parent = store.recipes.first(where: { $0.id == current.adaptedFrom }), !seen.contains(parent.id) {
            seen.insert(parent.id)
            current = parent
        }
        return current
    }

    private func flatten(_ recipe: Recipe, depth: Int) -> [VersionNode] {
        guard depth < 8 else { return [] }
        let children = store.recipes.filter { $0.adaptedFrom == recipe.id && $0.id != recipe.id }.sorted { $0.created < $1.created }
        return [VersionNode(recipe: recipe, depth: depth)] + children.flatMap { flatten($0, depth: depth + 1) }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: 28) {
                    titleBlock
                    if let handwriting {
                        VStack(alignment: .leading, spacing: 6) {
                            Image(uiImage: handwriting)
                                .resizable().scaledToFit()
                                .frame(maxHeight: 90)
                                .padding(10)
                                .background(Color(UIColor(hex: 0xFBF8F0)), in: RoundedRectangle(cornerRadius: 4))
                                .rotationEffect(.degrees(-1))
                                .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
                                .accessibilityLabel("\(live.title), in \(live.cookName)'s handwriting")
                            Text("In \(live.cookName)'s handwriting, from the card").font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                    noteCard
                    if !live.story.isEmpty {
                        Text(live.story).font(.body).foregroundStyle(Theme.ink).lineSpacing(3)
                    }
                    MadeRow(recipe: live)
                    adaptedFromLink
                    voices
                    versionsSection
                    if let card = live.cardPages.first ?? live.cardPhoto, FileManager.default.fileExists(atPath: card.path) {
                        Button("See the original card") { showCard = true }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    if !live.ingredients.isEmpty { ingredientsSection }
                    stepsSection
                    if let message { Text(message).font(.footnote).foregroundStyle(Theme.muted) }
                }
                .padding(20)
                .padding(.bottom, 100)
                .background(Theme.ground, in: UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26))
                .padding(.top, -34)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Theme.ground)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            if isMine {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editingRecipe = true } label: {
                        Text("Edit").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                            .padding(.horizontal, 14).frame(minHeight: 36).toolbarPill()
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if isMine {
                        Button(live.questionsOff ? String(localized: "Turn questions on") : String(localized: "Turn questions off")) {
                            Task {
                                do { try await store.setQuestionsOff(!live.questionsOff, recipe: live); message = nil }
                                catch { message = CloudStore.friendly(error) }
                            }
                        }
                    } else {
                        Button("Make my version") { Task { await makeMine() } }
                    }
                    if store.families.count > 1 {
                        Button("Copy to another family") { copying = true }
                    }
                    if isMine {
                        Button("Delete recipe", role: .destructive) { confirmDelete = true }
                    } else {
                        Button("Report") { Report.compose(what: String(localized: "the recipe \(live.title)"), by: live.cookName, in: store.familyTitle) }
                        Button("Block \(live.cookName)", role: .destructive) { confirmBlock = true }
                    }
                } label: {
                    Image(systemName: "ellipsis").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                        .frame(minWidth: 36, minHeight: 36).toolbarPill()
                        .accessibilityLabel("More")
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .fullScreenCover(item: $openStep) { step in
            StepVolleyView(recipe: live, step: step).environmentObject(store)
        }
        .onAppear { nextTimeNote = CookLog.note(live.id); savedPlace = CookPlace.saved(live.id) }
        .onChange(of: cooking) { _, open in
            if !open { nextTimeNote = CookLog.note(live.id); savedPlace = CookPlace.saved(live.id) }
        }
        .fullScreenCover(isPresented: $cooking) {
            CookAlongView(recipe: live).environmentObject(store)
        }
        .sheet(isPresented: $editingRecipe) { RecipeEditor(editing: live) }
        .sheet(isPresented: $adapting) { RecipeEditor(editing: nil, adapting: live) }
        .sheet(isPresented: $noteEditing, onDismiss: { nextTimeNote = CookLog.note(live.id) }) {
            NextTimeNoteSheet(recipeID: live.id).presentationDetents([.medium])
        }
        .sheet(isPresented: $copying) {
            CopyToFamilySheet(recipe: live) { text in
                copying = false
                if let text { show(text) }
            }
        }
        .sheet(isPresented: $showCard) { cardSheet }
        .confirmationDialog("Block \(live.cookName)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) { Task { await store.block(live.cookID, name: live.cookName); dismiss() } }
        } message: {
            Text("You won't see their recipes, videos or notes on this iPhone. They aren't told. You can unblock them in Settings.")
        }
        .confirmationDialog("Delete \(live.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete for everyone", role: .destructive) {
                // It leaves the screen at once; the delete finishes in the background.
                let recipe = live
                dismiss()
                Task {
                    do { try await store.deleteRecipe(recipe) } catch { store.deleteProblem = CloudStore.friendly(error) }
                }
            }
        } message: {
            Text("The recipe, its steps and every video on it are removed for the whole family.")
        }
    }

    /// The dish photo runs to the top edge under the glass toolbar; the page slides up over it.
    @ViewBuilder private var hero: some View {
        if live.picture == nil && !clips.contains(where: { $0.video != nil }) {
            // No photo: a short plum wash instead of a tall picture of the cook's face.
            Theme.wash.frame(height: 150).frame(maxWidth: .infinity).accessibilityHidden(true)
        } else {
            photoHero
        }
    }

    private var photoHero: some View {
        RecipeImage(photo: live.picture, video: clips.first { $0.video != nil }?.video, cookName: live.cookName, cookID: live.cookID)
            .frame(height: 420)
            .frame(maxWidth: .infinity)
            .clipped()
            .overlay(alignment: .top) {
                LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 140).allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(live.title)
                .font(.display(32, relativeTo: .largeTitle))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Avatar(name: live.cookName, userID: live.cookID, size: 26)
                Text(live.cookID == store.myID ? "Your recipe" : "\(live.cookName)'s recipe")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            // In several families: a chip for each. Each family keeps its own questions, answers and videos.
            if copies.count > 1 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("In \(copies.count) families · each has its own questions")
                        .font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(copies) { copy in
                                let here = copy.family.id == store.currentFamilyID
                                Button { if !here { onPickCopy?(copy) } } label: {
                                    Text(store.title(of: copy.family))
                                        .font(.subheadline.weight(here ? .bold : .medium))
                                        .foregroundStyle(here ? .white : Theme.accent)
                                        .padding(.horizontal, 16).frame(minHeight: 44)
                                        .background(here ? Theme.accentFill : Theme.card, in: Capsule())
                                        .overlay(Capsule().stroke(here ? .clear : Theme.line))
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(here ? .isSelected : [])
                                .accessibilityHint(here ? "" : String(localized: "Shows this family's questions and videos"))
                            }
                        }
                    }
                    if !store.people.isEmpty {
                        Text(store.people.count == 1 ? String(localized: "\(store.familyTitle): only you can see it")
                                                     : String(localized: "\(store.familyTitle): \(store.people.count) people can see it and answer"))
                            .font(.subheadline).foregroundStyle(Theme.muted)
                    }
                }
            } else if store.families.count > 1 {
                // In two or more families: which family this recipe lives in, and who can see it and answer.
                HStack(spacing: 6) {
                    Text("In \(store.familyTitle)").bold().foregroundStyle(Theme.accent)
                    if !store.people.isEmpty {
                        Text(store.people.count == 1 ? String(localized: "· only you can see it")
                                                     : String(localized: "· \(store.people.count) people can see it and answer"))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .font(.subheadline)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Theme.wash, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var voices: some View {
        let names = Array(Set(clips.map(\.authorName))).sorted()
        return Group {
            if !names.isEmpty {
                HStack(spacing: 12) {
                    FacePile(names: names, size: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(clips.count) \(clips.count == 1 ? "video" : "videos") on this recipe").font(.subheadline.bold())
                        Text(names.joined(separator: ", ")).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Ingredients").font(.heading(22)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(live.ingredients.count)").font(.subheadline).foregroundStyle(Theme.muted)
            }
            ServingsPicker(recipeID: live.id)
            VStack(spacing: 0) {
                ForEach(Array(live.ingredients.enumerated()), id: \.offset) { index, original in
                    let item = Rules.scaled(original, by: servings.factor(live.id))
                    let key = "\(index)-\(original)"
                    let done = checked.contains(key)
                    Button {
                        if done { checked.remove(key) } else { checked.insert(key) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle").contentTransition(.symbolEffect(.replace))
                                .font(.title3).foregroundStyle(done ? Theme.accent : Theme.line)
                            Text(item).font(.body).foregroundStyle(done ? Theme.muted : Theme.ink)
                                .strikethrough(done, color: Theme.muted)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item)
                    .accessibilityValue(done ? String(localized: "Have it") : String(localized: "Not yet"))
                    if index < live.ingredients.count - 1 { Divider().overlay(Theme.line) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Steps").font(.heading(22)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            Text(isMine ? String(localized: "Tap a step to show how you do it, or to answer the family.")
                        : String(localized: "Tap a step to watch the videos or ask \(live.cookName) about it."))
                .font(.footnote).foregroundStyle(Theme.muted)
            ForEach(steps) { step in
                Button { openStep = step } label: { StepCard(step: step, recipe: live) }
                    .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var adaptedFromLink: some View {
        if let original = store.recipes.first(where: { $0.id == live.adaptedFrom }), flatten(rootRecipe(of: live), depth: 0).count <= 1 {
            NavigationLink(value: original) {
                Text("Adapted from \(original.cookName)'s \(original.title) ›").font(.subheadline.bold()).foregroundStyle(Theme.accent)
            }
        }
    }

    @ViewBuilder private var noteCard: some View {
        if !nextTimeNote.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your note for next time").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.accent)
                Text(nextTimeNote).font(.body).foregroundStyle(Theme.ink)
                HStack {
                    Text("Only on your iPhone").font(.caption).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Edit") { noteEditing = true }.buttonStyle(TextButtonStyle())
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityElement(children: .combine)
        }
    }

    private var bottomBar: some View {
            VStack(spacing: 8) {
            if let toast {
                    HStack(spacing: 12) {
                        Text(toast).font(.subheadline).foregroundStyle(Theme.ink)
                        if toastUndo != nil {
                            Button("Undo") { toastUndo?(); self.toast = nil; toastUndo = nil }
                                .buttonStyle(TextButtonStyle())
                        }
                    }
                    .padding(.horizontal, 18)
                    .floatingGlass(in: Capsule())
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityElement(children: .contain)
                }
                // Timers left running after closing cook-along.
                let running = timers.timers(for: live.id)
                if !running.isEmpty {
                    Button { cooking = true } label: {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            let next = running.first { $0.end > context.date }
                            HStack(spacing: 10) {
                                Image(systemName: "timer").foregroundStyle(Theme.accent).accessibilityHidden(true)
                                Group {
                                    if let next {
                                        let left = CookAlongView.clock(Int(next.end.timeIntervalSince(context.date).rounded(.up)))
                                        Text(running.count == 1 ? String(localized: "1 timer · \(left) left") : String(localized: "\(running.count) timers · next in \(left)"))
                                    } else {
                                        Text("Timer done")
                                    }
                                }
                                .font(.subheadline).foregroundStyle(Theme.ink).monospacedDigit()
                                Spacer(minLength: 4)
                                Text("See").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                            }
                            .padding(.horizontal, 18).frame(minHeight: 52)
                            .floatingGlass(in: Capsule())
                            .contentShape(Capsule())
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens cook-along")
                }
                // On its own glass, like the timers, so it never sits bare over the ingredients.
                if savedPlace != nil, !steps.isEmpty {
                    HStack {
                        Spacer()
                        Button { CookPlace.clear(live.id); savedPlace = nil } label: {
                            Text("Start over").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                                .padding(.horizontal, 18).frame(minHeight: 44)
                                .contentShape(Capsule())
                                .floatingGlass(in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack(spacing: 8) {
                    Button {
                        shopping.add(live, when: "Soon")
                        let count = live.ingredients.count
                        show(count == 1 ? "1 item added to your list" : "\(count) items added to your list") { shopping.undoLastAdd() }
                    } label: {
                        Text("Add to list").font(.headline).foregroundStyle(Theme.accent)
                            .lineLimit(1).fixedSize()
                            .padding(.horizontal, 16)
                            .frame(minHeight: 54).contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(live.ingredients.isEmpty)
                    if !steps.isEmpty {
                        Button(savedPlace.map { String(localized: "Continue at step \($0.step + 1)") } ?? String(localized: "Cook this")) { cooking = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .lineLimit(1)
                    }
                }
                .padding(7)
                .floatingGlass(in: RoundedRectangle(cornerRadius: 34))
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
    }

    @ViewBuilder private var cardSheet: some View {
            let pages = live.cardPages.isEmpty ? [live.cardPhoto].compactMap { $0 } : live.cardPages
            NavigationStack {
                TabView {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        if FileManager.default.fileExists(atPath: page.path) {
                            ScrollView([.vertical, .horizontal]) {
                                CachedPicture(url: page, maxPixels: 2400)
                                    .frame(width: UIScreen.main.bounds.width - 24)
                            }
                            .accessibilityLabel("Original recipe card, page \(index + 1) of \(pages.count)")
                        }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .always : .never))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .navigationTitle(pages.count > 1 ? String(localized: "The original card (\(pages.count) pages)") : String(localized: "The original card"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showCard = false } } }
            }
            }

    /// Opens the editor filled in with this recipe; nothing is saved until Add.
    private func makeMine() async {
        adapting = true
    }

    private func show(_ text: String, undo: (() -> Void)? = nil) {
        withAnimation(.easeOut(duration: 0.2)) { toast = text; toastUndo = undo }
        let shown = text
        Task {
            try? await Task.sleep(for: .seconds(4))
            if toast == shown { withAnimation(.easeOut(duration: 0.2)) { toast = nil; toastUndo = nil } }
        }
    }
}

struct StepCard: View {
    @EnvironmentObject private var store: CloudStore
    let step: Step
    let recipe: Recipe

    var body: some View {
        // Only this recipe's clips: each step row no longer searches every clip in the family.
        let recipeClips = store.clips(for: recipe.id)
        let clips = Rules.volley(recipeClips, stepID: step.id)
        let waiting = Rules.isWaitingForCook(recipeClips, stepID: step.id, cookID: recipe.cookID)
        let new = WatchLog.unwatched(clips, myID: store.myID).count
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(step.position)")
                .font(.heading(22, relativeTo: .title2))
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 22, alignment: .leading)
                .accessibilityLabel("Step \(step.position).")
            VStack(alignment: .leading, spacing: 0) {
                Text(StepText.attributed(step.text, ingredients: recipe.ingredients)).font(.body).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let minutes = Rules.minutes(in: step.text) {
                    Text(minutes >= 60 ? "\(minutes / 60) h \(minutes % 60 == 0 ? "" : "\(minutes % 60) min")".trimmingCharacters(in: .whitespaces) : "\(minutes) min")
                        .font(.footnote.bold()).foregroundStyle(Theme.accent)
                        .padding(.top, 6)
                }
                Divider().overlay(Theme.line).padding(.vertical, 10)
                HStack(spacing: 8) {
                    if clips.isEmpty {
                        Text(recipe.cookID == store.myID ? "Show how you do this" : "Ask about this step").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                    } else {
                        FacePile(names: clips.map(\.authorName), size: 24)
                        Text(clips.count == 1 ? "1 video" : "\(clips.count) videos").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                        if new > 0 { Tag(text: String(localized: "\(new) new")) }
                        if waiting { Tag(text: String(localized: "Waiting for \(recipe.cookName)"), color: Theme.accentFill) }
                        if !Rules.thanks(recipeClips, stepID: step.id).isEmpty, !waiting {
                            Text("Thanked").font(.caption.bold()).foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 0)
                        Text(recipe.cookID == store.myID ? (waiting ? "Answer" : "Add") : "Ask").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this step's videos")
    }
}


/// Picks another family to copy a recipe into. The recipe and its steps go; videos stay where they were posted.
struct CopyToFamilySheet: View {
    @EnvironmentObject private var store: CloudStore
    let recipe: Recipe
    let onDone: (String?) -> Void
    @State private var working = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Copy to another family").font(.display(24, relativeTo: .title2)).foregroundStyle(Theme.accent)
            Text("Copies \(recipe.title) and its steps. Videos stay here. Everyone in the family you pick will see it.")
                .foregroundStyle(Theme.muted)
            ForEach(store.families.filter { $0.id != store.currentFamilyID }) { family in
                Button(store.title(of: family)) {
                    Task {
                        working = true
                        defer { working = false }
                        do {
                            try await store.copy(recipe, to: family)
                            onDone(String(localized: "Copied to \(store.title(of: family))."))
                        } catch {
                            self.error = CloudStore.friendly(error)
                        }
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(working)
            }
            if working { ProgressView().frame(maxWidth: .infinity) }
            if let error { Text(error).foregroundStyle(Theme.danger) }
            Button { onDone(nil) } label: {
                Text("Cancel").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
        }
        .padding(24)
        .background(Theme.ground)
    }
}

/// Your private note for next time on a recipe, kept on this iPhone.
struct NextTimeNoteSheet: View {
    let recipeID: String
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                TextField("For example, more cheese, less salt", text: $text, axis: .vertical)
                    .lineLimit(3...8)
                    .padding(14)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                Text("Only on your iPhone.").font(.footnote).foregroundStyle(Theme.muted)
                Spacer()
            }
            .padding(20)
            .background(Theme.ground)
            .navigationTitle("Your note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { CookLog.setNote(text, for: recipeID); dismiss() }
                }
            }
            .onAppear { text = CookLog.note(recipeID) }
        }
    }
}
