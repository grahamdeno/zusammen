import AVFoundation
import SwiftUI

/// How far the current clip has played, 0 to 1.
@MainActor
final class PlaybackTicker: ObservableObject {
    @Published var progress: Double = 0
}

/// Fills the current clip's bar as it plays; the only view that watches progress.
struct ProgressSegment: View {
    @ObservedObject var ticker: PlaybackTicker
    /// 1 for clips already seen, 0 for ones ahead, nil for the clip playing now.
    let fixed: CGFloat?

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(.white.opacity(0.3))
                .overlay(alignment: .leading) {
                    Capsule().fill(.white).frame(width: geo.size.width * (fixed ?? CGFloat(ticker.progress)))
                }
        }
        .frame(height: 3)
    }
}

/// Plays one clip at a time, reports progress, and tells the view when a clip ends.
@MainActor
final class PlaybackController: ObservableObject {
    /// Progress lives in its own object, watched only by the thin bars at the top. If it were published here, the whole
    /// player would redraw ten times a second while a video plays, and its ••• menu would lose taps (Delete needed two
    /// or three tries while playing, 2026-12-20).
    let ticker = PlaybackTicker()
    var progress: Double {
        get { ticker.progress }
        set { ticker.progress = newValue }
    }
    @Published var isPlaying = false
    @Published var rate: Float = 1

    let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    var onEnd: (() -> Void)?

    init() {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self, let item = self.player.currentItem else { return }
                let total = item.duration.seconds
                self.progress = total.isFinite && total > 0 ? min(1, time.seconds / total) : 0
            }
        }
    }

    func load(_ url: URL?) {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        progress = 0
        guard let url else {
            player.replaceCurrentItem(with: nil)
            isPlaying = false
            return
        }
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isPlaying = false
                self?.progress = 1
                self?.onEnd?()
            }
        }
        play()
    }

    var ended: Bool { progress >= 0.999 && !isPlaying }

    func play() {
        // At the end, play again from the start.
        if ended { player.seek(to: .zero); progress = 0 }
        player.playImmediately(atRate: rate)
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func toggle() { isPlaying ? pause() : play() }

    func cycleRate() {
        rate = rate == 1 ? 1.5 : (rate == 1.5 ? 2 : 1)
        if isPlaying { player.rate = rate }
    }

    func stop() {
        pause()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }
}

/// A step's video volley, in the style of a video walkie-talkie: full screen, one clip after another,
/// starting from the first one you haven't seen, with a big button to reply right away.
struct StepVolleyView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    let step: Step

    @StateObject private var playback = PlaybackController()
    @State private var index = 0
    @State private var started = false
    @State private var recording = false
    @State private var primer = false
    @State private var writing = false
    @State private var editing: Clip?
    @State private var confirmDelete: Clip?
    @State private var sending = false
    @State private var error: String?
    @State private var showCaptions = true
    @State private var suggestion: String?
    @State private var confirmBlock: Clip?
    @State private var unsent: (video: URL?, caption: String)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Hidden clips stay visible to the cook and to whoever posted them.
    private var clips: [Clip] {
        let isAsker = store.asker(ofStep: step.id, recipe: recipe) == store.myID
        return Rules.volley(store.clips, stepID: step.id).filter { !$0.hidden || iAmCook || isAsker || $0.authorID == store.myID }
    }
    private var live: Recipe { store.recipes.first { $0.id == recipe.id } ?? recipe }
    private var canPost: Bool { iAmCook || !live.questionsOff }
    private var iAmCook: Bool { recipe.cookID == store.myID }
    private var current: Clip? { clips.indices.contains(index) ? clips[index] : nil }
    private var audience: String { String(localized: "Everyone in \(store.familyTitle)") }

    private func who(_ clip: Clip) -> String {
        guard clip.authorID == recipe.cookID else { return "\(clip.authorName) asked" }
        let earlierQuestion = clips.contains { $0.authorID != recipe.cookID && $0.created < clip.created }
        return earlierQuestion ? String(localized: "\(clip.authorName) answered") : String(localized: "\(clip.authorName) showed how")
    }

    /// A play control inside the glass group.
    private func glyph(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.subheadline.bold())
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private var replyTitle: String {
        if clips.isEmpty { return iAmCook ? String(localized: "Show how") : String(localized: "Ask \(recipe.cookName)") }
        return iAmCook ? String(localized: "Answer") : String(localized: "Reply")
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let clip = current {
                stage(clip)
            } else {
                emptyState
            }

            VStack(spacing: 0) {
                topBar
                Spacer()
                bottomBar
            }
        }
        .statusBarHidden()
        // Swipe down anywhere to close, like a photo; ✕ does the same.
        .simultaneousGesture(
            DragGesture(minimumDistance: 30).onEnded { drag in
                if drag.translation.height > 120, abs(drag.translation.width) < 100 { dismiss() }
            }
        )
        .onAppear(perform: start)
        .sheet(isPresented: $primer) {
            RecordPrimer(cookName: recipe.cookName, iAmCook: iAmCook, position: step.position, audience: store.familyTitle) {
                primer = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { recording = true }
            } writeInstead: {
                primer = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { writing = true }
            }
        }
        .onDisappear { playback.stop() }
        .onChange(of: clips.count) { old, new in
            if new > old, started { show(new - 1) }
        }
        .fullScreenCover(isPresented: $recording) {
            RecorderView(prompt: String(localized: "Step \(step.position): \(step.text)"), audience: audience) { url, caption in
                recording = false
                Task { await send(video: url, caption: caption) }
            } onCancel: {
                recording = false
            }
        }
        .sheet(isPresented: $writing) {
            NoteSheet(title: String(localized: "Write a note"), text: "", audience: audience) { text in
                writing = false
                Task { await send(video: nil, caption: text) }
            } onCancel: { writing = false }
        }
        .sheet(item: $editing) { clip in
            NoteSheet(title: clip.video == nil ? "Edit note" : "Edit caption", text: clip.caption, audience: audience) { text in
                editing = nil
                Task { try? await store.updateCaption(clip, to: text) }
            } onCancel: { editing = nil }
        }
        .sheet(item: Binding(get: { suggestion.map(SuggestionBox.init) }, set: { if $0 == nil { suggestion = nil } })) { box in
            DirectionsSuggestionSheet(current: step.text, suggested: box.text) { text in
                suggestion = nil
                act { try await store.updateStepText(step, to: text, recipe: live) }
            } onDismiss: { suggestion = nil }
        }
        .confirmationDialog("Block \(confirmBlock?.authorName ?? "")?", isPresented: Binding(get: { confirmBlock != nil }, set: { if !$0 { confirmBlock = nil } }), titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                if let clip = confirmBlock { Task { await store.block(clip.authorID, name: clip.authorName) } }
            }
        } message: {
            Text("You won't see their videos, notes or recipes on this iPhone. They aren't told. You can unblock them in Settings.")
        }
        .confirmationDialog("Delete this video?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }), titleVisibility: .visible) {
            Button("Delete for everyone", role: .destructive) {
                if let clip = confirmDelete { Task { try? await store.deleteClip(clip) } }
            }
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func stage(_ clip: Clip) -> some View {
        ZStack {
            if clip.video != nil {
                PlayerLayerView(player: playback.player).ignoresSafeArea()
                if showCaptions, !clip.transcript.isEmpty {
                    VStack {
                        Spacer()
                        ScrollView {
                            Text(clip.transcript)
                                .font(.title3.weight(.semibold))
                                .shadow(color: .black.opacity(0.8), radius: 5)
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                        }
                        .frame(maxHeight: 110)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 220)
                    }
                    .accessibilityHidden(true)
                }
            } else {
                LinearGradient(colors: [Theme.accentFill, Theme.accentDeep], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                Text("“\(clip.caption)”")
                    .font(.display(30, relativeTo: .title))
                    .foregroundStyle(Theme.onAccent)
                    .multilineTextAlignment(.center)
                    .padding(36)
            }
            // Tap the picture to pause or play. Previous and Next are buttons below.
            if clip.video != nil {
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { playback.toggle() }
                    .padding(.vertical, 140)
                if !playback.isPlaying {
                    Image(systemName: playback.ended ? "arrow.counterclockwise" : "play.fill")
                        .font(.system(size: 34, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 84, height: 84)
                        .floatingGlass(in: Circle(), smoky: true)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(clip.authorName) \(clip.authorID == recipe.cookID ? "answered" : "asked"). \(clip.caption) \(clip.transcript)")
        .accessibilityAction(named: "Next") { show(index + 1) }
        .accessibilityAction(named: "Previous") { show(index - 1) }
        .accessibilityAction(named: playback.isPlaying ? "Pause" : (playback.ended ? "Play again" : "Play")) { playback.toggle() }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Avatar(name: recipe.cookName, userID: recipe.cookID, size: 84, ring: Theme.ring)
            Text(iAmCook ? String(localized: "Show the family how you do this") : String(localized: "Ask \(recipe.cookName) about this step"))
                .font(.display(26, relativeTo: .title)).multilineTextAlignment(.center)
            Text(iAmCook ? String(localized: "Record yourself doing it. It stays on this step for everyone.") : String(localized: "Record a short question. \(recipe.cookName) answers when it suits them, and the answer stays on this step."))
                .multilineTextAlignment(.center).opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(32)
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            if clips.count > 1 {
                HStack(spacing: 4) {
                    ForEach(clips.indices, id: \.self) { i in
                        ProgressSegment(ticker: playback.ticker, fixed: segmentFill(i))
                    }
                }
                .accessibilityHidden(true)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("STEP \(step.position) · \(recipe.title.uppercased())").font(.caption.bold()).opacity(0.85)
                    Text(step.text).font(.heading(17, relativeTo: .headline)).lineLimit(2)
                }
                .shadow(color: .black.opacity(0.6), radius: 4)
                Spacer()
                Button { dismiss() } label: {
                    Text("Close").font(.headline).padding(.horizontal, 16).frame(minHeight: 44)
                        .floatingGlass(in: Capsule(), smoky: true)
                        .contentShape(Capsule())
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
    }

    /// Nil means "the clip playing now": its bar follows the ticker.
    private func segmentFill(_ i: Int) -> CGFloat? {
        if i < index { return 1 }
        if i > index { return 0 }
        return current?.video == nil ? 1 : nil
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            if let clip = current {
                HStack(spacing: 6) {
                    if clip.pinned { Tag(text: String(localized: "Watch this first"), color: Theme.accentFill) }
                    if clip.hidden { Tag(text: String(localized: "Hidden from the family"), color: Color(white: 0.3)) }
                    Spacer(minLength: 0)
                }
                if clip.video != nil, !clip.caption.isEmpty {
                    Text(clip.caption).font(.body).frame(maxWidth: .infinity, alignment: .leading)
                        .shadow(color: .black.opacity(0.6), radius: 4)
                }
            }
            if let unsent, !sending, error != nil {
                Button {
                    Task { await send(video: unsent.video, caption: unsent.caption) }
                } label: {
                    Text("Couldn't send your video. Try again").font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .background(Theme.dangerFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            if let error { Text(error).font(.footnote).foregroundStyle(.white) }
            if !canPost {
                Text("\(live.cookName) has turned questions off for this recipe.").font(.footnote).opacity(0.9)
            }

            // Row 1: who and when, then the play controls together in one glass group.
            if let clip = current {
                HStack(alignment: .center, spacing: 10) {
                    Avatar(name: clip.authorName, userID: clip.authorID, size: 36, ring: clip.authorID == recipe.cookID ? Theme.ring : nil)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(who(clip)).font(.subheadline.bold()).lineLimit(1)
                        Text("\(index + 1) of \(clips.count) · " + clip.created.formatted(.relative(presentation: .named)))
                            .font(.caption).opacity(0.85).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 0) {
                        if clips.count > 1 {
                            glyph("backward.fill", label: "Previous", enabled: index > 0) { show(index - 1) }
                        }
                        if clip.video != nil {
                            glyph(playback.isPlaying ? "pause.fill" : (playback.ended ? "arrow.counterclockwise" : "play.fill"),
                                  label: playback.isPlaying ? "Pause" : (playback.ended ? String(localized: "Play again") : "Play"), enabled: true) { playback.toggle() }
                        }
                        if clips.count > 1 {
                            glyph("forward.fill", label: "Next", enabled: index < clips.count - 1) { show(index + 1) }
                        }
                        Menu {
                            if clip.video != nil {
                                Button("Speed: \(rateLabel)") { playback.cycleRate() }
                                if !clip.transcript.isEmpty {
                                    Button(showCaptions ? String(localized: "Hide captions") : String(localized: "Show captions")) { showCaptions.toggle() }
                                }
                            }
                            if canPost { Button("Write instead") { writing = true } }

                        if clip.authorID == store.myID {
                            Button(clip.video == nil ? "Edit note" : "Edit caption") { editing = clip }
                            Button("Delete", role: .destructive) { confirmDelete = clip }
                        }
                        if iAmCook {
                            Button(clip.pinned ? "Unpin" : String(localized: "Pin as Watch this first")) { act { try await store.pin(clip, recipe: live) } }
                            Button(clip.hidden ? String(localized: "Show on this step") : String(localized: "Hide from this step")) { act { try await store.setHidden(clip, hidden: !clip.hidden, recipe: live) } }
                            if clip.authorID == store.myID, clip.video != nil {
                                Button("Replace this take") {
                                    act { try await store.setHidden(clip, hidden: true, recipe: live) }
                                    playback.pause()
                                    recording = true
                                }
                            }
                        } else if store.asker(ofStep: step.id, recipe: live) == store.myID {
                            Button(clip.hidden ? String(localized: "Keep on this step") : String(localized: "Don't keep on this step")) {
                                act { try await store.setHidden(clip, hidden: !clip.hidden, recipe: live) }
                            }
                        }
                        if clip.authorID != store.myID {
                            Button("Report") { Report.compose(what: String(localized: "a video on \(live.title), step \(step.position)"), by: clip.authorName, in: store.familyTitle) }
                            Button("Block \(clip.authorName)", role: .destructive) { confirmBlock = clip }
                        }
                        } label: {
                            Image(systemName: "ellipsis").font(.headline)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel("More")
                    }
                    .floatingGlass(in: Capsule(), smoky: true)
                }
            }

            // Thank-yous are one line, not pages.
            let thanked = Rules.thanks(store.clips, stepID: step.id)
            if !thanked.isEmpty, index == clips.count - 1 {
                Text(thanked.count == 1 ? String(localized: "\(thanked[0].authorName) said thanks")
                                        : String(localized: "\(thanked.map(\.authorName).joined(separator: ", ")) said thanks"))
                    .font(.subheadline).foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Row 2: Thanks once the cook has answered you, and the one reply.
            HStack(spacing: 10) {
            if Rules.canThank(store.clips, stepID: step.id, cookID: recipe.cookID, myID: store.myID), !sending {
                Button {
                    Task {
                        do { try await store.sayThanks(recipeID: recipe.id, stepID: step.id); error = nil }
                        catch { self.error = CloudStore.friendly(error) }
                    }
                } label: {
                    Text("Thanks").font(.headline).foregroundStyle(.white)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 22).frame(minHeight: 54)
                        .contentShape(Capsule())
                        .floatingGlass(in: Capsule(), smoky: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Tells \(recipe.cookName) thanks, without a video"))
            }
            Button {
                playback.pause()
                beginRecording()
            } label: {
                HStack(spacing: 10) {
                    if sending {
                        ProgressView().tint(.white)
                    } else {
                        Circle().fill(Theme.record).frame(width: 14, height: 14)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .accessibilityHidden(true)
                    }
                    Group {
                        if sending { SendingLabel(meter: store.upload) } else { Text(replyTitle) }
                    }
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .contentShape(Capsule())
                .glassCapsule(tint: Theme.accentFill, pressed: false)
            }
            .buttonStyle(.plain)
            .disabled(!canPost || sending)
            .opacity(canPost ? 1 : 0.4)
            .accessibilityHint("Records a video")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
    }

    /// A round control with a symbol and, when there's room, a word under it.
    private func playerButton(_ word: String, symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.subheadline.bold())
                if !word.isEmpty { Text(word).font(.subheadline.bold()) }
            }
            .padding(.horizontal, 14).frame(minWidth: 44, minHeight: 44)
            .floatingGlass(in: Capsule(), smoky: true)
            .contentShape(Capsule())
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(word.isEmpty ? (symbol.hasPrefix("backward") ? "Previous" : "Next") : word)
    }

    private var rateLabel: String {
        playback.rate == 1 ? "1×" : (playback.rate == 1.5 ? "1.5×" : "2×")
    }

    // MARK: Behavior

    private func start() {
        playback.onEnd = { [clips, reduceMotion] in
            // With Reduce Motion on, stay on the clip that ended instead of moving on by itself.
            if !reduceMotion, index < clips.count - 1 { show(index + 1) }
        }
        let firstNew = clips.firstIndex { $0.authorID != store.myID && !WatchLog.isWatched($0.id) }
        let pinned = clips.firstIndex { $0.pinned }
        show(firstNew ?? pinned ?? 0)
        started = true
        // A step with nothing on it yet: go straight to the camera.
        if clips.isEmpty, canPost {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { beginRecording() }
        }
    }

    /// The camera, after one plain screen the first time (before Apple's camera and microphone prompts).
    private func beginRecording() {
        if RecordPrimer.isNeeded { primer = true } else { recording = true }
    }

    private func show(_ newIndex: Int) {
        guard clips.indices.contains(newIndex) else { return }
        index = newIndex
        let clip = clips[newIndex]
        WatchLog.markWatched(clip.id)
        playback.load(clip.video)
    }

    private func send(video: URL?, caption: String) async {
        sending = true
        defer { sending = false }
        // Kept until it goes through, so a failed send never loses what was recorded.
        unsent = (video, caption)
        do {
            var prepared: URL?
            if let video { prepared = try await MediaTools.prepareClip(video) }
            let clipID = try await store.addClip(recipeID: recipe.id, stepID: step.id, video: prepared, caption: caption)
            error = nil
            unsent = nil
            // Asked here, when it's obviously useful: so you hear when they answer.
            Notifications.ask()
            if let prepared, let clipID {
                Task { await makeCaptions(clipID: clipID, video: prepared) }
            }
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }

    /// Captions on the phone, then, for the cook, an offer of clearer wording for the step.
    private func makeCaptions(clipID: String, video: URL) async {
        guard let transcript = await Transcriber.transcribe(video) else { return }
        await store.setTranscript(clipID: clipID, text: transcript)
        if iAmCook, Transcriber.canDraftDirections,
           let draft = await Transcriber.draftDirections(step: step.text, transcript: transcript) {
            playback.pause()
            suggestion = draft
        }
    }

    private func act(_ work: @escaping () async throws -> Void) {
        Task {
            do { try await work(); error = nil } catch { self.error = error.localizedDescription }
        }
    }
}

/// The cook sees the step as it is and a clearer version drafted from what they said, and decides.
struct DirectionsSuggestionSheet: View {
    let current: String
    @State var suggested: String
    let onAccept: (String) -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("From what you said in your video, this step could say more. Nothing changes unless you save it.")
                        .foregroundStyle(Theme.muted)
                    Text("Now").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                    Text(current).padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                    Text("Suggested (you can edit it)").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.accent)
                    TextField("Suggested wording", text: $suggested, axis: .vertical)
                        .lineLimit(3...10)
                        .padding(14)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                    Text("Drafted on this iPhone. Nothing was sent anywhere.").font(.footnote).foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
            .background(Theme.ground)
            .navigationTitle("Clearer directions?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not now") { onDismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onAccept(suggested.trimmed) }.disabled(suggested.trimmed.isEmpty)
                }
            }
        }
    }
}

private struct SuggestionBox: Identifiable {
    let text: String
    var id: String { text }
}

/// Writing or editing a short note or caption.
struct NoteSheet: View {
    let title: String
    @State var text: String
    let audience: String
    let onSave: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Type here", text: $text, axis: .vertical)
                    .lineLimit(3...8)
                    .padding(14)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                Text("\(audience) will see this.").font(.footnote).foregroundStyle(Theme.muted)
                Spacer()
            }
            .padding(20)
            .background(Theme.ground)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { onCancel() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(text.trimmed) }.disabled(text.trimmed.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct QuestionsView: View {
    @EnvironmentObject private var store: CloudStore
    @State private var open: Step?

    var body: some View {
        let waiting = Rules.waitingSteps(recipes: store.recipes, steps: store.steps, clips: store.clips, myID: store.myID)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Answer whenever it suits you. Your answer stays on the step for the whole family.")
                    .foregroundStyle(Theme.muted)
                ForEach(waiting) { step in
                    if let recipe = store.recipes.first(where: { $0.id == step.recipeID }),
                       let last = Rules.volley(store.clips, stepID: step.id).last {
                        Button { open = step } label: {
                            HStack(spacing: 14) {
                                Avatar(name: last.authorName, userID: last.authorID, size: 48)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(last.authorName) asked about step \(step.position)").font(.headline).foregroundStyle(Theme.ink)
                                    Text(recipe.title).font(.subheadline).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Text("Answer").font(.subheadline.bold()).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(minHeight: 36)
                                    .background(Theme.accentFill, in: Capsule())
                            }
                            .padding(14)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .background(Theme.ground)
        .navigationTitle("Questions for you")
        .fullScreenCover(item: $open) { step in
            if let recipe = store.recipes.first(where: { $0.id == step.recipeID }) {
                StepVolleyView(recipe: recipe, step: step).environmentObject(store)
            }
        }
    }
}

/// One plain screen before the first video, so Apple's camera and microphone prompts make sense.
struct RecordPrimer: View {
    let cookName: String
    let iAmCook: Bool
    let position: Int
    let audience: String
    let onContinue: () -> Void
    let writeInstead: () -> Void

    /// Shown only until the camera and microphone have been asked about once.
    static var isNeeded: Bool {
        AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined
            || AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "video.fill").font(.title).foregroundStyle(Theme.accent)
                .frame(width: 72, height: 72).background(Theme.wash, in: Circle())
                .accessibilityHidden(true)
            Text(iAmCook ? String(localized: "Show how with a short video") : String(localized: "Ask \(cookName) with a short video"))
                .font(.display(28, relativeTo: .title)).foregroundStyle(Theme.ink)
            Text("Next, your iPhone asks to use the camera and microphone. Your video goes only to the people in \(audience), and stays on step \(position) for them.")
                .foregroundStyle(Theme.muted)
            Label("Camera and microphone for the video", systemImage: "camera").foregroundStyle(Theme.ink)
            Label("Speech, to write captions on this iPhone", systemImage: "captions.bubble").foregroundStyle(Theme.ink)
            Spacer()
            Button("Continue", action: onContinue).buttonStyle(PrimaryButtonStyle())
            Button("Write instead", action: writeInstead).buttonStyle(TextButtonStyle()).frame(maxWidth: .infinity)
        }
        .padding(24)
        .background(Theme.ground)
        .presentationDetents([.large])
    }
}

/// "Sending… 40%": the only view that follows upload progress.
struct SendingLabel: View {
    @ObservedObject var meter: UploadMeter

    var body: some View {
        Text(meter.progress.map { String(localized: "Sending… \(Int($0 * 100))%") } ?? String(localized: "Sending…"))
    }
}
