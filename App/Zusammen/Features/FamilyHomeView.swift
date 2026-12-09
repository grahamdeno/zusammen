import CloudKit
import PhotosUI
import SwiftUI
import UIKit

struct FamilyHomeView: View {
    @EnvironmentObject private var store: CloudStore
    @State private var addingRecipe = false
    @State private var showingProfile = false
    @State private var askName = false
    @State private var cook: String?
    @State private var category: FoodCategory?
    @AppStorage("simpleMode") private var simpleMode = false
    @State private var query = ""
    @State private var path = NavigationPath()
    @State private var startingFamily = false
    @State private var showingList = false
    @State private var following: CookSession?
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

    private func videoCount(_ recipe: Recipe) -> Int { store.clips.filter { $0.recipeID == recipe.id }.count }

    private var talkedAbout: [Recipe] {
        store.recipes.filter { videoCount($0) > 0 }.sorted { videoCount($0) > videoCount($1) }.prefix(8).map { $0 }
    }

    private var newest: [Recipe] {
        Array(store.recipes.sorted { $0.created > $1.created }.prefix(8))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    if store.isOffline {
                        Text("You're offline. You're seeing the last copy on this iPhone; new videos and changes will wait.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                    }
                    searchField
                    if query.isEmpty, !waiting.isEmpty { questionsCard }
                    ForEach(store.cooking.filter { $0.cookID != store.myID }) { session in
                        if let recipe = store.recipes.first(where: { $0.id == session.recipeID }) {
                            Button { following = session } label: {
                                HStack(spacing: 12) {
                                    Avatar(name: session.cookName, userID: session.cookID, size: 40, ring: Theme.gold)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(session.cookName) is cooking \(recipe.title)").font(.headline).foregroundStyle(Theme.ink)
                                        Text("Step \(session.step) · tap to follow along").font(.subheadline).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                }
                                .padding(14)
                                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.gold.opacity(0.6)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if !cooks.isEmpty { cooksRow }
                    if !simpleMode, query.isEmpty, store.recipes.count >= 3, cook == nil, category == nil {
                        carousel("New in the family", recipes: newest)
                        if talkedAbout.count >= 2 { carousel("Most talked about", recipes: talkedAbout) }
                    }
                    if !simpleMode, categories.count > 1 { categoryTabs }
                    recipesGrid
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
            }
            .background(Theme.cream.ignoresSafeArea())
            .refreshable { try? await store.refresh() }
            .navigationDestination(for: Recipe.self) { RecipeView(recipe: $0) }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Button("Add a recipe") { addingRecipe = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 6)
            }
            .sheet(isPresented: $addingRecipe) { RecipeEditor(editing: nil) }
            .sheet(isPresented: $showingProfile) { ProfileSheet() }
            .sheet(isPresented: $askName) { NameSheet() }
            .sheet(isPresented: $startingFamily) { NewFamilySheet() }
            .sheet(isPresented: $showingList) { ShoppingView() }
            .fullScreenCover(item: $following) { session in
                if let recipe = store.recipes.first(where: { $0.id == session.recipeID }) {
                    CookAlongView(recipe: recipe, following: session).environmentObject(store)
                }
            }
            .onAppear { askName = store.displayName.trimmed.isEmpty }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Menu {
                    ForEach(store.families) { family in
                        Button {
                            Task { await store.switchTo(family) }
                        } label: {
                            if family.id == store.currentFamilyID {
                                Label(store.title(of: family), systemImage: "checkmark")
                            } else {
                                Text(store.title(of: family))
                            }
                        }
                    }
                    Divider()
                    Button("Rename this family") { showingProfile = true }
                    Button("Start another family") { startingFamily = true }
                    Text("To join another family, open the invite link they send you.")
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(store.familyTitle)
                            .font(.display(34))
                            .foregroundStyle(Theme.pine)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.down")
                            .font(.headline.bold())
                            .foregroundStyle(Theme.pine.opacity(0.7))
                    }
                }
                .accessibilityLabel("\(store.familyTitle). Switch family")
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.muted)
            }
            Spacer()
            Button { showingList = true } label: {
                ZStack(alignment: .topTrailing) {
                    Circle().fill(Theme.paper).frame(width: 46, height: 46)
                        .overlay(Image(systemName: "cart").font(.headline).foregroundStyle(Theme.pine))
                        .overlay(Circle().stroke(Theme.line))
                    let open = shopping.items.filter { !$0.checked }.count
                    if open > 0 {
                        Text("\(open)").font(.caption2.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
                            .background(Theme.pineFill, in: Capsule())
                    }
                }
            }
            .accessibilityLabel("Plan and shop, \(shopping.items.filter { !$0.checked }.count) items to get")
            Button { showingProfile = true } label: {
                Avatar(name: store.displayName.isEmpty ? "?" : store.displayName, userID: store.myID, size: 46)
            }
            .accessibilityLabel("Your profile and family settings")
        }
        .padding(.top, 12)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted).accessibilityHidden(true)
            TextField("Search recipes, ingredients or cooks", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Text("Clear").font(.subheadline).foregroundStyle(Theme.pine).contentShape(Rectangle())
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(Theme.field, in: Capsule())
        .overlay(Capsule().stroke(Theme.line))
    }

    private var gridTitle: String {
        if !query.isEmpty { return shown.isEmpty ? "Nothing matches \"\(query)\"" : "Matches for \"\(query)\"" }
        switch (cook, category) {
        case let (c?, k?): return "\(c)'s \(k.rawValue.lowercased())"
        case let (c?, nil): return "\(c)'s recipes"
        case let (nil, k?): return k.rawValue
        default: return "All recipes"
        }
    }

    private var subtitle: String {
        let r = store.recipes.count, v = store.clips.count
        return "\(r) \(r == 1 ? "recipe" : "recipes") · \(v) \(v == 1 ? "video" : "videos")"
    }

    private var questionsCard: some View {
        NavigationLink {
            QuestionsView()
        } label: {
            HStack(spacing: 14) {
                FacePile(names: waiting.compactMap { Rules.volley(store.clips, stepID: $0.id).last?.authorName }, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(waiting.count == 1 ? "1 question for you" : "\(waiting.count) questions for you")
                        .font(.heading(19, relativeTo: .headline))
                    Text("Answer whenever it suits you").font(.subheadline).opacity(0.9)
                }
                Spacer()
                Text("Open").font(.subheadline.bold())
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(Theme.pineFill, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var cooksRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The cooks").font(.heading(20)).foregroundStyle(Theme.ink)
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
                        Avatar(name: name, size: 62, ring: selected ? Theme.gold : nil)
                    } else {
                        Circle().fill(Theme.paper).frame(width: 62, height: 62)
                            .overlay(AppMark(background: false).padding(12))
                            .overlay(Circle().stroke(selected ? Theme.gold : Theme.line, lineWidth: selected ? 3 : 1).padding(-3))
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
                .foregroundStyle(selected ? .white : Theme.pine)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .background(selected ? Theme.pineFill : Theme.paper, in: Capsule())
                .overlay(Capsule().stroke(selected ? .clear : Theme.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var recipesGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(gridTitle).font(.heading(20)).foregroundStyle(Theme.ink)
            if shown.isEmpty {
                VStack(spacing: 10) {
                    AppMark().frame(width: 64, height: 64)
                    Text("No recipes yet").font(.heading(20)).foregroundStyle(Theme.pine)
                    Text("Add the one everyone asks you for.").foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 16))
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                    ForEach(shown) { recipe in
                        NavigationLink(value: recipe) { RecipeCard(recipe: recipe) }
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

    var body: some View {
        let clips = store.clips.filter { $0.recipeID == recipe.id }.sorted { $0.created > $1.created }
        let new = WatchLog.unwatched(clips, myID: store.myID).count
        VStack(alignment: .leading, spacing: 8) {
            RecipeImage(photo: recipe.picture, video: clips.first(where: { $0.video != nil })?.video, cookName: recipe.cookName, cookID: recipe.cookID)
                .frame(height: imageHeight)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(alignment: .topLeading) {
                    if new > 0 { Tag(text: "\(new) new").padding(10) }
                }
            Text(recipe.title).font(.heading(17, relativeTo: .headline)).foregroundStyle(Theme.ink).lineLimit(2)
            HStack(spacing: 6) {
                Avatar(name: recipe.cookName, userID: recipe.cookID, size: 20)
                Text(recipe.cookName).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                Spacer(minLength: 0)
                if !clips.isEmpty {
                    Text("\(clips.count) ▶︎").font(.caption.bold()).foregroundStyle(Theme.pine)
                        .accessibilityLabel("\(clips.count) videos")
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
            Text("What does your family call you?").font(.display(28, relativeTo: .title)).foregroundStyle(Theme.pine)
            TextField("For example, Uncle Dave", text: $name)
                .textContentType(.name)
                .padding(16)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
            Text("It's shown on the recipes and videos you share. You can change it later.").foregroundStyle(Theme.muted)
            Spacer()
            Button("Save") {
                Task { try? await store.rename(me: name.trimmed) }
                Notifications.ask()
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(name.trimmed.isEmpty)
        }
        .padding(24)
        .background(Theme.cream)
        .interactiveDismissDisabled()
    }
}

/// Your name, the family's name, and who's in the family.
struct ProfileSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var family = ""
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
    @State private var cookbook: URL?
    @State private var iconName = UIApplication.shared.alternateIconName ?? ""
    @State private var cookbookStyle = Cookbook.Style.modern
    @State private var cookbookPhotos = true
    @State private var cookbookStories = true
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue
    @AppStorage("darkTone") private var darkTone = Theme.DarkTone.plum.rawValue
    @AppStorage("simpleMode") private var simpleMode = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(spacing: 10) {
                        Avatar(name: name.isEmpty ? "?" : name, userID: store.myID, size: 112, ring: Theme.gold)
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
                                .font(.subheadline.bold()).foregroundStyle(Theme.pine)
                                .padding(.horizontal, 16).frame(minHeight: 44)
                                .background(Theme.paper, in: Capsule())
                                .overlay(Capsule().stroke(Theme.line))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    field("Your name", text: $name, hint: "Shown on every recipe and video you share.")
                    if store.isOwner {
                        field("Family name", text: $family, hint: "You started this family, so you can rename it.")
                    } else {
                        field("What you call this family", text: $family,
                              hint: "Only on your iPhone. \(store.familyName.isEmpty ? "The founder" : "\"" + store.familyName + "\"") is the name everyone else sees.")
                    }
                    Button(store.isOwner ? "Invite or manage family" : "See who's in the family") {
                        Task { await openSharing() }
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Appearance").font(.heading(18)).foregroundStyle(Theme.ink)
                        Picker("Appearance", selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.label).tag($0.rawValue) }
                        }
                        .pickerStyle(.segmented)
                        Text("Dark is easier on the eyes in a dim kitchen.")
                            .font(.callout).foregroundStyle(Theme.muted)
                        Text("App icon").font(.subheadline.bold()).padding(.top, 4)
                        Picker("App icon", selection: $iconName) {
                            Text("Lilac").tag("")
                            Text("Deep plum").tag("AppIcon-DeepPlum")
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: iconName) { _, name in
                            UIApplication.shared.setAlternateIconName(name.isEmpty ? nil : name)
                        }
                        Text("Lilac switches to deep plum when your iPhone's home screen is dark.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                        Text("Dark color").font(.subheadline.bold()).padding(.top, 4)
                        Picker("Dark color", selection: $darkTone) {
                            ForEach(Theme.DarkTone.allCases) { Text($0.label).tag($0.rawValue) }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(16)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Simple mode", isOn: $simpleMode).font(.headline).tint(Theme.pineFill)
                        Text("Bigger text and a calmer home screen with just the recipes. Good for anyone who finds the app busy.")
                            .font(.callout).foregroundStyle(Theme.muted)
                    }
                    .padding(16)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("A printed cookbook").font(.heading(18)).foregroundStyle(Theme.ink)
                        Text("Makes a PDF of this family's recipes on your iPhone, ready to print or keep. You choose where it goes.")
                            .font(.callout).foregroundStyle(Theme.muted)
                        Picker("Style", selection: $cookbookStyle) {
                            ForEach(Cookbook.Style.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: cookbookStyle) { cookbook = nil }
                        Toggle("Photos", isOn: $cookbookPhotos).tint(Theme.pineFill).onChange(of: cookbookPhotos) { cookbook = nil }
                        Toggle("Stories", isOn: $cookbookStories).tint(Theme.pineFill).onChange(of: cookbookStories) { cookbook = nil }
                        if let cookbook {
                            ShareLink(item: cookbook) { Text("Share or print the cookbook") }
                                .buttonStyle(SecondaryButtonStyle())
                        } else {
                            Button("Make the cookbook") {
                                cookbook = Cookbook.make(title: store.familyTitle, recipes: store.recipes.sorted { $0.title < $1.title },
                                                         steps: store.steps, style: cookbookStyle,
                                                         photos: cookbookPhotos, stories: cookbookStories)
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(store.recipes.isEmpty)
                        }
                    }
                    .padding(16)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Private by design").font(.heading(18)).foregroundStyle(Theme.ink)
                        Text("Your family's recipes and videos live in iCloud and are shared only with the people in this family. Zusammen has no servers, ads or tracking. Importing a recipe opens only the web page you paste.")
                            .font(.callout).foregroundStyle(Theme.muted)
                    }
                    .padding(16)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))

                    if !blocked.ids.isEmpty {
                        HStack {
                            Text(blocked.ids.count == 1 ? "1 person blocked" : "\(blocked.ids.count) people blocked")
                                .font(.subheadline)
                            Spacer()
                            Button("Unblock all") {
                                blocked.ids.forEach { blocked.remove($0) }
                                Task { try? await store.refresh() }
                            }
                            .font(.subheadline.bold()).frame(minHeight: 44)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Delete everything").font(.heading(18)).foregroundStyle(Theme.hearth)
                        Text("Removes every recipe, photo, question and video you've added, in every family, and takes you out of the families you joined.")
                            .font(.callout).foregroundStyle(Theme.muted)
                        if store.families.contains(where: \.isOwner) {
                            Toggle("Also close the families I started (removes them for everyone)", isOn: $closeMine)
                                .font(.callout).tint(Theme.hearth)
                        }
                        Button(role: .destructive) { confirmDelete = true } label: {
                            if deleting { ProgressView() } else { Text("Delete everything") }
                        }
                        .font(.headline).foregroundStyle(Theme.hearth).frame(minHeight: 44)
                    }
                    .padding(16)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))

                    if let error { Text(error).foregroundStyle(Theme.hearth) }
                }
                .padding(20)
            }
            .background(Theme.cream)
            .navigationTitle("You and your family")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else {
                        Button("Save") { Task { await save() } }
                    }
                }
            }
            .onAppear {
                name = store.displayName
                family = store.familyTitle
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
                Text(closeMine ? "This can't be undone. Families you started will be closed for everyone." : "This can't be undone.")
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
        guard !name.trimmed.isEmpty else { error = "Add your name first. It's shown on what you share."; return }
        guard !family.trimmed.isEmpty else { error = "Add a family name first."; return }
        saving = true
        defer { saving = false }
        do {
            // The family name first: it's quick, and a slow name change across every family shouldn't hold it up.
            if store.isOwner {
                if family.trimmed != store.familyName { try await store.renameFamily(family.trimmed) }
            } else if family.trimmed != store.familyTitle {
                store.setNickname(family.trimmed == store.familyName ? "" : family.trimmed)
            }
            if name.trimmed != store.displayName { try await store.rename(me: name.trimmed) }
            dismiss()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }

    private func openSharing() async {
        do {
            guard let share = try await store.familyShare() else {
                error = "The family's invite couldn't be found."
                return
            }
            SharingPresenter.present(share: share, container: store.container)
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
        VStack(alignment: .leading, spacing: 18) {
            Text("Start another family").font(.display(28, relativeTo: .title)).foregroundStyle(Theme.pine)
            Text("For another side of the family, like your in-laws. Each family has its own recipes, videos and people.")
                .foregroundStyle(Theme.muted)
            TextField("For example, The Hale Family", text: $name)
                .padding(16)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
            if let error { Text(error).font(.footnote).foregroundStyle(Theme.hearth).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
            Spacer()
            Button {
                Task {
                    working = true
                    defer { working = false }
                    do {
                        try await store.startFamily(named: name.trimmed)
                        dismiss()
                    } catch {
                        self.error = CloudStore.friendly(error)
                    }
                }
            } label: {
                if working { ProgressView().tint(.white) } else { Text("Start this family") }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(name.trimmed.isEmpty || working)
            Button { dismiss() } label: {
                Text("Cancel").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
        }
        .padding(24)
        .background(Theme.cream)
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
            csc.share?[CKShare.SystemFieldKey.title] as? String ?? "Our family on Zusammen"
        }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            Task { @MainActor in await CloudStore.shared.load() }
        }
    }
}
