import SwiftUI
import UIKit

struct RecipeView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    @State private var openStep: Step?
    @State private var showCard = false
    @State private var confirmDelete = false
    @State private var cooking = false

    private var steps: [Step] { Rules.steps(store.steps, recipeID: recipe.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(recipe.title).font(.largeTitle.bold()).foregroundStyle(Theme.pine)
                    Text("From \(recipe.cookName)").font(.subheadline).foregroundStyle(Theme.muted)
                }
                if !recipe.story.isEmpty {
                    Text(recipe.story).font(.body).foregroundStyle(Theme.ink)
                }
                if let card = recipe.cardPhoto, let image = UIImage(contentsOfFile: card.path) {
                    Button { showCard = true } label: {
                        HStack(spacing: 12) {
                            Image(uiImage: image).resizable().scaledToFill()
                                .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 8))
                            Text("The original card").font(.headline).foregroundStyle(Theme.ink)
                            Spacer()
                        }
                        .padding(10)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .sheet(isPresented: $showCard) {
                        ScrollView([.vertical, .horizontal]) { Image(uiImage: image) }
                            .accessibilityLabel("Photo of the original recipe card")
                    }
                }
                if !recipe.ingredients.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ingredients").font(.title3.bold())
                        ForEach(recipe.ingredients, id: \.self) { item in
                            Text("• " + item).font(.body)
                        }
                    }
                }
                if !steps.isEmpty {
                    Button("Cook this") { cooking = true }
                        .buttonStyle(PrimaryButtonStyle())
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Steps").font(.title3.bold())
                    Text("Tap a step to watch its videos or ask \(recipe.cookID == store.myID ? "for help" : recipe.cookName) about it.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                    ForEach(steps) { step in
                        Button { openStep = step } label: { StepRow(step: step, recipe: recipe) }
                            .buttonStyle(.plain)
                    }
                }
                if recipe.cookID == store.myID {
                    Button("Delete this recipe", role: .destructive) { confirmDelete = true }
                        .padding(.top, 12)
                }
            }
            .padding(20)
        }
        .background(Theme.cream)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $openStep) { step in
            StepVolleyView(recipe: recipe, step: step)
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $cooking) {
            CookAlongView(recipe: recipe).environmentObject(store)
        }
        .confirmationDialog("Delete \(recipe.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete for everyone", role: .destructive) {
                Task {
                    try? await store.deleteRecipe(recipe)
                    dismiss()
                }
            }
        } message: {
            Text("The recipe, its steps and every video on it are removed for the whole family.")
        }
    }
}

struct StepRow: View {
    @EnvironmentObject private var store: CloudStore
    let step: Step
    let recipe: Recipe

    var body: some View {
        let clips = Rules.volley(store.clips, stepID: step.id)
        let waiting = Rules.isWaitingForCook(store.clips, stepID: step.id, cookID: recipe.cookID)
        HStack(alignment: .top, spacing: 12) {
            Text("\(step.position)").font(.title3.bold()).foregroundStyle(Theme.pine).frame(minWidth: 24)
            VStack(alignment: .leading, spacing: 8) {
                Text(step.text).font(.body).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                if !clips.isEmpty {
                    Label(waiting ? "\(clips.count) videos · waiting for \(recipe.cookName)" : (clips.count == 1 ? "1 video" : "\(clips.count) videos"),
                          systemImage: "play.rectangle")
                        .font(.footnote.bold())
                        .foregroundStyle(waiting ? Theme.hearth : Theme.pine)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this step's videos")
    }
}
