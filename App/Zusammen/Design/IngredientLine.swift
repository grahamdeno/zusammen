import SwiftUI

/// One ingredient with its amount in a plum column on the left, so every item in a list lines up.
/// With `done` set it's a checklist row: a circle that fills when ticked, and the item crossed out.
struct IngredientLine: View {
    let line: String
    var done: Bool? = nil
    @ScaledMetric(relativeTo: .body) private var amountWidth: CGFloat = 76
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let parts = Rules.splitAmount(line)
        if typeSize.isAccessibilitySize {
            // At the largest text sizes the amount sits above the item so nothing is cut off.
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                if let done {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(done ? Theme.accent : Theme.muted.opacity(0.6))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if !parts.amount.isEmpty { Text(parts.amount).bold().foregroundStyle(Theme.accent) }
                    Text(parts.item)
                        .strikethrough(done == true, color: Theme.muted)
                        .foregroundStyle(done == true ? Theme.muted : Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(line)
        } else {
            row(parts)
        }
    }

    private func row(_ parts: (amount: String, item: String)) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let done {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(done ? Theme.accent : Theme.muted.opacity(0.6))
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            Text(parts.amount)
                .bold()
                .foregroundStyle(Theme.accent)
                .frame(width: amountWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(parts.item)
                .strikethrough(done == true, color: Theme.muted)
                .foregroundStyle(done == true ? Theme.muted : Theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line)
    }
}

/// A tappable checklist of ingredients: the whole row ticks, not just the circle.
struct IngredientChecklist: View {
    struct Item: Identifiable {
        let id: String
        let line: String
    }
    let lines: [Item]
    @Binding var checked: Set<String>
    var doneWord = String(localized: "Have it")

    var body: some View {
        VStack(spacing: 0) {
            ForEach(lines) { item in
                let done = checked.contains(item.id)
                Button {
                    if done { checked.remove(item.id) } else { checked.insert(item.id) }
                } label: {
                    IngredientLine(line: item.line, done: done)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.line)
                .accessibilityValue(done ? doneWord : String(localized: "Not yet"))
                .accessibilityAddTraits(done ? .isSelected : [])
                Divider().overlay(Theme.line)
            }
        }
    }
}
