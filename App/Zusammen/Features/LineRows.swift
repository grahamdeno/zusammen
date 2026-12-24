import SwiftUI
import UniformTypeIdentifiers

/// A list of ingredients or steps as rows: type in a row, drag its handle to reorder, tap ✕ to delete, add another
/// at the bottom. Pasting several lines into a row splits them into rows. Backed by one-per-line text so the rest
/// of the editor (import, scanning, saving) works on the same text.
struct LineRows: View {
    @Binding var text: String
    var numbered = false
    let placeholder: String
    let addLabel: String

    private struct Row: Identifiable, Equatable {
        let id = UUID()
        var value: String
        /// The card reader wasn't sure of this line.
        var needsCheck: Bool { value.hasPrefix(MediaTools.checkMark) }
        /// The line without its mark.
        var shown: String { needsCheck ? String(value.dropFirst(MediaTools.checkMark.count)) : value }
    }

    @State private var rows: [Row] = []
    @State private var dragging: UUID?
    @FocusState private var focused: UUID?
    /// The rows a line was just split into. After Return the old field keeps the keyboard for a moment, so what's typed
    /// next still arrives there as "this line, Return, the next line"; it belongs in these rows, not in new ones.
    @State private var split: Split?
    private struct Split {
        let from: UUID
        var into: [UUID]
        var at: Date
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                rowView(index: index, row: row)
                Divider().overlay(Theme.line)
            }
            Button {
                let row = Row(value: "")
                rows.append(row)
                focused = row.id
            } label: {
                Label(addLabel, systemImage: "plus")
                    .font(.subheadline.bold()).foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .onAppear { rows = Rules.lines(from: text).map { Row(value: $0) } }
        .onChange(of: rows) { _, new in
            let joined = new.map(\.value).filter { !$0.trimmed.isEmpty }.joined(separator: "\n")
            if joined != text { text = joined }
        }
        .onChange(of: text) { _, new in
            // Import, scanning or a paste changed the text from outside: show it as rows.
            let current = rows.map(\.value).filter { !$0.trimmed.isEmpty }.joined(separator: "\n")
            if new != current { rows = Rules.lines(from: new).map { Row(value: $0) } }
        }
    }

    private func rowView(index: Int, row: Row) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.subheadline).foregroundStyle(Theme.muted.opacity(0.6))
                .frame(width: 24, height: 44)
                .contentShape(Rectangle())
                .accessibilityHidden(true)
            if numbered {
                Text("\(index + 1)").font(.heading(18, relativeTo: .headline)).foregroundStyle(Theme.accent)
                    .frame(minWidth: 18, alignment: .leading)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                TextField(placeholder, text: binding(for: row.id), axis: .vertical)
                    .focused($focused, equals: row.id)
                    .accessibilityLabel(numbered ? String(localized: "Step \(index + 1)") : String(localized: "Ingredient \(index + 1)"))
                    .accessibilityHint(row.needsCheck ? Text("Hard to read. Check this line") : Text(""))
                // A line the card reader wasn't sure of. Typing in it clears the mark.
                if row.needsCheck {
                    Text("Hard to read. Check this line").font(.footnote.bold()).foregroundStyle(Theme.warn)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 12)
            Button {
                rows.removeAll { $0.id == row.id }
            } label: {
                Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(row.shown.isEmpty ? "this line" : row.shown)")
        }
        .background(dragging == row.id ? Theme.card : (row.needsCheck ? Theme.checkWash : Color.clear))
        .draggable(row.id.uuidString) {
            Text(row.shown.isEmpty ? " " : row.shown).padding(10)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 10))
                .onAppear { dragging = row.id }
        }
        .dropDestination(for: String.self) { items, _ in
            guard let moved = items.first.flatMap(UUID.init(uuidString:)),
                  let from = rows.firstIndex(where: { $0.id == moved }),
                  let to = rows.firstIndex(where: { $0.id == row.id }) else { return false }
            withAnimation { rows.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to) }
            dragging = nil
            return true
        }
        .accessibilityAction(named: "Move up") { move(row.id, by: -1) }
        .accessibilityAction(named: "Move down") { move(row.id, by: 1) }
        .accessibilityAction(named: "Delete") { rows.removeAll { $0.id == row.id } }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let from = rows.firstIndex(where: { $0.id == id }) else { return }
        let to = from + offset
        guard rows.indices.contains(to) else { return }
        rows.swapAt(from, to)
    }

    /// Typing edits the row; pasting several lines turns them into several rows.
    private func binding(for id: UUID) -> Binding<String> {
        Binding(
            get: { rows.first { $0.id == id }?.shown ?? "" },
            set: { new in
                guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
                let parts = new.components(separatedBy: .newlines)
                let kept = parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                guard parts.count > 1 else {
                    split = nil
                    rows[index].value = new
                    return
                }
                rows[index].value = kept.first ?? ""
                // Return finishes this row and starts an empty one; several lines fill a row each.
                var lines = Array(kept.dropFirst())
                if lines.isEmpty { lines = [""] }
                var into = split.flatMap { $0.from == id && $0.at.timeIntervalSinceNow > -1 ? $0.into : nil } ?? []
                var last = id
                for (n, line) in lines.enumerated() {
                    if n < into.count, let at = rows.firstIndex(where: { $0.id == into[n] }) {
                        rows[at].value = line
                        last = into[n]
                    } else {
                        let row = Row(value: line)
                        let after = rows.firstIndex { $0.id == last } ?? index
                        rows.insert(row, at: after + 1)
                        if n < into.count { into[n] = row.id } else { into.append(row.id) }
                        last = row.id
                    }
                }
                split = Split(from: id, into: into, at: Date())
                if focused != last { focused = last }
            }
        )
    }
}
