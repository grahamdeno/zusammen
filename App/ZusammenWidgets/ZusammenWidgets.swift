import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ZusammenWidgets: WidgetBundle {
    var body: some Widget {
        CookingLiveActivity()
    }
}

private let plum = Color(red: 0.42, green: 0.18, blue: 0.435)
private let lightPlum = Color(red: 0.84, green: 0.65, blue: 0.86)

struct CookingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CookingAttributes.self) { context in
            LockScreenView(title: context.attributes.recipeTitle, state: context.state)
                .activityBackgroundTint(Color.white)
                .activitySystemActionForegroundColor(plum)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Step \(context.state.step) of \(context.state.total)")
                        .font(.caption.bold()).foregroundStyle(lightPlum)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let end = context.state.timerEnd, end > .now {
                        Text(timerInterval: Date.now...end, countsDown: true)
                            .font(.caption.bold().monospacedDigit()).foregroundStyle(.white)
                            .frame(maxWidth: 70, alignment: .trailing)
                    } else {
                        (Text("Ready ") + Text(context.state.readyAt, style: .time))
                            .font(.caption).foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.attributes.recipeTitle).font(.caption).foregroundStyle(lightPlum)
                        Text(context.state.stepText).font(.subheadline).foregroundStyle(.white).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Text("\(context.state.step)/\(context.state.total)").font(.caption.bold()).foregroundStyle(lightPlum)
            } compactTrailing: {
                if let end = context.state.timerEnd, end > .now {
                    Text(timerInterval: Date.now...end, countsDown: true)
                        .font(.caption.monospacedDigit()).foregroundStyle(.white).frame(maxWidth: 52)
                } else {
                    Image(systemName: "frying.pan").foregroundStyle(lightPlum)
                }
            } minimal: {
                Text("\(context.state.step)").font(.caption.bold()).foregroundStyle(lightPlum)
            }
        }
    }
}

private struct LockScreenView: View {
    let title: String
    let state: CookingAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline).foregroundStyle(Color(red: 0.1, green: 0.07, blue: 0.13)).lineLimit(1)
                Spacer()
                Text("Step \(state.step) of \(state.total)").font(.caption.bold()).foregroundStyle(plum)
            }
            Text(state.stepText)
                .font(.subheadline).foregroundStyle(Color(red: 0.37, green: 0.33, blue: 0.4)).lineLimit(2)
            HStack {
                if let end = state.timerEnd, end > .now {
                    Label { Text(timerInterval: Date.now...end, countsDown: true).monospacedDigit() } icon: { Image(systemName: "timer") }
                        .font(.subheadline.bold()).foregroundStyle(plum)
                }
                Spacer()
                (Text("Ready at ") + Text(state.readyAt, style: .time))
                    .font(.caption).foregroundStyle(Color(red: 0.37, green: 0.33, blue: 0.4))
            }
            ProgressView(value: Double(state.step), total: Double(max(state.total, 1))).tint(plum)
        }
        .padding(16)
    }
}
