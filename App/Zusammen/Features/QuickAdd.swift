import SwiftUI

/// One line at a time, the way to-do apps do it: type naturally, see how it's read, press Add.
/// Pasting several lines adds them all. Ingredients show their amount, item and note as they're typed.
struct QuickAddLine: View {
    let placeholder: String
    var parsesIngredients = false
    let onAdd: ([String]) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField(placeholder, text: $text, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .padding(12)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                Button("Add", action: add)
                    .font(.headline).foregroundStyle(.white)
                    .padding(.horizontal, 16).frame(minHeight: 46)
                    .background(Theme.pineFill, in: Capsule())
                    .disabled(text.trimmed.isEmpty)
            }
            if parsesIngredients, !text.trimmed.isEmpty, !text.contains("\n") {
                let parts = Rules.splitAmount(text.trimmed)
                let core = parts.item.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                HStack(spacing: 6) {
                    if !parts.amount.isEmpty { chip("Amount: " + parts.amount, strong: true) }
                    if let item = core.first, !item.isEmpty { chip("Item: " + item, strong: false) }
                    if core.count > 1, !core[1].isEmpty { chip("Note: " + core[1], strong: false) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func chip(_ label: String, strong: Bool) -> some View {
        Text(label)
            .font(.caption.bold())
            .foregroundStyle(strong ? .white : Theme.pine)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(strong ? Theme.pineFill : Theme.field, in: RoundedRectangle(cornerRadius: 8))
    }

    private func add() {
        let lines = Rules.lines(from: text)
        guard !lines.isEmpty else { return }
        onAdd(lines)
        text = ""
        focused = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
