import CloudKit
import PhotosUI
import SwiftUI
import UIKit

struct FamilyHomeView: View {
    @EnvironmentObject private var store: CloudStore
    /// The way in chosen from Add; the editor opens with it. One value for both, so the editor can't open with an old choice.
    @State private var adding: RecipeEditor.Start?
    @State private var showingProfile = false
    @State private var askName = false
    @State private var cook: String?
    @State private var category: FoodCategory?
    @State private var query = ""
    @State private var path = NavigationPath()
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var zoom
    @State private var searching = false
    @FocusState private var searchFocused: Bool
    @State private var showingFamilies = false
    @State private var showingList = false
    @State private var following: CookSession?
    /// All families view: one family's recipes, or nil for every family.
    @State private var familyFilter: String?
    @State private var choosingFamilyForAdd = false
    @State private var pendingStart = RecipeEditor.Start.type
    @ObservedObject private var shopping = ShoppingList.shared

    private var waiting: [Step] {
        Rules.waitingSteps(recipes: store.recipes, steps: store.steps, clips: store.clips, myID: store.myID)
    }

    private var cooks: [(cook: String, recipes: [Recipe])] { Rules.byCook(store.recipes) }

    private var shown: [Recipe] {
        store.recipes.sorted { $0.created > $1.created }.filter { recipe in
            (cook == nil || recipe.cookName == cook) && (category == nil || FoodCategory.of(recipe) == category)
                && Rules.matches(recipe, steps: store.steps, query: query)
        }
    }

    private var categories: [FoodCategory] {
        let present = Set(store.recipes.map(FoodCategory.of))
        return FoodCategory.allCases.filter { present.contains($0) }
    }


    /// Recipes others added since you last left the app.
    private var newest: [Recipe] {
        Array(store.recipes.filter { $0.created > Visits.previous && $0.cookID != store.myID }
            .sorted { $0.created > $1.created }.prefix(8))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                        .onReceive(NotificationCenter.default.publisher(for: .zusammenGoHome)) { _ in
                            path = NavigationPath()
                        }
                        .onReceive(NotificationCenter.default.publisher(for: .zusammenOpenRecipe)) { note in
                            guard let id = note.object as? String, let recipe = store.recipes.first(where: { $0.id == id }) else { return }
                            path = NavigationPath()
                            path.append(recipe)
                        }
                    if store.isOffline {
                        Text("You're offline. You're seeing the last copy on this iPhone; new videos and changes will wait.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                    }
                    if store.allOn {
                        // Every family's recipes together (1.1). Each family's sharing is unchanged.
                        if query.isEmpty, !store.allNotes.isEmpty { allForYou }
                        if searching || !query.isEmpty { searchField }
                        familyChips
                        allGrid
                    } else {
                    if query.isEmpty {
                        ForYouCard(openRecipe: { path.append($0) }, follow: { following = $0 },
                                   addRecipe: { adding = .type }, invite: { Task { await invite() } })
                    }
                    if searching || !query.isEmpty {
                        searchField
                    }
                    if cooks.count >= 2 { cooksRow }
                    // Only when there's something new since you were last here.
                    if query.isEmpty, !newest.isEmpty, cook == nil, category == nil {
                        carousel(String(localized: "New since you were here"), recipes: newest)
                    }
                    if categories.count > 1 { categoryTabs }
                    recipesGrid
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
            }
            .background(Theme.ground.ignoresSafeArea())
            .refreshable { if store.allOn { await store.gatherAll(force: true) } else { try? await store.refresh() } }
            .task(id: store.allOn) { if store.allOn, path.isEmpty { await store.gatherAll() } }
            .onChange(of: path.count) { _, count in
                // Back on home: catch up on what changed in the families.
                if count == 0, store.allOn { Task { await store.gatherAll() } }
            }
            .navigationDestination(for: CloudStore.FamilyRecipe.self) { item in
                AllRecipeHost(item: item)
            }
            .navigationDestination(for: Recipe.self) { recipe in
                // Opening a recipe grows it out of its card (the system tones this down with Reduce Motion).
                RecipeView(recipe: recipe).navigationTransition(.zoom(sourceID: recipe.id, in: zoom))
            }
            .toolbar(.hidden, for: .navigationBar)
            // Recipes scroll away under a plain band behind the clock, never through it.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0)
                    .background(alignment: .bottom) {
                        LinearGradient(colors: [Theme.ground, Theme.ground, Theme.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                            .frame(height: 80).offset(y: 16).ignoresSafeArea(edges: .top).allowsHitTesting(false)
                    }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .sheet(item: $adding) { RecipeEditor(editing: nil, start: $0) }
            .sheet(isPresented: $choosingFamilyForAdd) {
                AddWhereSheet { family in
                    Task {
                        if family.id != store.currentFamilyID { await store.switchTo(family) }
                        try? await Task.sleep(for: .milliseconds(450))   // let the picker finish closing
                        adding = pendingStart
                    }
                }
            }
            .sheet(isPresented: $showingProfile) { SettingsSheet() }
            .sheet(isPresented: $showingFamilies) { FamiliesSheet() }
            .sheet(isPresented: $askName) { NameSheet() }
            .sheet(isPresented: $store.justJoined) { JoinedSheet() }
            .alert("Couldn't join", isPresented: Binding(get: { store.joinProblem != nil }, set: { if !$0 { store.joinProblem = nil } })) {
                Button("OK", role: .cancel) { store.joinProblem = nil }
            } message: { Text(store.joinProblem ?? "") }
            .alert("Couldn't remove", isPresented: Binding(get: { store.deleteProblem != nil }, set: { if !$0 { store.deleteProblem = nil } })) {
                Button("OK", role: .cancel) { store.deleteProblem = nil }
            } message: { Text(store.deleteProblem ?? "") }
            .sheet(isPresented: $showingList) { ShoppingView() }
            .fullScreenCover(item: $following) { session in
                if let recipe = store.recipes.first(where: { $0.id == session.recipeID }) {
                    CookAlongView(recipe: recipe, following: session).environmentObject(store)
                }
            }
            .onAppear { askName = store.displayName.trimmed.isEmpty && !store.justJoined }
        }
    }

    /// The family's name as the title with your photo (Settings) beside it, and who's in the family.
    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .center, spacing: 12) {
                FamilyButton(showFaces: false) { showingFamilies = true }
                Button { showingProfile = true } label: {
                    Avatar(name: store.displayName, userID: store.myID, size: 40)
                        .frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings: you and the app")
            }
            if store.allOn {
                Text(store.families.map { store.title(of: $0) }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(Theme.muted).lineLimit(2)
            } else if !store.people.isEmpty {
                Text(peopleLine).font(.subheadline).foregroundStyle(Theme.muted).lineLimit(1)
                    .accessibilityLabel("In this family: \(store.people.map(\.name).joined(separator: ", "))")
            }
        }
        .padding(.top, 8)
    }

    /// From All families, Add first asks which family; inside one family it goes straight there.
    private func beginAdd(_ start: RecipeEditor.Start) {
        if store.allOn {
            pendingStart = start
            choosingFamilyForAdd = true
        } else {
            adding = start
        }
    }

    // MARK: All families

    private var allShown: [CloudStore.FamilyRecipe] {
        // "All" shows a copied recipe once; a family's chip shows that family's own copy.
        (familyFilter == nil ? store.allCards : store.allRecipes).filter { item in
            (familyFilter == nil || item.family.id == familyFilter)
                && (query.isEmpty || item.recipe.title.localizedCaseInsensitiveContains(query)
                    || item.recipe.cookName.localizedCaseInsensitiveContains(query)
                    || item.recipe.ingredients.contains { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    /// The family a card is in, or every family it's in: "Oma's Kitchen · Graham's Family", or "3 families".
    private func familyLabel(_ item: CloudStore.FamilyRecipe) -> String {
        let all = item.everywhere
        if all.count > 2 { return String(localized: "\(all.count) families") }
        return all.map { store.title(of: $0.family) }.joined(separator: " · ")
    }

    private var familyChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                familyChip(nil, label: String(localized: "All"))
                ForEach(store.families) { familyChip($0.id, label: store.title(of: $0)) }
            }
        }
        .padding(.horizontal, -20)
        .contentMargins(.horizontal, 20, for: .scrollContent)
    }

    private func familyChip(_ id: String?, label: String) -> some View {
        let selected = familyFilter == id
        return Button { familyFilter = id } label: {
            Text(label)
                .font(.subheadline.weight(selected ? .bold : .medium))
                .foregroundStyle(selected ? .white : Theme.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .background(selected ? Theme.accentFill : Theme.card, in: Capsule())
                .overlay(Capsule().stroke(selected ? .clear : Theme.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var allForYou: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("For you").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
            ForEach(store.allNotes.prefix(4)) { note in
                Button { path.append(CloudStore.FamilyRecipe(family: note.family, recipe: note.recipe, videos: 0)) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title).font(.subheadline.bold()).foregroundStyle(Theme.ink)
                            Text("\(note.detail) · \(store.title(of: note.family))").font(.footnote).foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 8)
                        Text("Open").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                    }
                    .padding(.horizontal, 14).frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private var allGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(query.isEmpty ? String(localized: "All recipes") : String(localized: "Matches for \"\(query)\""))
                .font(.heading(20)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            if store.allRecipes.isEmpty && store.gathering {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
            } else if allShown.isEmpty {
                Text(query.isEmpty ? String(localized: "No recipes yet") : String(localized: "Try another word, an ingredient, or a cook's name."))
                    .foregroundStyle(Theme.muted)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2),
                          alignment: .leading, spacing: 18) {
                    ForEach(allShown) { item in
                        NavigationLink(value: item) {
                            RecipeCard(recipe: item.recipe, family: familyLabel(item), videos: item.everywhere.reduce(0) { $0 + $1.videos },
                                       changedFrom: item.changedFrom.map { store.title(of: $0) })
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var peopleLine: String {
        let names = store.people.map(\.name)
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        case 2...3: return names.dropLast().joined(separator: ", ") + " and " + names.last!
        default: return names.prefix(3).joined(separator: ", ") + String(localized: " and \(names.count - 3) more")
        }
    }


    /// Search, Add a recipe and the shopping list float on glass at the bottom.
    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                searching = true
                searchFocused = true
            } label: {
                Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(Theme.accent)
                    .frame(width: 54, height: 54)
                    .floatingGlass(in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search recipes")
            Menu {
                if CardScanner.isAvailable {
                    Button { beginAdd(.scan) } label: { Label("Scan a card", systemImage: "doc.viewfinder") }
                }
                Button { beginAdd(.link) } label: {
                    Label(UIPasteboard.general.hasURLs ? String(localized: "Import the link you copied") : String(localized: "Paste a link"), systemImage: "link")
                }
                Button { beginAdd(.type) } label: {
                    Label(UserDefaults.standard.stringArray(forKey: RecipeEditor.draftKey) != nil ? "Continue your draft" : "Type it",
                          systemImage: "square.and.pencil")
                }
            } label: {
                Label("Add", systemImage: "plus").font(.headline).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .contentShape(Capsule())
                    .glassCapsule(tint: Theme.accentFill, pressed: false)
            }
            .accessibilityLabel("Add a recipe")
            Button { showingList = true } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "cart").font(.headline).foregroundStyle(Theme.accent)
                        .frame(width: 54, height: 54)
                        .floatingGlass(in: Circle())
                    let open = shopping.items.filter { !$0.checked }.count
                    if open > 0 {
                        Text("\(open)").font(.caption2.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
                            .background(Theme.accentFill, in: Capsule())
                    }
                }
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Shopping list, \(shopping.items.filter { !$0.checked }.count) items to get")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func invite() async {
        if let share = try? await store.familyShare() {
            SharingPresenter.present(share: share, container: store.container)
        } else {
            showingFamilies = true
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted).accessibilityHidden(true)
            TextField("Search recipes, ingredients or cooks", text: $query)
                .focused($searchFocused)
                .onSubmit { if query.isEmpty { searching = false } }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button { query = ""; searching = false; searchFocused = false } label: {
                Text(query.isEmpty ? "Cancel" : "Clear").font(.subheadline).foregroundStyle(Theme.accent)
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(Theme.field, in: Capsule())
        .overlay(Capsule().stroke(Theme.line))
    }

    private var gridTitle: String {
        if !query.isEmpty { return shown.isEmpty ? String(localized: "Nothing matches \"\(query)\"") : String(localized: "Matches for \"\(query)\"") }
        switch (cook, category) {
        case let (c?, k?): return "\(c)'s \(k.rawValue.lowercased())"
        case let (c?, nil): return "\(c)'s recipes"
        case let (nil, k?): return k.rawValue
        default: return String(localized: "All recipes")
        }
    }



    private var cooksRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The cooks").font(.heading(20)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    cookChip(name: nil, label: "Everyone", count: store.recipes.count)
                    ForEach(cooks, id: \.cook) { group in
                        cookChip(name: group.cook, label: group.cook, count: group.recipes.count)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func cookChip(name: String?, label: String, count: Int) -> some View {
        let selected = cook == name
        return Button { cook = name } label: {
            VStack(spacing: 8) {
                Group {
                    if let name {
                        Avatar(name: name, size: 62, ring: selected ? Theme.ring : nil)
                    } else {
                        Circle().fill(Theme.card).frame(width: 62, height: 62)
                            .overlay(AppMark(background: false).padding(12))
                            .overlay(Circle().stroke(selected ? Theme.ring : Theme.line, lineWidth: selected ? 3 : 1).padding(-3))
                    }
                }
                Text(label).font(.footnote.weight(selected ? .bold : .regular)).foregroundStyle(Theme.ink).lineLimit(1)
                Text("\(count)").font(.caption2).foregroundStyle(Theme.muted)
            }
            .frame(width: 78)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label), \(count) recipes")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// A sideways row of larger cards, like a magazine shelf.
    private func carousel(_ title: String, recipes: [Recipe]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.heading(20)).foregroundStyle(Theme.ink)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(recipes) { recipe in
                        NavigationLink(value: recipe) {
                            RecipeCard(recipe: recipe, imageHeight: 190).frame(width: 230)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.horizontal, -20)
            .contentMargins(.horizontal, 20, for: .scrollContent)
        }
    }

    /// Food categories as tabs. Each recipe's category comes from its name and ingredients.
    private var categoryTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryTab(nil, label: "All")
                ForEach(categories) { categoryTab($0, label: $0.rawValue) }
            }
        }
        .padding(.horizontal, -20)
        .contentMargins(.horizontal, 20, for: .scrollContent)
    }

    private func categoryTab(_ value: FoodCategory?, label: String) -> some View {
        let selected = category == value
        return Button { category = value } label: {
            Text(label)
                .font(.subheadline.weight(selected ? .bold : .medium))
                .foregroundStyle(selected ? .white : Theme.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .background(selected ? Theme.accentFill : Theme.card, in: Capsule())
                .overlay(Capsule().stroke(selected ? .clear : Theme.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var recipesGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(gridTitle).font(.heading(20)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            if shown.isEmpty && !query.isEmpty {
                Text("Try another word, an ingredient, or a cook's name.").foregroundStyle(Theme.muted)
            } else if shown.isEmpty {
                VStack(spacing: 10) {
                    AppMark().frame(width: 64, height: 64)
                    Text("No recipes yet").font(.heading(20)).foregroundStyle(Theme.accent)
                    Text("Add the one everyone asks you for.").foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2),
                          alignment: .leading, spacing: 18) {
                    ForEach(shown) { recipe in
                        NavigationLink(value: recipe) {
                            RecipeCard(recipe: recipe).matchedTransitionSource(id: recipe.id, in: zoom)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct RecipeCard: View {
    @EnvironmentObject private var store: CloudStore
    let recipe: Recipe
    var imageHeight: CGFloat = 150
    /// On the All families view: the family it's in, and its video count from that family.
    var family: String? = nil
    var videos: Int? = nil
    /// A copy changed after the one in another family: that family's name.
    var changedFrom: String? = nil

    var body: some View {
        let clips = family == nil ? store.clips(for: recipe.id) : []
        let new = WatchLog.unwatched(clips, myID: store.myID).count
        let videoCount = videos ?? clips.count
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if recipe.picture == nil && !clips.contains(where: { $0.video != nil }) {
                    // No photo yet: the title on a soft plum tile, not the cook's face again.
                    Text(recipe.title)
                        .font(.heading(19, relativeTo: .headline)).foregroundStyle(Theme.accent)
                        .lineLimit(4).minimumScaleFactor(0.8)
                        .padding(14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .background(Theme.wash)
                        .accessibilityHidden(true)
                } else {
                    RecipeImage(photo: recipe.picture, video: clips.first(where: { $0.video != nil })?.video, cookName: recipe.cookName, cookID: recipe.cookID)
                }
            }
                .frame(height: imageHeight)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(alignment: .topLeading) {
                    if new > 0 { Tag(text: String(localized: "\(new) new")).padding(10) }
                }
                .overlay(alignment: .bottomLeading) {
                    if let family {
                        Text(family).font(.caption2.bold()).foregroundStyle(Theme.accent).lineLimit(1)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Theme.ground.opacity(0.92), in: Capsule())
                            .padding(8)
                    }
                }
            Text(recipe.title).font(.heading(17, relativeTo: .headline)).foregroundStyle(Theme.ink).lineLimit(2)
            if let changedFrom {
                Text("Changed from the \(changedFrom) recipe").font(.caption).foregroundStyle(Theme.muted).lineLimit(2)
            }
            HStack(spacing: 6) {
                Avatar(name: recipe.cookName, userID: recipe.cookID, size: 20)
                Text(recipe.cookName).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                Spacer(minLength: 0)
                if videoCount > 0 {
                    Text(videoCount == 1 ? "1 video" : "\(videoCount) videos").font(.caption.bold()).foregroundStyle(Theme.accent)
                        .accessibilityLabel("\(videoCount) videos")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Asks a person who joined by invite what their family calls them.
struct NameSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("What does your family call you?").font(.display(28, relativeTo: .title)).foregroundStyle(Theme.accent)
            TextField("For example, Uncle Dave", text: $name)
                .textContentType(.name)
                .padding(16)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
            Text("It's shown on the recipes and videos you share. You can change it later.").foregroundStyle(Theme.muted)
            Spacer()
            Button("Save") {
                Task { try? await store.rename(me: name.trimmed) }
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(name.trimmed.isEmpty)
        }
        .padding(24)
        .background(Theme.ground)
        .interactiveDismissDisabled()
    }
}

/// Right after joining: the family you're in, who's there, and your name. One button.
struct JoinedSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    private var cooks: [String] {
        var seen: [String] = []
        for recipe in store.recipes where !seen.contains(recipe.cookName) && recipe.cookID != store.myID { seen.append(recipe.cookName) }
        return seen
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("You're in").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
            Text(store.familyTitle).font(.display(30, relativeTo: .title)).foregroundStyle(Theme.ink)
            if !store.people.isEmpty {
                FacePile(names: store.people.map(\.name), size: 40)
            }
            if !store.recipes.isEmpty {
                Text(cooks.isEmpty ? String(localized: "\(store.recipes.count) recipes")
                                   : String(localized: "\(store.recipes.count) recipes from \(ListFormatter.localizedString(byJoining: Array(cooks.prefix(3))))"))
                    .foregroundStyle(Theme.muted)
            }
            Text("What does your family call you?").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                .padding(.top, 8)
            TextField("For example, Uncle Dave", text: $name)
                .textContentType(.name)
                .padding(14)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
            Text("Shown on what you share.").font(.footnote).foregroundStyle(Theme.muted)
            Spacer()
            Button("Done") {
                let chosen = name.trimmed
                if chosen != store.displayName { Task { try? await store.rename(me: chosen) } }
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(name.trimmed.isEmpty)
        }
        .padding(24)
        .background(Theme.ground)
        .presentationDetents([.large])
        .interactiveDismissDisabled(name.trimmed.isEmpty)
        .onAppear { name = store.displayName }
    }
}

/// You and the app: your photo and name, how the app looks, privacy, and deleting what you added.
struct SettingsSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var saving = false
    @State private var error: String?
    @State private var takingPhoto = false
    @State private var choosingPhoto = false
    @State private var photoItem: PhotosPickerItem?
    @ObservedObject private var photos = MemberPhotos.shared
    @ObservedObject private var blocked = BlockList.shared
    @State private var confirmDelete = false
    @State private var closeMine = false
    @State private var deleting = false
    @State private var iconName = UIApplication.shared.alternateIconName ?? ""
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(spacing: 10) {
                        Avatar(name: name.isEmpty ? "?" : name, userID: store.myID, size: 112, ring: Theme.ring)
                        Menu {
                            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                Button("Take a photo") { takingPhoto = true }
                            }
                            Button("Choose a photo") { choosingPhoto = true }
                            if photos.mine != nil {
                                Button("Remove photo", role: .destructive) { Task { await setPhoto(nil) } }
                            }
                        } label: {
                            Text(photos.mine == nil ? "Add a photo" : "Change photo")
                                .font(.subheadline.bold()).foregroundStyle(Theme.accent)
                                .padding(.horizontal, 16).frame(minHeight: 44)
                                .background(Theme.card, in: Capsule())
                                .overlay(Capsule().stroke(Theme.line))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    field(String(localized: "Your name"), text: $name, hint: String(localized: "Shown on every recipe and video you share."))
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Appearance").font(.heading(18)).foregroundStyle(Theme.ink)
                        Picker("Appearance", selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.label).tag($0.rawValue) }
                        }
                        .pickerStyle(.segmented)
                        Text("Dark is easier on the eyes in a dim kitchen.")
                            .font(.callout).foregroundStyle(Theme.muted)
                    }
                    .padding(16)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))


                    VStack(alignment: .leading, spacing: 8) {
                        Text("Private by design").font(.heading(18)).foregroundStyle(Theme.ink)
                        Text("Your family's recipes and videos live in iCloud and are shared only with the people in this family. Zusammen has no servers, ads or tracking. Importing a recipe opens only the web page you paste.")
                            .font(.callout).foregroundStyle(Theme.muted)
                        // The app's own pages, in Safari.
                        Link(destination: SiteLinks.privacy) {
                            Text("Privacy policy").font(.callout.bold()).foregroundStyle(Theme.accent)
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .accessibilityHint("Opens in Safari")
                        Link(destination: SiteLinks.support) {
                            Text("Help and support").font(.callout.bold()).foregroundStyle(Theme.accent)
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .accessibilityHint("Opens in Safari")
                    }
                    .padding(16)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))

                    if !blocked.ids.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Blocked on this iPhone").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                                .accessibilityAddTraits(.isHeader)
                            VStack(spacing: 0) {
                                ForEach(blocked.ids.sorted { blocked.name(of: $0) < blocked.name(of: $1) }, id: \.self) { id in
                                    HStack(spacing: 12) {
                                        Avatar(name: blocked.name(of: id), userID: id, size: 36)
                                        Text(blocked.name(of: id)).foregroundStyle(Theme.ink)
                                        Spacer()
                                        Button("Unblock") {
                                            blocked.remove(id)
                                            Task { try? await store.refresh() }
                                        }
                                        .buttonStyle(TextButtonStyle())
                                    }
                                    .padding(.horizontal, 14).frame(minHeight: 56)
                                    if id != blocked.ids.sorted(by: { blocked.name(of: $0) < blocked.name(of: $1) }).last { Divider().overlay(Theme.line) }
                                }
                            }
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                            Text("They aren't told. Unblocking shows their recipes, videos and notes again.")
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Delete everything I've added").font(.heading(18)).foregroundStyle(Theme.danger)
                        Text("Removes every recipe, photo, question and video you've added, in every family, and takes you out of the families you joined.")
                            .font(.callout).foregroundStyle(Theme.muted)
                        if store.families.contains(where: \.isOwner) {
                            Toggle("Also close the families I started (removes them for everyone)", isOn: $closeMine)
                                .font(.callout).tint(Theme.danger)
                        }
                        Button(role: .destructive) { confirmDelete = true } label: {
                            if deleting { ProgressView() } else { Text("Delete everything") }
                        }
                        .font(.headline).foregroundStyle(Theme.danger).frame(minHeight: 44)
                    }
                    .padding(16)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))

                    if !CloudStore.lastProblem.isEmpty {
                        Button("Copy problem details") { UIPasteboard.general.string = CloudStore.lastProblem }
                            .buttonStyle(SecondaryButtonStyle())
                        Text("The technical details of the last thing that went wrong, to paste into a message to us.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                    Text("Family things (name, people, inviting, the cookbook, leaving or deleting) are under the family's name on home.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .background(Theme.ground)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Everything here takes effect straight away; Done also saves a changed name.
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else {
                        Button("Done") { Task { await save() } }
                    }
                }
            }
            .onAppear {
                name = store.displayName
            }
            .alert("Couldn't save", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
            .confirmationDialog("Delete everything you've added?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) {
                    Task {
                        deleting = true
                        defer { deleting = false }
                        do { try await store.deleteEverything(closeMyFamilies: closeMine); dismiss() }
                        catch { self.error = CloudStore.friendly(error) }
                    }
                }
            } message: {
                Text(closeMine ? String(localized: "This can't be undone. Families you started will be closed for everyone.") : String(localized: "This can't be undone."))
            }
            .photosPicker(isPresented: $choosingPhoto, selection: $photoItem, matching: .images)
            .onChange(of: photoItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        await setPhoto(MediaTools.squareJPEG(image))
                    }
                    photoItem = nil
                }
            }
            .fullScreenCover(isPresented: $takingPhoto) {
                PhotoCamera { image in
                    takingPhoto = false
                    if let image { Task { await setPhoto(MediaTools.squareJPEG(image)) } }
                }
                .ignoresSafeArea()
            }
        }
    }

    private func setPhoto(_ jpeg: Data?) async {
        do {
            try await store.setMyPhoto(jpeg)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func field(_ label: String, text: Binding<String>, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.subheadline.bold())
            TextField(label, text: text)
                .padding(16)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
            Text(hint).font(.footnote).foregroundStyle(Theme.muted)
        }
    }

    private func save() async {
        guard !name.trimmed.isEmpty else { error = String(localized: "Add your name first. It's shown on what you share."); return }
        saving = true
        defer { saving = false }
        do {
            if name.trimmed != store.displayName { try await store.rename(me: name.trimmed) }
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

/// Starting a second family, for example your spouse's side.
struct NewFamilySheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var working = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("For another side of the family, like your in-laws. Each family has its own recipes, videos and people.")
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("For example, The Hale Family", text: $name)
                    .padding(16)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                if let error { Text(error).font(.footnote).foregroundStyle(Theme.danger).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
                Spacer()
                Button {
                    Task { await start() }
                } label: {
                    if working { ProgressView().tint(.white) } else { Text("Start this family") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(name.trimmed.isEmpty || working)
            }
            .padding(20)
            .background(Theme.ground)
            .navigationTitle("Start another family")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func start() async {
        working = true
        defer { working = false }
        do {
            try await store.startFamily(named: name.trimmed)
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

/// Apple's own sheet for inviting people, seeing who's in the family, and leaving it.
@MainActor
enum SharingPresenter {
    private static var delegate: Delegate?

    static func present(share: CKShare, container: CKContainer) {
        let controller = UICloudSharingController(share: share, container: container)
        controller.availablePermissions = [.allowPrivate, .allowReadWrite]
        let delegate = Delegate()
        Self.delegate = delegate
        controller.delegate = delegate
        topController()?.present(controller, animated: true)
    }

    private static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    final class Delegate: NSObject, UICloudSharingControllerDelegate {
        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {}

        func itemTitle(for csc: UICloudSharingController) -> String? {
            csc.share?[CKShare.SystemFieldKey.title] as? String ?? String(localized: "Our family on Zusammen")
        }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            Task { @MainActor in await CloudStore.shared.load() }
        }
    }
}

/// Opens a recipe from the All families view: moves to its family first, then shows the recipe as usual, so
/// everything done there (questions, answers, notes) stays in that family.
struct AllRecipeHost: View {
    @EnvironmentObject private var store: CloudStore
    let item: CloudStore.FamilyRecipe
    /// The family's copy on screen. A recipe in several families switches between them with chips; each copy
    /// keeps its own questions, answers and videos.
    @State private var shown: CloudStore.FamilyRecipe?

    var body: some View {
        let current = shown ?? item
        Group {
            if store.currentFamilyID == current.family.id, store.recipes.contains(where: { $0.id == current.recipe.id }), !store.gathering {
                RecipeView(recipe: store.recipes.first { $0.id == current.recipe.id } ?? current.recipe,
                           copies: item.everywhere.count > 1 ? item.everywhere : []) { shown = $0 }
                    .id(current.id)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.ground)
            }
        }
        .task(id: current.id) {
            while store.gathering { try? await Task.sleep(for: .milliseconds(100)) }
            if store.currentFamilyID != current.family.id { await store.switchTo(current.family) }
        }
    }
}

/// From the All families view, Add asks which family first. Only that family's people will see the recipe.
struct AddWhereSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let onPick: (CloudStore.FamilyRef) -> Void
    @State private var chosen: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add to which family?").font(.display(24, relativeTo: .title2)).foregroundStyle(Theme.ink)
            Text("Only the people in that family will see it. You can copy it to another family later.")
                .foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            ForEach(store.families) { family in
                let picked = chosen == family.id
                Button { chosen = family.id } label: {
                    HStack(spacing: 12) {
                        Image(systemName: picked ? "largecircle.fill.circle" : "circle")
                            .font(.title3).foregroundStyle(picked ? Theme.accent : Theme.muted).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.title(of: family)).font(.headline).foregroundStyle(Theme.ink)
                            Text(family.isOwner ? String(localized: "You started it") : String(localized: "Joined"))
                                .font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .frame(minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: 16).stroke(picked ? Theme.accent : Theme.line, lineWidth: picked ? 2 : 1))
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(picked ? .isSelected : [])
            }
            Spacer(minLength: 0)
            Button("Continue") {
                guard let id = chosen, let family = store.families.first(where: { $0.id == id }) else { return }
                dismiss()
                onPick(family)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(chosen == nil)
        }
        .padding(24)
        .background(Theme.ground)
        .presentationDetents([.medium, .large])
    }
}
