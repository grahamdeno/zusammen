import SwiftUI
import UIKit
import UserNotifications

/// Following a recipe at the counter: one step at a time, filling the screen, with its ingredients to tick off.
/// The screen stays awake while this view is open.
struct CookAlongView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let recipe: Recipe
    /// Set when following someone else's cook; their current step is where this opens.
    var following: CookSession? = nil

    @State private var current = 0
    @State private var allTimersShown = false
    @State private var sessionID: String?
    @State private var openStep: Step?
    @ObservedObject private var timers = CookTimers.shared
    @State private var added: Set<String> = []
    @State private var showIngredients = false
    @State private var forward = true
    @State private var finished = false
    @State private var countedMade = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var confirmLeave = false
    @State private var keepPlace = true
    @AppStorage("shareCooking") private var shareCooking = true
    @State private var gettingReady = true
    @State private var readied: Set<String> = []
    @StateObject private var handsFree = HandsFree()
    @State private var resumeHandsFree = false
    @ObservedObject private var servings = Servings.shared

    private var steps: [Step] { Rules.steps(store.steps, recipeID: recipe.id) }
    private var live: Recipe { store.recipes.first { $0.id == recipe.id } ?? recipe }
    private var iAmCook: Bool { recipe.cookID == store.myID }

    var body: some View {
        NavigationStack {
            Group {
            if finished {
                FinishedView(recipe: recipe, onBack: {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { finished = false }
                }) {
                    dismiss()
                    NotificationCenter.default.post(name: .zusammenGoHome, object: nil)
                }
            } else if gettingReady && following == nil && !recipe.ingredients.isEmpty {
                getReady
            } else {
            ScrollView {
                if steps.indices.contains(current) {
                    stepPage(steps[current])
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                        .id(current)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            // Swipe left for the next step, right for the one before. Up and down scroll a long step.
            .simultaneousGesture(
                DragGesture(minimumDistance: 30)
                    .onEnded { value in
                        let dx = value.translation.width, dy = value.translation.height
                        guard abs(dx) > abs(dy) * 1.5, abs(dx) > 60 else { return }
                        go(to: dx < 0 ? current + 1 : current - 1)
                    }
            )
            }
            }
            .tickFeedback(added)
            .safeAreaInset(edge: .top) {
                if !finished && following == nil && !(gettingReady && !recipe.ingredients.isEmpty) && !steps.isEmpty {
                    TimelineView(.everyMinute) { context in
                        let left = steps.indices.filter { $0 >= current }.reduce(0) { $0 + Rules.stepMinutes(steps[$1].text) }
                        let ready = context.date.addingTimeInterval(TimeInterval(left * 60))
                        let timed = steps.contains { Rules.minutes(in: $0.text) != nil }
                        VStack(spacing: 8) {
                            HStack(spacing: 4) {
                                ForEach(steps.indices, id: \.self) { index in
                                    Capsule().fill(index <= current ? Theme.accentFill : Theme.line).frame(height: 4)
                                }
                            }
                            .accessibilityHidden(true)
                            HStack(alignment: .firstTextBaseline) {
                                Text("Step \(current + 1) of \(steps.count)")
                                Spacer()
                                if timed && left > 0 {
                                    (Text("Ready at ") + Text(ready, style: .time).bold().foregroundColor(Theme.ink) + Text(" · about \(left) min"))
                                }
                            }
                            .font(.footnote).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 8)
                        .background(Theme.ground)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(timed && left > 0 ? String(localized: "Step \(current + 1) of \(steps.count). Ready at \(ready.formatted(date: .omitted, time: .shortened)), about \(left) minutes to go") : String(localized: "Step \(current + 1) of \(steps.count)"))
                    }
                }
            }
            .background(Theme.ground)
            .navigationTitle(following.map { String(localized: "Following \($0.cookName)") } ?? recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Closing never asks: your place is kept, and the recipe offers "Continue at step N" or "Start over".
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !finished {
                    Menu {
                        Button(handsFree.isListening ? String(localized: "Stop hands-free") : String(localized: "Hands-free (voice)")) { toggleHandsFree() }
                        if !recipe.ingredients.isEmpty { Button("Ingredients") { showIngredients = true } }
                        Button("Read this step aloud") { if steps.indices.contains(current) { handsFree.read(steps[current].text) } }
                    } label: {
                        Text(handsFree.isListening ? "Listening" : "More").font(.subheadline.bold())
                    }
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                if handsFree.isListening || handsFree.problem != nil {
                    Text(handsFree.problem ?? String(localized: "Listening on this iPhone. Say \"next\", \"back\", \"read it\" or \"timer\"."))
                        .font(.footnote.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(handsFree.problem == nil ? Theme.accentFill : Theme.dangerFill)
                }
            }
            .safeAreaInset(edge: .bottom) {
                // Get ready has its own "Start with step 1"; Back and Next appear once the steps begin.
                if !finished && !(gettingReady && following == nil && !recipe.ingredients.isEmpty) { controls }
            }
            .sheet(isPresented: $showIngredients) { ingredientsSheet }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if let following {
                current = Rules.clampStep(following.step - 1, count: steps.count)
            } else {
                CookingLive.start(title: recipe.title, state: liveState)
                if let saved = CookPlace.saved(recipe.id) {
                    current = Rules.clampStep(saved.step, count: steps.count)
                    added = saved.added
                    readied = saved.readied
                    gettingReady = false
                }
                // The family is told only once the steps begin, after the switch on Get ready has been seen.
                if !(gettingReady && !recipe.ingredients.isEmpty) { announceCooking() }
            }
        }
        .onChange(of: current) { _, _ in savePlace() }
        .onChange(of: added) { _, _ in savePlace() }
        .onDisappear {
            if following == nil {
                if finished || !keepPlace || (current == 0 && added.isEmpty) {
                    CookPlace.clear(recipe.id)
                } else {
                    CookPlace.save(recipe.id, step: current, added: added, readied: readied)
                }
            }
            handsFree.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            if let sessionID { Task { await store.updateCooking(sessionID: sessionID, step: current + 1, done: true) } }
            // Timers still running keep the lock screen panel until the last one is done.
            CookingLive.end(keepUntil: following == nil ? timers.timers(for: recipe.id).last?.end : nil)
        }
        .onChange(of: current) { _, index in
            if let sessionID { Task { await store.updateCooking(sessionID: sessionID, step: index + 1) } }
            if following == nil { CookingLive.update(liveState) }
        }
        .onReceive(timers.$all) { _ in
            if following == nil { CookingLive.update(liveState) }
        }
        .fullScreenCover(item: $openStep, onDismiss: {
            if resumeHandsFree { resumeHandsFree = false; toggleHandsFree() }
        }) { step in
            StepVolleyView(recipe: recipe, step: step).environmentObject(store)
        }
        .confirmationDialog("Stop cooking for now?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Stop, and keep my place") { keepPlace = true; dismiss() }
            Button("Stop, and start over next time") { keepPlace = false; dismiss() }
            Button("Keep cooking", role: .cancel) {}
        } message: {
            Text("You're on step \(current + 1) of \(steps.count).")
        }
        .onReceive(NotificationCenter.default.publisher(for: .zusammenCookNext)) { _ in
            if !finished, !gettingReady, current < steps.count - 1 { go(to: current + 1) }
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
                IngredientChecklist(lines: recipe.ingredients.map { IngredientChecklist.Item(id: $0, line: Rules.scaled($0, by: servings.factor(recipe.id))) },
                                    checked: $readied, doneWord: String(localized: "Set out"))
                .tickFeedback(readied)
                Button("Start cooking") { current = 0; gettingReady = false; announceCooking() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 6)
                Text(readied.count == recipe.ingredients.count ? "Everything is out." : "Tick things off as you set them out, or just start.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                Toggle(isOn: $shareCooking) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Let the family see I'm cooking").font(.subheadline.bold())
                        Text(shareCooking ? String(localized: "Everyone in \(store.familyTitle) can see you're cooking this and follow along.")
                             : String(localized: "No one is told you're cooking."))
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.accentFill)
                .padding(.top, 8)
                .onChange(of: shareCooking) { _, on in
                    if on {
                        if sessionID == nil { Task { sessionID = await store.startCooking(recipe) } }
                    } else if let id = sessionID {
                        Task { await store.updateCooking(sessionID: id, step: current + 1, done: true) }
                        sessionID = nil
                    }
                }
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
                if steps.indices.contains(current),
                   let minutes = Rules.allMinutes(in: steps[current].text).first(where: { !timers.isRunning(stepID: steps[current].id, minutes: $0) }) {
                    timers.start(recipe: recipe, step: steps[current], minutes: minutes)
                }
            }
        }
        Task { await handsFree.start() }
    }

    /// Every ingredient with its amount, to gather before starting.
    private var ingredientsSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ServingsPicker(recipeID: recipe.id).padding(.bottom, 8)
                    IngredientChecklist(lines: recipe.ingredients.map { IngredientChecklist.Item(id: "gather|" + $0, line: Rules.scaled($0, by: servings.factor(recipe.id))) },
                                        checked: $added)
                }
                .padding(20)
            }
            .background(Theme.ground)
            .navigationTitle("Ingredients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showIngredients = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    /// The step you're on fills the screen: what to do, what it needs as a checklist, then what's next.
    /// A long step scrolls with the whole screen; Back and Next stay at the bottom.
    private func stepPage(_ step: Step) -> some View {
        let videos = Rules.volley(store.clips, stepID: step.id).count
        let used = Rules.ingredientsUsed(in: step.text, ingredients: recipe.ingredients)
        let lines = used.map { IngredientChecklist.Item(id: step.id + "|" + $0, line: Rules.scaled($0, by: servings.factor(recipe.id))) }
        let left = lines.filter { !added.contains($0.id) }.count
        let index = steps.firstIndex { $0.id == step.id } ?? current
        return VStack(alignment: .leading, spacing: 18) {
            Text(StepText.attributed(step.text, ingredients: recipe.ingredients))
                .font(.title2)
                .lineSpacing(3)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Step \(step.position). \(step.text)")
            timerButtons(for: step)
            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("For this step").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Text(left == 0 ? "All in" : "\(left) to go").font(.footnote).foregroundStyle(Theme.muted)
                    }
                    IngredientChecklist(lines: lines, checked: $added, doneWord: "Added")
                }
            }
            if videos > 0 {
                Button {
                    openStep = step
                } label: {
                    Text(videos == 1 ? "Watch 1 video for this step" : "Watch \(videos) videos for this step")
                        .font(.headline).foregroundStyle(Theme.accent)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else if iAmCook || !live.questionsOff {
                // Stuck here, at the counter: ask without leaving the step.
                Button {
                    // The recorder needs the microphone; hands-free comes back after.
                    resumeHandsFree = handsFree.isListening
                    handsFree.stop()
                    openStep = step
                } label: {
                    Text(iAmCook ? String(localized: "Show how you do this") : String(localized: "Ask \(live.cookName) about this step"))
                        .font(.headline).foregroundStyle(Theme.accent)
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 0) {
                Divider().overlay(Theme.line).padding(.bottom, 12)
                if index + 1 < steps.count {
                    (Text("Up next  ").bold().foregroundColor(Theme.ink) + Text(steps[index + 1].text))
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .lineLimit(3)
                } else {
                    Text("Last step. Enjoy it.").font(.subheadline.bold()).foregroundStyle(Theme.ink)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            // Running timers in one glass card above Back and Next, soonest first. With several, only the soonest
            // shows until "N more timers" is tapped (Graham, 2026-12-18).
            timerCard
            let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
            // Back and Next float together in one glass bar; the step scrolls underneath.
            pair {
            Button { go(to: current - 1) } label: {
                Text("Back").font(.headline).foregroundStyle(Theme.accent)
                    .lineLimit(1).fixedSize()
                    .padding(.horizontal, 18)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: 54).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(current == 0)
            .opacity(current == 0 ? 0.4 : 1)
            Button(current >= steps.count - 1 ? "Finish" : String(localized: "Next step")) {
                if current >= steps.count - 1 {
                    if following == nil { finish() } else { dismiss() }
                } else {
                    go(to: current + 1)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .lineLimit(1)
            }
            .padding(8)
            .floatingGlass(in: RoundedRectangle(cornerRadius: 35))
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    /// What the lock screen shows: this step, its timer, and when dinner should be ready.
    private var liveState: CookingAttributes.ContentState {
        let left = steps.indices.filter { $0 >= current }.reduce(0) { $0 + Rules.stepMinutes(steps[$1].text) }
        return .init(step: current + 1, total: max(steps.count, 1),
                     stepText: steps.indices.contains(current) ? steps[current].text : recipe.title,
                     timerEnd: timers.nextEnd(for: recipe.id), readyAt: Date().addingTimeInterval(TimeInterval(left * 60)))
    }

    @ViewBuilder private var timerCard: some View {
        let running = timers.timers(for: recipe.id)
        if !running.isEmpty {
            let shown = allTimersShown || running.count == 1 ? running : [running[0]]
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, timer in
                    if index > 0 { Divider().overlay(Theme.line) }
                    timerRow(timer)
                }
                if timers.notificationsOff {
                    Text("Notifications are off, so keep Zusammen open to hear the timer.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16).padding(.bottom, 10)
                }
                if running.count > 1 {
                    Divider().overlay(Theme.line)
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy) { allTimersShown.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(allTimersShown ? String(localized: "Show fewer timers")
                                 : running.count == 2 ? String(localized: "1 more timer") : String(localized: "\(running.count - 1) more timers"))
                            Image(systemName: allTimersShown ? "chevron.up" : "chevron.down").accessibilityHidden(true)
                        }
                        .font(.subheadline.bold()).foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .floatingGlass(in: RoundedRectangle(cornerRadius: 24))
        }
    }

    private func timerRow(_ timer: CookTimer) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(timer.end.timeIntervalSince(context.date).rounded(.up)))
            HStack(spacing: 8) {
                Text(timer.label).font(.subheadline.bold()).foregroundStyle(Theme.ink).lineLimit(1)
                Spacer(minLength: 4)
                Text(left == 0 ? String(localized: "Done") : Self.clock(left))
                    .font(.heading(18, relativeTo: .headline).monospacedDigit())
                    .foregroundStyle(left == 0 ? Theme.danger : Theme.accent)
                Button { timers.stop(timer) } label: {
                    Text("Stop").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                        .padding(.horizontal, 12).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 16).padding(.trailing, 4)
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: Text("Stop")) { timers.stop(timer) }
        }
    }

    /// "9:41", or "1:05:00" past an hour.
    static func clock(_ seconds: Int) -> String {
        seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
                        : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// One button for each time the step mentions, plus a plain Timer for any length.
    private func timerButtons(for step: Step) -> some View {
        let found = Rules.allMinutes(in: step.text)
        return FlowRow(spacing: 10) {
            ForEach(found, id: \.self) { minutes in
                let running = timers.isRunning(stepID: step.id, minutes: minutes)
                Button {
                    timers.start(recipe: recipe, step: step, minutes: minutes)
                } label: {
                    HStack(spacing: 6) {
                        if running { Image(systemName: "checkmark").accessibilityHidden(true) }
                        Text("\(Rules.duration(minutes)) timer")
                    }
                    .font(.headline).foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Theme.wash, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(running)
                .accessibilityValue(running ? Text("Running") : Text(""))
            }
            Menu {
                ForEach([1, 3, 5, 10, 15, 20, 30, 45, 60, 90], id: \.self) { minutes in
                    Button(Rules.duration(minutes)) { timers.start(recipe: recipe, step: step, minutes: minutes) }
                }
            } label: {
                Text("Timer").font(.headline).foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Theme.card, in: Capsule())
                    .contentShape(Capsule())
            }
            .accessibilityHint("Choose how long")
        }
    }

    /// Kept on every change, so a closed or force-quit app comes back to the same step and ticks.
    private func savePlace() {
        guard following == nil, !finished, !gettingReady else { return }
        CookPlace.save(recipe.id, step: current, added: added, readied: readied)
    }

    private func announceCooking() {
        guard shareCooking, sessionID == nil, following == nil else { return }
        Task { sessionID = await store.startCooking(recipe) }
    }

    /// The last step is done: tell the family the cook has finished, end the lock screen timer, then celebrate.
    private func finish() {
        if let sessionID { Task { await store.updateCooking(sessionID: sessionID, step: steps.count, done: true) } }
        CookingLive.end()
        handsFree.stop()
        if !countedMade { CookLog.markMade(recipe.id); countedMade = true }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { finished = true }
    }

    private func go(to index: Int) {
        let target = Rules.clampStep(index, count: steps.count)
        guard target != current else { return }
        forward = target > current
        if reduceMotion { current = target } else { withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { current = target } }
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Step \(current + 1)"))
    }
}

/// Where you stopped in a recipe, on this iPhone, so closing cook along mid-way doesn't lose your step or ticks.
/// Forgotten after a day, or when you finish or choose to start over.
enum CookPlace {
    struct Place: Codable {
        var step: Int
        var added: Set<String>
        var readied: Set<String>
        var at: Date
    }

    private static func all() -> [String: Place] {
        guard let data = UserDefaults.standard.data(forKey: "cookPlaces") else { return [:] }
        return (try? JSONDecoder().decode([String: Place].self, from: data)) ?? [:]
    }

    private static func write(_ places: [String: Place]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(places), forKey: "cookPlaces")
    }

    static func saved(_ recipeID: String) -> Place? {
        guard let place = all()[recipeID], place.at.timeIntervalSinceNow > -86400 else { return nil }
        return place
    }

    static func save(_ recipeID: String, step: Int, added: Set<String>, readied: Set<String>) {
        var places = all()
        places[recipeID] = Place(step: step, added: added, readied: readied, at: Date())
        write(places)
    }

    static func clear(_ recipeID: String) {
        var places = all()
        places[recipeID] = nil
        write(places)
    }
}
