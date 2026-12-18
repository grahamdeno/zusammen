import SwiftUI

extension Notification.Name {
    /// Go back to the family's home screen from anywhere, closing what's open.
    static let zusammenGoHome = Notification.Name("zusammenGoHome")
    /// Open a recipe by its ID (from a notification).
    static let zusammenOpenRecipe = Notification.Name("zusammenOpenRecipe")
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
    var onBack: (() -> Void)? = nil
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
    @State private var taken: Data?
    @State private var pendingVideo: (video: URL, caption: String)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var iAmCook: Bool { recipe.cookID == store.myID }
    private var audience: String { String(localized: "Everyone in \(store.familyTitle)") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero
                VStack(alignment: .leading, spacing: 14) {
                    sendArea
                    noteCard
                    HStack(spacing: 18) {
                        if !iAmCook {
                            Button(madeMine ? String(localized: "Saved as yours") : String(localized: "Make my version")) {
                                Task {
                                    do { try await store.makeMyVersion(of: recipe); madeMine = true } catch { self.error = CloudStore.friendly(error) }
                                }
                            }
                            .disabled(madeMine)
                            .buttonStyle(TextButtonStyle())
                        }
                        Button(planned ? String(localized: "On your shopping list") : String(localized: "Add to list again")) {
                            shopping.add(recipe, when: "Soon")
                            planned = true
                        }
                        .disabled(planned)
                        .buttonStyle(TextButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .ignoresSafeArea(edges: .top)
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.cream)
        .safeAreaInset(edge: .bottom) {
            Button {
                CookLog.setNote(note, for: recipe.id)
                onDone()
            } label: {
                Text("Done").font(.headline).foregroundStyle(Theme.pine)
                    .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .background(Theme.cream)
        }
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            guard times == 0 else { return }
            times = max(CookLog.timesMade(recipe.id), 1)
            note = CookLog.note(recipe.id)
            if reduceMotion { appeared = true } else { withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { appeared = true } }
        }
        .onChange(of: note) { _, text in CookLog.setNote(text, for: recipe.id) }
        .fullScreenCover(isPresented: $takingPhoto) {
            DishCamera { data in
                takingPhoto = false
                if let data { taken = MediaTools.jpeg(data) ?? data }
            }
        }
        .fullScreenCover(isPresented: $recording) {
            RecorderView(prompt: iAmCook ? String(localized: "How \(recipe.title) turned out") : String(localized: "Show \(recipe.cookName) how it turned out"),
                         audience: audience) { url, caption in
                recording = false
                Task { await send(video: url, caption: caption) }
            } onCancel: { recording = false }
        }
        .alert("Couldn't send", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    /// The photo you just took fills the top; before that, the recipe's own photo, or a plum field with the mark.
    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let taken, let image = UIImage(data: taken) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if let url = recipe.dishPhoto, let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(colors: [Theme.pineFill, Theme.pineDeep], startPoint: .top, endPoint: .bottom)
                        AppMark(background: false).frame(width: 96, height: 96)
                            .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
                            .opacity(appeared || reduceMotion ? 1 : 0)
                            .padding(.bottom, 60)
                    }
                }
            }
            .frame(height: 380)
            .frame(maxWidth: .infinity)
            .clipped()
            .accessibilityHidden(true)
            LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                .frame(height: 380)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("You made it").font(.display(34, relativeTo: .largeTitle))
                    .accessibilityAddTraits(.isHeader)
                Text((iAmCook ? recipe.title : String(localized: "\(recipe.title), from \(recipe.cookName)"))
                     + (times > 0 ? String(localized: " · your \(Rules.ordinal(times)) time") : ""))
                    .font(.body)
            }
            .foregroundStyle(.white)
            .padding(20)
        }
        .frame(height: 380)
        .overlay(alignment: .topLeading) {
            if let onBack {
                Button(action: onBack) {
                    Label("Last step", systemImage: "chevron.left")
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(minHeight: 44)
                        .floatingGlass(in: Capsule(), smoky: true)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.leading, 16).padding(.top, 100)
            }
        }
    }

    @ViewBuilder private var sendArea: some View {
        if let sent {
            Text(sent).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        } else if sending {
            HStack(spacing: 10) { ProgressView(); Text("Sending…").foregroundStyle(Theme.muted) }.frame(minHeight: 52)
        } else if let pendingVideo {
            Text("Your video didn't send.").font(.subheadline).foregroundStyle(Theme.muted)
            Button("Try sending again") { Task { await send(video: pendingVideo.video, caption: pendingVideo.caption) } }
                .buttonStyle(PrimaryButtonStyle())
        } else if taken != nil {
            Button("Share with the family") {
                Task { await send(photo: taken) }
            }
            .buttonStyle(PrimaryButtonStyle())
            Text(iAmCook ? String(localized: "On your recipe for everyone in \(store.familyTitle).")
                 : String(localized: "On the recipe for everyone in \(store.familyTitle). \(recipe.cookName) will be told."))
                .font(.subheadline).foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            HStack(spacing: 18) {
                Button("Retake") { takingPhoto = true }.buttonStyle(TextButtonStyle())
                Button("Video instead") { taken = nil; recording = true }.buttonStyle(TextButtonStyle())
            }
        } else {
            Text(iAmCook ? String(localized: "Show the family how it turned out.") : String(localized: "\(recipe.cookName) would love to see how it turned out."))
                .font(.body).foregroundStyle(Theme.ink)
            Button("Take a photo") { takingPhoto = true }
                .buttonStyle(PrimaryButtonStyle())
            Button("Record a video instead") { recording = true }
                .buttonStyle(TextButtonStyle())
        }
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
        if let video { pendingVideo = (video, caption) }
        do {
            var prepared: URL?
            if let video { prepared = try await MediaTools.prepareClip(video) }
            try await store.postMade(recipe: recipe, photo: photo, video: prepared, caption: caption)
            pendingVideo = nil
            sent = iAmCook ? String(localized: "Sent. The family will see it on your recipe.")
                : String(localized: "Sent. \(recipe.cookName) will see it on the recipe and can answer with a video.")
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
                                    Text(post.isMadeAnswer ? String(localized: "\(post.authorName) answered") : post.authorName)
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
            .navigationTitle(post.isMadeAnswer ? String(localized: "\(post.authorName) answered") : String(localized: "\(post.authorName) made it"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fullScreenCover(isPresented: $recording) {
                RecorderView(prompt: String(localized: "Answer \(post.authorName)"), audience: String(localized: "Everyone in \(store.familyTitle)")) { url, caption in
                    recording = false
                    Task {
                        do {
                            let prepared = try await MediaTools.prepareClip(url)
                            try await store.postMade(recipe: recipe, video: prepared, caption: caption, answering: post)
                            message = String(localized: String(localized: "Sent. \(post.authorName) will see it on the recipe."))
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
                                Text(item.post.isMadeAnswer ? String(localized: "\(item.post.authorName) answered you on \(item.recipe.title)")
                                     : String(localized: "\(item.post.authorName) made your \(item.recipe.title)"))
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
