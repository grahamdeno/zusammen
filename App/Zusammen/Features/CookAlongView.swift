import SwiftUI
import UIKit

/// Following a recipe at the counter: the step you're on is large and bright, every other step is dimmed.
/// The screen stays awake while this view is open.
struct CookAlongView: View {
    @EnvironmentObject private var store: CloudStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let recipe: Recipe

    @State private var current = 0
    @State private var openStep: Step?

    private var steps: [Step] { Rules.steps(store.steps, recipeID: recipe.id) }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if !recipe.ingredients.isEmpty {
                            DisclosureGroup("Ingredients (\(recipe.ingredients.count))") {
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(recipe.ingredients, id: \.self) { Text("• " + $0) }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 8)
                            }
                            .font(.headline)
                            .padding(.bottom, 8)
                        }
                        ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                            row(step, index: index)
                                .id(step.id)
                                .onTapGesture { go(to: index) }
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 120)
                }
                .onChange(of: current) { _, index in
                    guard steps.indices.contains(index) else { return }
                    let id = steps[index].id
                    if reduceMotion {
                        proxy.scrollTo(id, anchor: .center)
                    } else {
                        withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
                    }
                }
                .onAppear { if let first = steps.first { proxy.scrollTo(first.id, anchor: .center) } }
            }
            .background(Theme.cream)
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) { controls }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .fullScreenCover(item: $openStep) { step in
            StepVolleyView(recipe: recipe, step: step).environmentObject(store)
        }
    }

    private func row(_ step: Step, index: Int) -> some View {
        let isCurrent = index == current
        let videos = Rules.volley(store.clips, stepID: step.id).count
        return HStack(alignment: .top, spacing: 14) {
            Text("\(step.position)")
                .font(isCurrent ? .title.bold() : .title3.bold())
                .foregroundStyle(Theme.pine)
                .frame(minWidth: 28)
            VStack(alignment: .leading, spacing: 10) {
                if isCurrent {
                    Text("Now").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.hearth)
                }
                Text(step.text)
                    .font(isCurrent ? .title2.weight(.semibold) : .body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if isCurrent, videos > 0 {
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
            Spacer(minLength: 0)
        }
        .padding(isCurrent ? 18 : 12)
        .background(isCurrent ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(isCurrent ? Theme.pine.opacity(0.25) : .clear, lineWidth: 1.5))
        .opacity(isCurrent ? 1 : 0.35)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(step.position)\(isCurrent ? ", current step" : ""). \(step.text)")
        .accessibilityAddTraits(isCurrent ? [.isSelected] : [.isButton])
        .accessibilityHint(isCurrent ? "" : "Makes this the current step")
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button("Back") { go(to: current - 1) }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(current == 0)
            Button(current >= steps.count - 1 ? "Finished" : "Next step") {
                if current >= steps.count - 1 { dismiss() } else { go(to: current + 1) }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Theme.cream)
    }

    private func go(to index: Int) {
        current = Rules.clampStep(index, count: steps.count)
        UIAccessibility.post(notification: .announcement, argument: "Step \(current + 1)")
    }
}
