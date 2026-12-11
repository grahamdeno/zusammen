import SwiftUI

extension Notification.Name {
    /// Go back to the family's home screen from anywhere, closing what's open.
    static let zusammenGoHome = Notification.Name("zusammenGoHome")
}

/// What only this phone knows about cooking: how many times I've made each recipe and my note for next time.
/// Kept on the phone; never sent anywhere.
enum CookLog {
    private static let defaults = UserDefaults.standard

    static func timesMade(_ recipeID: String) -> Int {
        (defaults.dictionary(forKey: "timesMade") as? [String: Int])?[recipeID] ?? 0
    }

    @discardableResult
    static func markMade(_ recipeID: String) -> Int {
        var all = defaults.dictionary(forKey: "timesMade") as? [String: Int] ?? [:]
        all[recipeID, default: 0] += 1
        defaults.set(all, forKey: "timesMade")
        return all[recipeID] ?? 1
    }

    static func note(_ recipeID: String) -> String {
        (defaults.dictionary(forKey: "nextTimeNotes") as? [String: String])?[recipeID] ?? ""
    }

    static func setNote(_ text: String, for recipeID: String) {
        var all = defaults.dictionary(forKey: "nextTimeNotes") as? [String: String] ?? [:]
        all[recipeID] = text.trimmed.isEmpty ? nil : text
        defaults.set(all, forKey: "nextTimeNotes")
    }

    static func seen(_ clipID: String) -> Bool {
        (defaults.stringArray(forKey: "seenMade") ?? []).contains(clipID)
    }

    static func markSeen(_ clipIDs: [String]) {
        let all = Set(defaults.stringArray(forKey: "seenMade") ?? []).union(clipIDs)
        defaults.set(Array(all.suffix(500)), forKey: "seenMade")
    }
}

/// After the last step: a small celebration, then sending the cook a photo or video, a private note, and what's next.
struct FinishedView: View {
    @EnvironmentObject private var store: CloudStore
    @ObservedObject private var shopping = ShoppingList.shared
    let recipe: Recipe
    let onDone: () -> Void

    @State private var times = 0
    @State private var note = ""
    @State private var takingPhoto = false
    @State private var recording = false
    @State private var sending = false
    @State private var sent: String?
    @State private var error: String?
    @State private var planned = false
    @State private var madeMine = false
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var iAmCook: Bool { recipe.cookID == store.myID }
    private var audience: String { "Everyone in \(store.familyTitle)" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 10) {
                    AppMark(background: false)
                        .frame(width: 72, height: 72)
                        .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
                        .opacity(appeared || reduceMotion ? 1 : 0)
                    Text("You made it").font(.display(32, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(iAmCook ? recipe.title : "\(recipe.title), from \(recipe.cookName)")
                        .font(.body).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    if times > 0 {
                        Text("\(Rules.ordinal(times)) time making it · only you see this")
                            .font(.footnote).foregroundStyle(Theme.muted)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Theme.paper, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
                .padding(.bottom, 8)

                sendCard
                noteCard

                HStack(spacing: 10) {
                    if !iAmCook {
                        Button(madeMine ? "Saved as yours" : "Make my version") {
                            Task {
                                do { try await store.makeMyVersion(of: recipe); madeMine = true } catch { self.error = CloudStore.friendly(error) }
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(madeMine)
                    }
                    Button(planned ? "On your list" : "Plan it again") {
                        shopping.add(recipe, when: "Soon")
                        planned = true
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(planned)
                }
                if planned {
                    Text("Its ingredients are on your shopping list.").font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.cream)
        .safeAreaInset(edge: .bottom) {
            Button("Back to the family") {
                CookLog.setNote(note, for: recipe.id)
                onDone()
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(Theme.cream)
        }
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            guard times == 0 else { return }
            times = CookLog.markMade(recipe.id)
            note = CookLog.note(recipe.id)
            if reduceMotion { appeared = true } else { withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { appeared = true } }
        }
        .onChange(of: note) { _, text in CookLog.setNote(text, for: recipe.id) }
        .fullScreenCover(isPresented: $takingPhoto) {
            DishCamera { data in
                takingPhoto = false
                if let data { Task { await send(photo: MediaTools.jpeg(data) ?? data) } }
            }
        }
        .fullScreenCover(isPresented: $recording) {
            RecorderView(prompt: iAmCook ? "How \(recipe.title) turned out" : "Show \(recipe.cookName) how it turned out",
                         audience: audience) { url, caption in
                recording = false
                Task { await send(video: url, caption: caption) }
            } onCancel: { recording = false }
        }
        .alert("Couldn't send", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    private var sendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Avatar(name: recipe.cookName, userID: recipe.cookID, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(iAmCook ? "Show the family how it turned out" : "Show \(recipe.cookName) how it turned out")
                        .font(.headline).foregroundStyle(Theme.ink)
                    Text(iAmCook ? "A photo or a short video on your recipe." : "The cook loves seeing this.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
            }
            if let sent {
                Text(sent).font(.callout).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            } else if sending {
                HStack(spacing: 10) { ProgressView(); Text("Sending…").foregroundStyle(Theme.muted) }
                    .frame(minHeight: 50)
            } else {
                HStack(spacing: 10) {
                    Button("Take a photo") { takingPhoto = true }.buttonStyle(PrimaryButtonStyle())
                    Button("Record a video") { recording = true }.buttonStyle(SecondaryButtonStyle())
                }
                Text("Goes on this recipe for everyone in \(store.familyTitle).")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
        }
        .padding(16)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("A note for next time").font(.headline).foregroundStyle(Theme.ink)
            Text("Only on your iPhone. It shows at the top of the recipe next time.")
                .font(.subheadline).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            TextField("For example, more cheese, less salt", text: $note, axis: .vertical)
                .lineLimit(1...4)
                .padding(14)
                .background(Theme.cream, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
        }
        .padding(16)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
    }

    private func send(photo: Data? = nil, video: URL? = nil, caption: String = "") async {
        sending = true
        defer { sending = false }
        do {
            var prepared: URL?
            if let video { prepared = try await MediaTools.prepareClip(video) }
            try await store.postMade(recipe: recipe, photo: photo, video: prepared, caption: caption)
            sent = iAmCook ? "Sent. The family will see it on your recipe."
                : "Sent. \(recipe.cookName) will see it on the recipe and can answer with a video."
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

/// "Made by the family": everyone's photos and videos of this recipe, newest first.
struct MadeRow: View {
    @EnvironmentObject private var store: CloudStore
    let recipe: Recipe
    @State private var open: Clip?

    private var posts: [Clip] { store.made.filter { $0.recipeID == recipe.id } }

    var body: some View {
        if !posts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Made by the family").font(.heading(20)).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(posts) { post in
                            Button { open = post } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    MadeThumb(post: post).frame(width: 140, height: 140)
                                    Text(post.isMadeAnswer ? "\(post.authorName) answered" : post.authorName)
                                        .font(.subheadline.bold()).foregroundStyle(Theme.ink).lineLimit(1)
                                    Text(post.created, format: .relative(presentation: .named))
                                        .font(.caption).foregroundStyle(Theme.muted)
                                }
                                .frame(width: 140, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(post.isMadePhoto ? "Photo" : "Video") from \(post.authorName)")
                        }
                    }
                }
                .scrollClipDisabled()
            }
            .onAppear { CookLog.markSeen(posts.map(\.id)) }
            .sheet(item: $open) { post in MadeViewer(post: post, recipe: recipe) }
        }
    }
}

/// A square picture of a made post: the photo, or a plum tile with a play mark for a video.
struct MadeThumb: View {
    let post: Clip
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Theme.pineFill.opacity(0.12)
            }
            if !post.isMadePhoto {
                Image(systemName: "play.fill").font(.title2).foregroundStyle(.white)
                    .frame(width: 48, height: 48).background(.black.opacity(0.45), in: Circle())
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .task(id: post.id) {
            guard let url = post.video else { return }
            let photo = post.isMadePhoto
            image = await Task.detached { MadeThumb.picture(for: url, photo: photo) }.value
        }
    }

    nonisolated static func picture(for url: URL, photo: Bool) -> UIImage? {
        if photo { return UIImage(contentsOfFile: url.path)?.preparingThumbnail(of: CGSize(width: 420, height: 420)) }
        return MediaTools.thumbnail(url)
    }
}

/// One made post, full size, with Answer with a video for the cook and Remove for whoever posted it.
struct MadeViewer: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let post: Clip
    let recipe: Recipe
    @State private var recording = false
    @State private var confirmRemove = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Group {
                    if let url = post.video {
                        if post.isMadePhoto, let image = UIImage(contentsOfFile: url.path) {
                            Image(uiImage: image).resizable().scaledToFit()
                                .accessibilityLabel("Photo of \(recipe.title) from \(post.authorName)")
                        } else {
                            LoopingPlayer(url: url).aspectRatio(9 / 16, contentMode: .fit)
                        }
                    } else {
                        Text(post.caption).font(.title3)
                    }
                }
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                if post.video != nil, !post.caption.isEmpty {
                    Text(post.caption).font(.body).foregroundStyle(Theme.ink)
                }
                if !post.transcript.isEmpty {
                    Text(post.transcript).font(.callout).foregroundStyle(Theme.muted)
                }
                if let message { Text(message).font(.callout).foregroundStyle(Theme.ink) }
                Spacer(minLength: 0)
                if recipe.cookID == store.myID, post.authorID != store.myID, !post.isMadeAnswer {
                    Button("Answer with a video") { recording = true }.buttonStyle(PrimaryButtonStyle())
                }
                if post.authorID == store.myID {
                    Button("Remove", role: .destructive) { confirmRemove = true }.buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(20)
            .background(Theme.cream)
            .navigationTitle(post.isMadeAnswer ? "\(post.authorName) answered" : "\(post.authorName) made it")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fullScreenCover(isPresented: $recording) {
                RecorderView(prompt: "Answer \(post.authorName)", audience: "Everyone in \(store.familyTitle)") { url, caption in
                    recording = false
                    Task {
                        do {
                            let prepared = try await MediaTools.prepareClip(url)
                            try await store.postMade(recipe: recipe, video: prepared, caption: caption, answering: post)
                            message = "Sent. \(post.authorName) will see it on the recipe."
                        } catch {
                            message = CloudStore.friendly(error)
                        }
                    }
                } onCancel: { recording = false }
            }
            .confirmationDialog("Remove this for everyone?", isPresented: $confirmRemove, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    Task { try? await store.deleteClip(post); dismiss() }
                }
            }
        }
    }
}

/// On home, for the cook: who has made their recipes lately. Disappears once seen.
struct MadeOnHomeCard: View {
    @EnvironmentObject private var store: CloudStore
    let open: (Recipe) -> Void

    struct Item: Identifiable {
        let post: Clip
        let recipe: Recipe
        var id: String { post.id }
    }

    private var fresh: [Item] {
        store.made
            .filter { $0.authorID != store.myID && !CookLog.seen($0.id) && $0.created.timeIntervalSinceNow > -14 * 86400 }
            .compactMap { post in
                guard let recipe = store.recipes.first(where: { $0.id == post.recipeID }), recipe.cookID == store.myID || post.isMadeAnswer else { return nil }
                if post.isMadeAnswer && !store.made.contains(where: { $0.recipeID == post.recipeID && $0.authorID == store.myID }) { return nil }
                return Item(post: post, recipe: recipe)
            }
            .prefix(3)
            .map { $0 }
    }

    var body: some View {
        if !fresh.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(fresh) { item in
                    Button {
                        CookLog.markSeen([item.post.id])
                        open(item.recipe)
                    } label: {
                        HStack(spacing: 12) {
                            MadeThumb(post: item.post).frame(width: 54, height: 54)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.post.isMadeAnswer ? "\(item.post.authorName) answered you on \(item.recipe.title)"
                                     : "\(item.post.authorName) made your \(item.recipe.title)")
                                    .font(.headline).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                                Text("Tap to see it").font(.subheadline).foregroundStyle(Theme.muted)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
        }
    }
}

/// A step's directions with its ingredients, and their amounts, in bold plum; units shown short.
enum StepText {
    static func attributed(_ text: String, ingredients: [String]) -> AttributedString {
        let tidy = Rules.tidyUnits(text)
        var result = AttributedString(tidy)
        for span in Rules.ingredientSpans(in: tidy, ingredients: ingredients) {
            let start = tidy.distance(from: tidy.startIndex, to: span.lowerBound)
            let length = tidy.distance(from: span.lowerBound, to: span.upperBound)
            let lower = result.index(result.startIndex, offsetByCharacters: start)
            let upper = result.index(lower, offsetByCharacters: length)
            result[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
            result[lower..<upper].foregroundColor = Theme.pine
        }
        return result
    }
}
