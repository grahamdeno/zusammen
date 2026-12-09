import SwiftUI
import UIKit
import UserNotifications

/// Following a recipe at the counter: the step you're on is large and bright, every other step is dimmed.
/// The screen stays awake while this view is open.
struct CookAlongView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let recipe: Recipe
    /// Set when following someone else's cook; their current step is where this opens.
    var following: CookSession? = nil

    @State private var current = 0
    @State private var sessionID: String?
    @State private var openStep: Step?
    @State private var timerEnd: Date?
    @State private var timerLabel = ""
    @State private var added: Set<String> = []
    @State private var showIngredients = false
    @State private var viewportHeight: CGFloat = 640
    @State private var gettingReady = true
    @State private var readied: Set<String> = []
    @StateObject private var handsFree = HandsFree()
    @ObservedObject private var servings = Servings.shared

    private var steps: [Step] { Rules.steps(store.steps, recipeID: recipe.id) }

    var body: some View {
        NavigationStack {
            Group {
            if gettingReady && following == nil && !recipe.ingredients.isEmpty {
                getReady
            } else {
            GeometryReader { geo in
                let _ = updateViewport(geo.size.height)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            // Room above the first step and below the last, so every step can sit in the middle.
                            Color.clear.frame(height: geo.size.height * 0.35)
                            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                                row(step, index: index)
                                    .id(step.id)
                                    .onTapGesture { go(to: index) }
                            }
                            Color.clear.frame(height: geo.size.height * 0.5)
                        }
                        .padding(.horizontal, 20)
                    }
                    // One flick, one step: swipe up for the next step, down for the one before.
                    .scrollDisabled(true)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 24)
                            .onEnded { value in
                                let dy = value.predictedEndTranslation.height
                                if dy < -60 { go(to: current + 1) } else if dy > 60 { go(to: current - 1) }
                            }
                    )
                    .onChange(of: current) { _, index in center(index, proxy: proxy, animated: !reduceMotion) }
                    .onAppear { center(current, proxy: proxy, animated: false) }
                }
            }
            }
            }
            .tickFeedback(added)
            .safeAreaInset(edge: .top) {
                if following == nil && !(gettingReady && !recipe.ingredients.isEmpty) && !steps.isEmpty {
                    TimelineView(.everyMinute) { context in
                        let left = steps.indices.filter { $0 >= current }.reduce(0) { $0 + Rules.stepMinutes(steps[$1].text) }
                        let ready = context.date.addingTimeInterval(TimeInterval(left * 60))
                        HStack {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Ready at").font(.caption).foregroundStyle(.white.opacity(0.85))
                                Text(ready, style: .time).font(.heading(24)).foregroundStyle(.white)
                            }
                            Spacer()
                            Text("Step \(current + 1) of \(steps.count)\nabout \(left) min to go")
                                .font(.caption).multilineTextAlignment(.trailing).foregroundStyle(.white.opacity(0.9))
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .glassBar(tint: Theme.pineFill)
                        .padding(.horizontal, 16).padding(.top, 4)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Ready at \(ready.formatted(date: .omitted, time: .shortened)), about \(left) minutes to go")
                    }
                }
            }
            .background(Theme.cream)
            .navigationTitle(following.map { "Following \($0.cookName)" } ?? recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(handsFree.isListening ? "Stop hands-free" : "Hands-free (voice)") { toggleHandsFree() }
                        if !recipe.ingredients.isEmpty { Button("Ingredients") { showIngredients = true } }
                        Button("Read this step aloud") { if steps.indices.contains(current) { handsFree.read(steps[current].text) } }
                    } label: {
                        Text(handsFree.isListening ? "Listening" : "More").font(.subheadline.bold())
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                if handsFree.isListening || handsFree.problem != nil {
                    Text(handsFree.problem ?? "Listening on this iPhone. Say \"next\", \"back\", \"read it\" or \"timer\".")
                        .font(.footnote.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(handsFree.problem == nil ? Theme.pineFill : Theme.hearthFill)
                }
            }
            .safeAreaInset(edge: .bottom) { controls }
            .sheet(isPresented: $showIngredients) { ingredientsSheet }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if let following {
                current = Rules.clampStep(following.step - 1, count: steps.count)
            } else {
                Task { sessionID = await store.startCooking(recipe) }
                CookingLive.start(title: recipe.title, state: liveState)
            }
        }
        .onDisappear {
            handsFree.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            if let sessionID { Task { await store.updateCooking(sessionID: sessionID, step: current + 1, done: true) } }
            CookingLive.end()
        }
        .onChange(of: current) { _, index in
            if let sessionID { Task { await store.updateCooking(sessionID: sessionID, step: index + 1) } }
            if following == nil { CookingLive.update(liveState) }
        }
        .onChange(of: timerEnd) { _, _ in
            if following == nil { CookingLive.update(liveState) }
        }
        .fullScreenCover(item: $openStep) { step in
            StepVolleyView(recipe: recipe, step: step).environmentObject(store)
        }
        .accessibilityAction(named: "Next step") { go(to: current + 1) }
        .accessibilityAction(named: "Previous step") { go(to: current - 1) }
    }

    /// Before step 1: everything the recipe needs, scaled, as a checklist to set out.
    private var getReady: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Get ready").font(.display(32, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
                Text("Set these out before step 1.").foregroundStyle(Theme.muted)
                ServingsPicker(recipeID: recipe.id)
                VStack(spacing: 0) {
                    ForEach(recipe.ingredients, id: \.self) { original in
                        let line = Rules.scaled(original, by: servings.factor(recipe.id))
                        let done = readied.contains(original)
                        let parts = Rules.splitAmount(line)
                        Button {
                            if done { readied.remove(original) } else { readied.insert(original) }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle").contentTransition(.symbolEffect(.replace))
                                    .font(.title3)
                                    .foregroundStyle(done ? Theme.pine : Theme.muted.opacity(0.6))
                                    .contentTransition(.symbolEffect(.replace))
                                (Text(parts.amount.isEmpty ? "" : parts.amount + "  ").bold().foregroundColor(Theme.pine)
                                 + Text(parts.item).foregroundColor(done ? Theme.muted : Theme.ink))
                                    .strikethrough(done, color: Theme.muted)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(line)
                        .accessibilityValue(done ? "Set out" : "Not yet")
                        Divider()
                    }
                }
                .padding(.horizontal, 16)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                .tickFeedback(readied)
                Button("Start with step 1") { gettingReady = false }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 6)
                Text(readied.count == recipe.ingredients.count ? "Everything is out." : "You can start any time; nothing here is required.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            .padding(20)
        }
    }

    private func toggleHandsFree() {
        if handsFree.isListening {
            handsFree.stop()
            return
        }
        handsFree.onCommand = { command in
            switch command {
            case .next: go(to: current + 1)
            case .back: go(to: current - 1)
            case .read: if steps.indices.contains(current) { handsFree.read(steps[current].text) }
            case .timer:
                if steps.indices.contains(current), let minutes = Rules.minutes(in: steps[current].text), timerEnd == nil {
                    startTimer(minutes: minutes, step: steps[current])
                }
            }
        }
        Task { await handsFree.start() }
    }

    private func updateViewport(_ height: CGFloat) {
        guard abs(height - viewportHeight) > 1 else { return }
        DispatchQueue.main.async { viewportHeight = height }
    }

    private func center(_ index: Int, proxy: ScrollViewProxy, animated: Bool) {
        guard steps.indices.contains(index) else { return }
        let id = steps[index].id
        if animated {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { proxy.scrollTo(id, anchor: .center) }
        } else {
            proxy.scrollTo(id, anchor: .center)
        }
    }

    /// Every ingredient with its amount, to gather before starting.
    private var ingredientsSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ServingsPicker(recipeID: recipe.id).padding(.bottom, 8)
                    ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { _, original in
                        let line = Rules.scaled(original, by: servings.factor(recipe.id))
                        let key = "gather|" + original
                        let done = added.contains(key)
                        let parts = Rules.splitAmount(line)
                        Button {
                            if done { added.remove(key) } else { added.insert(key) }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle").contentTransition(.symbolEffect(.replace))
                                    .font(.title3).foregroundStyle(done ? Theme.pine : Theme.muted.opacity(0.6))
                                (Text(parts.amount.isEmpty ? "" : parts.amount + "  ").bold().foregroundColor(Theme.pine)
                                 + Text(parts.item).foregroundColor(done ? Theme.muted : Theme.ink))
                                    .strikethrough(done, color: Theme.muted)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(line)
                        .accessibilityValue(done ? "Have it" : "Not yet")
                        Divider().overlay(Theme.line)
                    }
                }
                .padding(20)
            }
            .background(Theme.cream)
            .navigationTitle("Ingredients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showIngredients = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func row(_ step: Step, index: Int) -> some View {
        if index == current {
            currentCard(step)
        } else {
            HStack(alignment: .top, spacing: 14) {
                Text("\(step.position)")
                    .font(.heading(20, relativeTo: .title))
                    .foregroundStyle(Theme.pine)
                    .frame(minWidth: 28)
                Text(step.text)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(4)
                Spacer(minLength: 0)
            }
            .padding(12)
            .opacity(0.35)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Step \(step.position). \(step.text)")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Makes this the current step")
        }
    }

    /// The step you're on. A long step scrolls inside its card, so nothing is cut off; a flick outside the card
    /// still moves between steps.
    private func currentCard(_ step: Step) -> some View {
        let content = currentContent(step)
        return HStack(alignment: .top, spacing: 14) {
            Text("\(step.position)")
                .font(.heading(28, relativeTo: .title))
                .foregroundStyle(Theme.pine)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                content
                ScrollView(.vertical, showsIndicators: true) { content.padding(.trailing, 4) }
            }
            .frame(maxHeight: max(260, viewportHeight * 0.62))
        }
        .padding(18)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.pine.opacity(0.25), lineWidth: 1.5))
    }

    private func currentContent(_ step: Step) -> some View {
        let videos = Rules.volley(store.clips, stepID: step.id).count
        return VStack(alignment: .leading, spacing: 12) {
            Text("Now · step \(step.position) of \(steps.count)").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.pine)
            Text(step.text)
                .font(.heading(21, relativeTo: .title2))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Current step, \(step.position). \(step.text)")
            stepIngredients(step)
            if let minutes = Rules.minutes(in: step.text), timerEnd == nil {
                Button {
                    startTimer(minutes: minutes, step: step)
                } label: {
                    Text("Start \(minutes)-minute timer")
                        .font(.headline).foregroundStyle(Theme.pine)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .overlay(Capsule().stroke(Theme.pine, lineWidth: 1.5))
                }
            }
            if videos > 0 {
                Button {
                    openStep = step
                } label: {
                    Label(videos == 1 ? "Watch 1 video for this step" : "Watch \(videos) videos for this step",
                          systemImage: "play.rectangle")
                        .font(.headline)
                        .frame(minHeight: 44)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The ingredients this step uses, with their amounts, to tick off as they go in.
    @ViewBuilder
    private func stepIngredients(_ step: Step) -> some View {
        let used = Rules.ingredientsUsed(in: step.text, ingredients: recipe.ingredients)
        if !used.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("For this step").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                    .padding(.bottom, 6)
                ForEach(used, id: \.self) { original in
                    let line = Rules.scaled(original, by: servings.factor(recipe.id))
                    let key = step.id + "|" + original
                    let done = added.contains(key)
                    let parts = Rules.splitAmount(line)
                    Button {
                        if done { added.remove(key) } else { added.insert(key) }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle").contentTransition(.symbolEffect(.replace))
                                .font(.title3)
                                .foregroundStyle(done ? Theme.pine : Theme.muted.opacity(0.6))
                            (Text(parts.amount.isEmpty ? "" : parts.amount + "  ").bold().foregroundColor(Theme.pine)
                             + Text(parts.item).foregroundColor(done ? Theme.muted : Theme.ink))
                                .font(.body)
                                .strikethrough(done, color: Theme.muted)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(line)
                    .accessibilityValue(done ? "Added" : "Not added yet")
                    .accessibilityHint("Tick it off once it's in")
                }
            }
            .padding(14)
            .background(Theme.cream, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if let timerEnd {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = max(0, Int(timerEnd.timeIntervalSince(context.date)))
                    HStack {
                        Text(timerLabel).font(.subheadline).lineLimit(1)
                        Spacer()
                        Text(left == 0 ? "Done" : String(format: "%d:%02d", left / 60, left % 60))
                            .font(.heading(22, relativeTo: .title3).monospacedDigit())
                        Button { stopTimer() } label: {
                            Text("Stop").font(.subheadline.bold()).frame(minHeight: 44).contentShape(Rectangle())
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .background(left == 0 ? Theme.hearthFill : Theme.pineFill, in: Capsule())
                    .accessibilityElement(children: .combine)
                }
            }
            HStack(spacing: 12) {
            Button("Back") { go(to: current - 1) }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(current == 0)
            Button(current >= steps.count - 1 ? "Finished" : "Next step") {
                if current >= steps.count - 1 { dismiss() } else { go(to: current + 1) }
            }
            .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Theme.cream)
    }

    /// What the lock screen shows: this step, its timer, and when dinner should be ready.
    private var liveState: CookingAttributes.ContentState {
        let left = steps.indices.filter { $0 >= current }.reduce(0) { $0 + Rules.stepMinutes(steps[$1].text) }
        return .init(step: current + 1, total: max(steps.count, 1),
                     stepText: steps.indices.contains(current) ? steps[current].text : recipe.title,
                     timerEnd: timerEnd, readyAt: Date().addingTimeInterval(TimeInterval(left * 60)))
    }

    private func startTimer(minutes: Int, step: Step) {
        timerEnd = Date().addingTimeInterval(TimeInterval(minutes * 60))
        timerLabel = "Step \(step.position) timer"
        let content = UNMutableNotificationContent()
        content.title = "Timer done"
        content.body = "Step \(step.position) of \(recipe.title): \(minutes) minutes are up."
        content.sound = .default
        let request = UNNotificationRequest(identifier: "cook-timer", content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false))
        UNUserNotificationCenter.current().add(request)
    }

    private func stopTimer() {
        timerEnd = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["cook-timer"])
    }

    private func go(to index: Int) {
        current = Rules.clampStep(index, count: steps.count)
        UIAccessibility.post(notification: .announcement, argument: "Step \(current + 1)")
    }
}
