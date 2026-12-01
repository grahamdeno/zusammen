import CloudKit
import SwiftUI
import UIKit

struct FamilyHomeView: View {
    @EnvironmentObject private var store: CloudStore
    @State private var addingRecipe = false
    @State private var shareError: String?
    @State private var askName = false

    private var waiting: [Step] {
        Rules.waitingSteps(recipes: store.recipes, steps: store.steps, clips: store.clips, myID: store.myID)
    }

    var body: some View {
        NavigationStack {
            List {
                if !waiting.isEmpty {
                    Section {
                        NavigationLink {
                            QuestionsView()
                        } label: {
                            Label(waiting.count == 1 ? "1 question for you" : "\(waiting.count) questions for you",
                                  systemImage: "video.bubble")
                                .font(.headline)
                                .foregroundStyle(Theme.hearth)
                        }
                    }
                }

                if store.recipes.isEmpty {
                    Section {
                        Text("No recipes yet. Add the one everyone asks you for.")
                            .foregroundStyle(Theme.muted)
                    }
                }

                ForEach(Rules.byCook(store.recipes), id: \.cook) { group in
                    Section(group.cook) {
                        ForEach(group.recipes) { recipe in
                            NavigationLink(value: recipe) {
                                RecipeRow(recipe: recipe)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(store.familyName.isEmpty ? "Your family" : store.familyName)
            .navigationDestination(for: Recipe.self) { RecipeView(recipe: $0) }
            .refreshable { try? await store.refresh() }
            .safeAreaInset(edge: .bottom) {
                Button("Add a recipe") { addingRecipe = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(store.isOwner ? "Invite family" : "Family") { Task { await openSharing() } }
                }
            }
            .sheet(isPresented: $addingRecipe) { NewRecipeView() }
            .alert("Couldn't open the family", isPresented: Binding(get: { shareError != nil }, set: { if !$0 { shareError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(shareError ?? "")
            }
            .sheet(isPresented: $askName) { NameSheet() }
            .onAppear { askName = store.displayName.trimmed.isEmpty }
        }
    }

    private func openSharing() async {
        do {
            guard let share = try await store.familyShare() else {
                shareError = "The family's invite couldn't be found."
                return
            }
            SharingPresenter.present(share: share, container: store.container)
        } catch {
            shareError = CloudStore.friendly(error)
        }
    }
}

struct RecipeRow: View {
    @EnvironmentObject private var store: CloudStore
    let recipe: Recipe

    var body: some View {
        let count = store.clips.filter { $0.recipeID == recipe.id }.count
        VStack(alignment: .leading, spacing: 4) {
            Text(recipe.title).font(.headline)
            Text(count == 0 ? "No videos yet" : (count == 1 ? "1 video" : "\(count) videos"))
                .font(.subheadline).foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 4)
    }
}

/// Asks a person who joined by invite what their family calls them.
struct NameSheet: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("What does your family call you?").font(.title2.bold()).foregroundStyle(Theme.pine)
            TextField("For example, Uncle Dave", text: $name)
                .textContentType(.name)
                .padding(14)
                .background(.white, in: RoundedRectangle(cornerRadius: 12))
            Text("It's shown on the recipes and videos you share.").foregroundStyle(Theme.muted)
            Spacer()
            Button("Save") {
                store.displayName = name.trimmed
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
