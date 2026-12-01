import AVKit
import PhotosUI
import SwiftUI

/// A step's video volley: full-screen vertical clips you swipe through, oldest first, with ask and reply.
struct StepVolleyView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    let step: Step

    @State private var activeID: String?
    @State private var chooseSource = false
    @State private var recording = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var pickingFromLibrary = false
    @State private var draft: URL?
    @State private var writingText = false

    private var clips: [Clip] { Rules.volley(store.clips, stepID: step.id) }
    private var iAmCook: Bool { recipe.cookID == store.myID }

    private var actionTitle: String {
        if clips.isEmpty { return iAmCook ? "Show how you do this" : "Ask \(recipe.cookName) about this step" }
        return iAmCook ? "Answer" : "Reply"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if clips.isEmpty {
                VStack(spacing: 12) {
                    Text("No videos on this step yet.").font(.title3.bold())
                    Text(iAmCook ? "Record yourself doing it, so the family can see how." : "Stuck here? Ask \(recipe.cookName) to show you.")
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(.white)
                .padding(32)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(clips) { clip in
                            ClipPage(clip: clip, isCook: clip.authorID == recipe.cookID, isActive: activeID == clip.id)
                                .containerRelativeFrame([.horizontal, .vertical])
                                .id(clip.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $activeID)
                .ignoresSafeArea()
                .onAppear { activeID = activeID ?? clips.last?.id }
            }

            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Step \(step.position) · \(recipe.title)").font(.footnote.bold())
                        Text(step.text).font(.callout).lineLimit(3)
                    }
                    Spacer()
                    Button("Close") { dismiss() }
                        .font(.headline)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(.black.opacity(0.45))

                Spacer()

                VStack(spacing: 10) {
                    Button(actionTitle) { chooseSource = true }
                        .buttonStyle(PrimaryButtonStyle())
                    Text("Everyone in \(store.familyName.isEmpty ? "your family" : store.familyName) will see it.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.85))
                }
                .padding(16)
                .background(.black.opacity(0.45))
            }
        }
        .confirmationDialog(actionTitle, isPresented: $chooseSource, titleVisibility: .visible) {
            if CameraRecorder.isAvailable {
                Button("Record a video") { recording = true }
            }
            Button("Choose a video") { pickingFromLibrary = true }
            Button("Write a note instead") { writingText = true }
        }
        .fullScreenCover(isPresented: $recording) {
            CameraRecorder { url in
                recording = false
                if let url { draft = url }
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $pickingFromLibrary, selection: $libraryItem, matching: .videos)
        .onChange(of: libraryItem) { _, item in
            Task {
                if let movie = try? await item?.loadTransferable(type: PickedMovie.self) { draft = movie.url }
                libraryItem = nil
            }
        }
        .sheet(item: Binding(get: { draft.map(DraftClip.init) }, set: { if $0 == nil { draft = nil } })) { item in
            SendClipSheet(recipe: recipe, step: step, video: item.url) { draft = nil }
        }
        .sheet(isPresented: $writingText) {
            SendClipSheet(recipe: recipe, step: step, video: nil) { writingText = false }
        }
        .onChange(of: clips.count) { _, _ in activeID = clips.last?.id }
    }
}

private struct DraftClip: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// One full-screen clip. Plays when it's the page on screen, pauses otherwise.
struct ClipPage: View {
    let clip: Clip
    let isCook: Bool
    let isActive: Bool
    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let player {
                VideoPlayer(player: player)
                    .accessibilityLabel("Video from \(clip.authorName)")
            } else if clip.video != nil {
                ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(clip.caption)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(isCook ? "\(clip.authorName) answered" : "\(clip.authorName) asked")
                    .font(.headline)
                if clip.video != nil, !clip.caption.isEmpty {
                    Text(clip.caption).font(.body)
                }
                Text(clip.created.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote).opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(16)
            .padding(.bottom, 130)
            .shadow(radius: 4)
        }
        .onAppear {
            if player == nil, let url = clip.video { player = AVPlayer(url: url) }
            if isActive { player?.play() }
        }
        .onChange(of: isActive) { _, active in
            if active { player?.play() } else { player?.pause() }
        }
        .onDisappear { player?.pause() }
    }
}

/// Confirms who will see the clip, adds an optional caption, and sends it.
struct SendClipSheet: View {
    @EnvironmentObject private var store: CloudStore
    let recipe: Recipe
    let step: Step
    let video: URL?
    let onDone: () -> Void
    @State private var caption = ""
    @State private var sending = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Step \(step.position): \(step.text)").font(.callout)
                }
                Section {
                    TextField(video == nil ? "Your note" : "Caption (optional)", text: $caption, axis: .vertical)
                        .lineLimit(2...6)
                } footer: {
                    Text("Everyone in \(store.familyName.isEmpty ? "your family" : store.familyName) will see this. Videos are up to 90 seconds.")
                }
                if let error {
                    Section { Text(error).foregroundStyle(Theme.hearth) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(video == nil ? "Write a note" : "Send video")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { onDone() } }
                ToolbarItem(placement: .confirmationAction) {
                    if sending { ProgressView() } else {
                        Button("Send") { Task { await send() } }
                            .disabled(video == nil && caption.trimmed.isEmpty)
                    }
                }
            }
        }
        .interactiveDismissDisabled(sending)
    }

    private func send() async {
        sending = true
        defer { sending = false }
        do {
            var prepared: URL?
            if let video { prepared = try await MediaTools.prepareClip(video) }
            try await store.addClip(recipeID: recipe.id, stepID: step.id, video: prepared, caption: caption.trimmed)
            onDone()
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

struct QuestionsView: View {
    @EnvironmentObject private var store: CloudStore
    @State private var open: Step?

    var body: some View {
        let waiting = Rules.waitingSteps(recipes: store.recipes, steps: store.steps, clips: store.clips, myID: store.myID)
        List {
            Section {
                ForEach(waiting) { step in
                    if let recipe = store.recipes.first(where: { $0.id == step.recipeID }),
                       let last = Rules.volley(store.clips, stepID: step.id).last {
                        Button { open = step } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(recipe.title) · Step \(step.position)").font(.headline).foregroundStyle(Theme.ink)
                                Text("\(last.authorName) is waiting on you").font(.subheadline).foregroundStyle(Theme.muted)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            } footer: {
                Text("Answer whenever it suits you. Your answer stays on the step for the whole family.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.cream)
        .navigationTitle("Questions for you")
        .fullScreenCover(item: $open) { step in
            if let recipe = store.recipes.first(where: { $0.id == step.recipeID }) {
                StepVolleyView(recipe: recipe, step: step).environmentObject(store)
            }
        }
    }
}
