import CloudKit
import SwiftUI

/// The family button on home: the faces of the people in this family and its name. Opens "Your families".
struct FamilyButton: View {
    @EnvironmentObject private var store: CloudStore
    var showFaces = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                if showFaces, !store.people.isEmpty {
                    HStack(spacing: 6) {
                        FacePile(names: store.people.map(\.name), size: 30)
                        if store.people.count > 4 {
                            Text("+\(store.people.count - 4)").font(.footnote.bold()).foregroundStyle(Theme.muted)
                        }
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(store.familyTitle)
                        .font(.display(30, relativeTo: .largeTitle))
                        .foregroundStyle(Theme.pine)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.down").font(.headline).foregroundStyle(Theme.pine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(store.familyTitle). Your families")
        .accessibilityHint("Switch families, see who's in this one, invite, or start another.")
    }
}

/// "Your families": every family this person is in, with what's in each, plus tidying and starting another.
struct FamiliesSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var path = NavigationPath()
    @State private var empty: [CloudStore.FamilyRef] = []
    @State private var confirmRemoveEmpty = false
    @State private var working = false
    @State private var startingFamily = false
    @State private var error: String?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 0) {
                        ForEach(Array(store.families.enumerated()), id: \.element.id) { index, family in
                            if index > 0 { Divider().padding(.leading, 16) }
                            row(family)
                        }
                    }
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))

                    if !empty.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(empty.count == 1 ? "1 empty family" : "\(empty.count) empty families")
                                .font(.heading(18)).foregroundStyle(Theme.ink)
                            Text("No recipes and no one else in \(empty.count == 1 ? "it" : "them"). Remove \(empty.count == 1 ? "it" : "them") to tidy this list.")
                                .font(.callout).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            Button {
                                confirmRemoveEmpty = true
                            } label: {
                                if working { ProgressView() } else { Text("Remove empty families") }
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(working)
                        }
                        .padding(16)
                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                    }

                    Button("Start another family") { startingFamily = true }
                        .buttonStyle(SecondaryButtonStyle())
                    Text("To join someone else's family, open the invite link they send you.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
            .background(Theme.cream)
            .navigationTitle("Your families")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .navigationDestination(for: String.self) { _ in FamilyScreen(onGone: { path = NavigationPath() }) }
            .task { empty = await store.emptyFamilies() }
            .sheet(isPresented: $startingFamily) { NewFamilySheet() }
            .confirmationDialog(empty.count == 1 ? "Remove 1 empty family?" : "Remove \(empty.count) empty families?",
                                isPresented: $confirmRemoveEmpty, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    Task {
                        working = true
                        defer { working = false }
                        do {
                            _ = try await store.removeEmptyFamilies(empty)
                            empty = await store.emptyFamilies()
                        } catch {
                            self.error = CloudStore.friendly(error)
                        }
                    }
                }
            } message: {
                Text("Only families you started with no recipes and no one else in them. Families with anything in them are kept.")
            }
            .alert("Couldn't remove", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(error ?? "") }
        }
    }

    private func detail(_ family: CloudStore.FamilyRef) -> String {
        if empty.contains(family) { return "Empty: no recipes, no one else" }
        var parts = [family.isOwner ? "You started it" : "Joined"]
        if let counts = store.stats[family.id], counts.count == 2 {
            parts.append(counts[1] == 1 ? "1 person" : "\(counts[1]) people")
            parts.append(counts[0] == 1 ? "1 recipe" : "\(counts[0]) recipes")
        }
        return parts.joined(separator: " · ")
    }

    private func row(_ family: CloudStore.FamilyRef) -> some View {
        let current = family.id == store.currentFamilyID
        return HStack(spacing: 12) {
            Button {
                if !current { Task { await store.switchTo(family); dismiss() } }
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.title(of: family)).font(.headline).foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.leading)
                        Text(detail(family)).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 8)
                    if current {
                        Text("Current").font(.footnote.bold()).foregroundStyle(Theme.pine)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(current ? String(localized: "This family is open now.") : String(localized: "Switches to this family."))
            if current {
                NavigationLink(value: family.id) {
                    Text("Manage").font(.subheadline.bold()).foregroundStyle(Theme.pine)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Manage \(store.title(of: family))")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
}

/// One family: its name, who's in it, inviting, the printed cookbook, and leaving or deleting it.
struct FamilyScreen: View {
    @EnvironmentObject private var store: CloudStore
    var onGone: () -> Void = {}
    @State private var name = ""
    @State private var savingName = false
    @State private var error: String?
    @State private var cookbook: URL?
    @State private var cookbookStyle = Cookbook.Style.modern
    @State private var cookbookPhotos = true
    @State private var cookbookStories = true
    @State private var removing = false

    private var family: CloudStore.FamilyRef? { store.families.first { $0.id == store.currentFamilyID } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section("Name") {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField(store.isOwner ? String(localized: "Family name") : String(localized: "What you call this family"), text: $name)
                            .padding(16)
                            .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                            .submitLabel(.done)
                            .onSubmit { Task { await saveName() } }
                        Text(store.isOwner ? String(localized: "You started this family, so the name you choose is the one everyone sees.")
                             : String(localized: "Only on your iPhone. \(store.familyName.isEmpty ? "The founder's name" : "\"" + store.familyName + "\"") is what everyone else sees."))
                            .font(.footnote).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        if name.trimmed != store.familyTitle, !name.trimmed.isEmpty {
                            Button {
                                Task { await saveName() }
                            } label: {
                                if savingName { ProgressView().tint(.white) } else { Text("Save name") }
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                    }
                }

                section("People") {
                    VStack(spacing: 0) {
                        ForEach(store.people) { person in
                            HStack(spacing: 12) {
                                Avatar(name: person.name, userID: person.id, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(person.id == store.myID ? "\(person.name) (you)" : person.name)
                                        .font(.headline).foregroundStyle(Theme.ink)
                                    if person.isFounder {
                                        Text("Started it").font(.footnote).foregroundStyle(Theme.muted)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 8)
                            .accessibilityElement(children: .combine)
                        }
                        if store.people.isEmpty {
                            Text("No one else yet.").font(.callout).foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                        }
                        if store.isOwner {
                            Text("The family's videos and photos use your iCloud storage, since you started the family.")
                                .font(.footnote).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 8)
                        }
                        Button(store.isOwner ? String(localized: "Invite someone") : String(localized: "Invite or manage people")) { Task { await openSharing() } }
                            .buttonStyle(SecondaryButtonStyle())
                            .padding(.top, 8)
                    }
                }

                section("Cookbook") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("A printed cookbook").font(.headline).foregroundStyle(Theme.ink)
                        Text("A PDF of this family's recipes, made on your iPhone, ready to print or keep. You choose where it goes.")
                            .font(.callout).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Picker("Style", selection: $cookbookStyle) {
                            ForEach(Cookbook.Style.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: cookbookStyle) { cookbook = nil }
                        Toggle("Photos", isOn: $cookbookPhotos).tint(Theme.pineFill).onChange(of: cookbookPhotos) { cookbook = nil }
                        Toggle("Stories", isOn: $cookbookStories).tint(Theme.pineFill).onChange(of: cookbookStories) { cookbook = nil }
                        cookbookButton
                    }
                }

                section(store.isOwner ? "Delete" : "Leave") {
                    NavigationLink {
                        RemoveFamilyScreen(onGone: onGone)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(store.isOwner ? String(localized: "Delete this family") : String(localized: "Leave this family"))
                                    .font(.headline).foregroundStyle(Theme.hearth)
                                Text(store.isOwner ? String(localized: "Removes it and everything in it for everyone")
                                     : String(localized: "Takes it off your iPhone; the family keeps its recipes"))
                                    .font(.footnote).foregroundStyle(Theme.muted)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Theme.muted)
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(Theme.cream)
        .navigationTitle("Family")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { name = store.familyTitle }
        .alert("Something went wrong", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    @ViewBuilder private var cookbookButton: some View {
        if let cookbook {
            ShareLink(item: cookbook) {
                Text("Share or print the cookbook").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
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

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased()).font(.caption.bold()).foregroundStyle(Theme.muted)
                .accessibilityAddTraits(.isHeader)
            content()
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func saveName() async {
        let new = name.trimmed
        guard !new.isEmpty, new != store.familyTitle else { return }
        savingName = true
        defer { savingName = false }
        do {
            if store.isOwner {
                try await store.renameFamily(new)
            } else {
                store.setNickname(new == store.familyName ? "" : new)
            }
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }

    private func openSharing() async {
        do {
            guard let share = try await store.familyShare() else {
                error = String(localized: String(localized: "The family's invite couldn't be found."))
                return
            }
            SharingPresenter.present(share: share, container: store.container)
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

/// Deleting a family I started (type its name to confirm) or leaving one I joined.
struct RemoveFamilyScreen: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    var onGone: () -> Void = {}
    @State private var typed = ""
    @State private var working = false
    @State private var error: String?
    @State private var cookbook: URL?

    private var family: CloudStore.FamilyRef? { store.families.first { $0.id == store.currentFamilyID } }
    private var matches: Bool { Rules.namesMatch(typed, store.familyTitle) }

    var body: some View {
        let contents = store.currentFamilyContents
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if store.isOwner {
                    Text("Delete \(store.familyTitle)?").font(.display(28, relativeTo: .title)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("This removes the family's \(Rules.count(contents.recipes, "recipe")), \(Rules.count(contents.videos, "video")) and its shopping list for all \(Rules.count(contents.people, "person", plural: "people")). It can't be undone.")
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !store.recipes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Want a copy first?").font(.headline)
                            if let cookbook {
                                ShareLink(item: cookbook) {
                                    Text("Share or save the cookbook").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(SecondaryButtonStyle())
                            } else {
                                Button("Make a printed cookbook") {
                                    cookbook = Cookbook.make(title: store.familyTitle, recipes: store.recipes.sorted { $0.title < $1.title },
                                                             steps: store.steps, style: .modern, photos: true, stories: true)
                                }
                                .buttonStyle(SecondaryButtonStyle())
                            }
                        }
                        .padding(16)
                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Type the family's name to confirm").font(.subheadline.bold())
                        TextField(store.familyTitle, text: $typed)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .padding(16)
                            .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("Type \(store.familyTitle) to confirm")
                    }
                    Button {
                        Task { await remove() }
                    } label: {
                        if working { ProgressView().tint(.white) } else { Text("Delete for everyone") }
                    }
                    .buttonStyle(DangerButtonStyle(active: matches))
                    .disabled(!matches || working)
                    Text(matches ? String(localized: "This deletes the family for everyone in it.") : String(localized: "The button turns red once the name matches."))
                        .font(.footnote).foregroundStyle(Theme.muted)
                } else {
                    Text("Leave \(store.familyTitle)?").font(.display(28, relativeTo: .title)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("It disappears from your iPhone. The family keeps its recipes; what you added stays for them unless you delete it first. They can invite you again.")
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        Task { await remove() }
                    } label: {
                        if working { ProgressView().tint(.white) } else { Text("Leave family") }
                    }
                    .buttonStyle(DangerButtonStyle(active: true))
                    .disabled(working)
                }
            }
            .padding(20)
        }
        .background(Theme.cream)
        .navigationTitle(store.isOwner ? String(localized: "Delete this family") : String(localized: "Leave this family"))
        .navigationBarTitleDisplayMode(.inline)
        .alert("Couldn't finish", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    private func remove() async {
        guard let family else { return }
        working = true
        defer { working = false }
        do {
            try await store.removeFamily(family)
            onGone()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

/// A full-width button for deleting or leaving. Gray until it's allowed, then red with white text.
struct DangerButtonStyle: ButtonStyle {
    var active: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(active ? Color.white : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(active ? Theme.hearthFill : Theme.field, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// First steps for a new family, until they're done or hidden.
struct GettingStartedCard: View {
    @EnvironmentObject private var store: CloudStore
    let addRecipe: () -> Void
    let invite: () -> Void
    let ask: (Recipe) -> Void
    @AppStorage("gettingStartedHiddenFamilies") private var hiddenFor = ""

    private var addedRecipe: Bool { store.recipes.contains { $0.cookID == store.myID } }
    private var invited: Bool { store.people.count > 1 || (store.stats[store.currentFamilyID]?.last ?? 1) > 1 }
    private var asked: Bool { store.clips.contains { $0.authorID == store.myID } }
    private var someoneElses: Recipe? {
        store.recipes.filter { $0.cookID != store.myID }.sorted { $0.created > $1.created }.first
    }
    private var done: Int { [addedRecipe, invited, asked].filter { $0 }.count }
    private var hidden: Bool { hiddenFor.split(separator: "\n").contains(Substring(store.currentFamilyID)) }

    var shouldShow: Bool { done < 3 && !hidden }

    /// The next thing to do, on one line, with its button.
    private var next: (title: String, action: String?, run: () -> Void)? {
        if !addedRecipe { return (String(localized: "Next: add your first recipe"), "Add", addRecipe) }
        if !invited { return (String(localized: "Next: invite your family"), "Invite", invite) }
        if !asked {
            if let recipe = someoneElses { return (String(localized: "Next: ask the cook about a step"), "Ask", { ask(recipe) }) }
            return (String(localized: "Next: ask about a step, once someone else adds a recipe"), nil, {})
        }
        return nil
    }

    var body: some View {
        if shouldShow, let next {
            HStack(spacing: 10) {
                Text("\(done) of 3").font(.subheadline.bold()).foregroundStyle(Theme.pine)
                Text(next.title).font(.subheadline).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if let action = next.action {
                    Button(action: next.run) {
                        Text(action).font(.subheadline.bold()).foregroundStyle(Theme.pine)
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    hiddenFor = (hiddenFor.split(separator: "\n").map(String.init) + [store.currentFamilyID]).joined(separator: "\n")
                } label: {
                    Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hide getting started")
            }
            .padding(.leading, 14).padding(.vertical, 2)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Getting started, \(done) of 3 done")
        }
    }

    private func item(_ title: String, done: Bool, action: String?, note: String? = nil, run: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(done ? Theme.pine : Theme.line)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).strikethrough(done).font(.body).foregroundStyle(done ? Theme.muted : Theme.ink)
                if let note, !done { Text(note).font(.footnote).foregroundStyle(Theme.muted) }
            }
            Spacer()
            if !done, let action {
                Button(action: run) {
                    Text(action).font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .background(Theme.pineFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(done ? String(localized: "\(title), done") : title)
    }
}
