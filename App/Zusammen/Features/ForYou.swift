import SwiftUI
import UserNotifications

/// One list on home of what's waiting for you, newest first: answers to your questions, questions for you as the cook,
/// family who made your recipes, someone cooking now, and the next first step. Each row is one tap.
struct ForYouCard: View {
    @EnvironmentObject private var store: CloudStore
    let openRecipe: (Recipe) -> Void
    let follow: (CookSession) -> Void
    let addRecipe: () -> Void
    let invite: () -> Void

    @State private var openStep: StepRef?
    @State private var showAll = false
    @State private var notificationsOff = false
    @State private var cleared: Set<String> = []
    @AppStorage("gettingStartedHiddenFamilies") private var hiddenFor = ""

    struct StepRef: Identifiable {
        let recipe: Recipe
        let step: Step
        var id: String { step.id }
    }

    private struct Item: Identifiable {
        let id: String
        let date: Date
        let thumb: AnyView
        let title: String
        let detail: String
        let action: String
        let run: () -> Void
    }

    private var items: [Item] {
        var list: [Item] = []
        let me = store.myID
        // Answers to my questions that I haven't watched.
        for step in store.steps {
            let volley = Rules.volley(store.clips, stepID: step.id)
            guard let myLast = volley.last(where: { $0.authorID == me }),
                  let answer = volley.last(where: { $0.authorID != me && $0.created > myLast.created }),
                  !WatchLog.isWatched(answer.id),
                  let recipe = store.recipes.first(where: { $0.id == step.recipeID }) else { continue }
            list.append(Item(id: "a-" + answer.id, date: answer.created,
                             thumb: AnyView(Avatar(name: answer.authorName, userID: answer.authorID, size: 44)),
                             title: String(localized: "\(answer.authorName) answered your question"), detail: String(localized: "\(recipe.title) · step \(step.position)"),
                             action: "Watch", run: { openStep = StepRef(recipe: recipe, step: step) }))
        }
        // Questions waiting for me as the cook.
        for step in Rules.waitingSteps(recipes: store.recipes, steps: store.steps, clips: store.clips, myID: me) {
            guard let recipe = store.recipes.first(where: { $0.id == step.recipeID }),
                  let ask = Rules.volley(store.clips, stepID: step.id).last else { continue }
            list.append(Item(id: "q-" + step.id, date: ask.created,
                             thumb: AnyView(Avatar(name: ask.authorName, userID: ask.authorID, size: 44)),
                             title: String(localized: "\(ask.authorName) asked about step \(step.position)"), detail: recipe.title,
                             action: "Answer", run: { openStep = StepRef(recipe: recipe, step: step) }))
        }
        // Family who made my recipes, or answered my photo.
        for post in store.made where post.authorID != me && !CookLog.seen(post.id) && post.created.timeIntervalSinceNow > -14 * 86400 {
            guard let recipe = store.recipes.first(where: { $0.id == post.recipeID }) else { continue }
            let mine = recipe.cookID == me
            let answeredMe = post.isMadeAnswer && store.made.contains { $0.recipeID == recipe.id && $0.authorID == me }
            guard mine || answeredMe else { continue }
            list.append(Item(id: "m-" + post.id, date: post.created,
                             thumb: AnyView(MadeThumb(post: post).frame(width: 44, height: 44)),
                             title: post.isMadeAnswer ? String(localized: "\(post.authorName) answered your photo") : String(localized: "\(post.authorName) made your \(recipe.title)"),
                             detail: post.created.formatted(.relative(presentation: .named)),
                             action: "See", run: { CookLog.markSeen([post.id]); openRecipe(recipe) }))
        }
        // For the person who started the family: who joined this week. Tapping the row clears it.
        if store.isOwner {
            for person in store.people where person.id != me {
                guard let joined = person.joined, joined.timeIntervalSinceNow > -7 * 86400, !CookLog.seen("joined-" + person.id), !cleared.contains(person.id) else { continue }
                list.append(Item(id: "j-" + person.id, date: joined,
                                 thumb: AnyView(Avatar(name: person.name, userID: person.id, size: 44)),
                                 title: String(localized: "\(person.name) joined"), detail: joined.formatted(.relative(presentation: .named)),
                                 action: "", run: { CookLog.markSeen(["joined-" + person.id]); cleared.insert(person.id) }))
            }
        }
        // Someone cooking right now.
        for session in store.cooking where session.cookID != me {
            guard let recipe = store.recipes.first(where: { $0.id == session.recipeID }) else { continue }
            list.append(Item(id: "c-" + session.id, date: .now,
                             thumb: AnyView(Avatar(name: session.cookName, userID: session.cookID, size: 44)),
                             title: String(localized: "\(session.cookName) is cooking \(recipe.title)"), detail: String(localized: "Step \(session.step)"),
                             action: "Follow", run: { follow(session) }))
        }
        list.sort { $0.date > $1.date }
        // The next first step, until done or hidden.
        if !hiddenFor.split(separator: "\n").contains(Substring(store.currentFamilyID)) {
            if !store.recipes.contains(where: { $0.cookID == me }) {
                list.append(Item(id: "g-add", date: .distantPast, thumb: AnyView(AppMark().frame(width: 44, height: 44)),
                                 title: String(localized: "Add the one everyone asks you for"), detail: String(localized: "Your first recipe"), action: "Add", run: addRecipe))
            } else if store.people.count < 2 && store.isOwner {
                list.append(Item(id: "g-invite", date: .distantPast, thumb: AnyView(AppMark().frame(width: 44, height: 44)),
                                 title: String(localized: "Invite your family"), detail: String(localized: "So they can see and ask"), action: "Invite", run: invite))
            }
        }
        if notificationsOff {
            list.append(Item(id: "n", date: .distantPast, thumb: AnyView(AppMark().frame(width: 44, height: 44)),
                             title: String(localized: "Hear when someone asks you"), detail: String(localized: "Notifications for questions and answers"),
                             action: String(localized: "Turn on"), run: {
                                 Notifications.ask()
                                 Task { try? await Task.sleep(for: .seconds(2)); await checkNotifications() }
                             }))
        }
        return list
    }

    var body: some View {
        let all = items
        Group {
            if !all.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("For you").font(.caption.bold()).textCase(.uppercase).tracking(0.6).foregroundStyle(Theme.muted)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if all.count > 3 {
                            Button(showAll ? String(localized: "Show less") : String(localized: "See all \(all.count)")) { showAll.toggle() }
                                .buttonStyle(TextButtonStyle())
                        }
                    }
                    ForEach(Array((showAll ? all : Array(all.prefix(3))).enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Divider().overlay(Theme.line) }
                        Button(action: item.run) {
                            HStack(spacing: 12) {
                                item.thumb.clipShape(RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.subheadline.bold()).foregroundStyle(Theme.ink)
                                        .multilineTextAlignment(.leading)
                                    Text(item.detail).font(.footnote).foregroundStyle(Theme.muted)
                                }
                                Spacer(minLength: 8)
                                Text(item.action).font(.subheadline.bold()).foregroundStyle(Theme.accent)
                            }
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(item.title), \(item.detail)")
                        .accessibilityHint(item.action)
                    }
                }
                .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 2)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .task { await checkNotifications() }
        .fullScreenCover(item: $openStep) { ref in
            StepVolleyView(recipe: ref.recipe, step: ref.step).environmentObject(store)
        }
    }

    private func checkNotifications() async {
        guard !SampleFamily.isOn else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsOff = settings.authorizationStatus == .notDetermined
            && store.recipes.contains { $0.cookID == store.myID }
    }
}
