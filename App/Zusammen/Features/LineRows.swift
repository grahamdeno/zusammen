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
    }

    @State private var rows: [Row] = []
    @State private var dragging: UUID?
    @FocusState private var focused: UUID?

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
                    .font(.subheadline.bold()).foregroundStyle(Theme.pine)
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
                Text("\(index + 1)").font(.heading(18, relativeTo: .headline)).foregroundStyle(Theme.pine)
                    .frame(minWidth: 18, alignment: .leading)
                    .accessibilityHidden(true)
            }
            TextField(placeholder, text: binding(for: row.id), axis: .vertical)
                .focused($focused, equals: row.id)
                .padding(.vertical, 12)
                .accessibilityLabel(numbered ? String(localized: "Step \(index + 1)") : String(localized: "Ingredient \(index + 1)"))
            Button {
                rows.removeAll { $0.id == row.id }
            } label: {
                Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(row.value.isEmpty ? "this line" : row.value)")
        }
        .background(dragging == row.id ? Theme.paper : Color.clear)
        .draggable(row.id.uuidString) {
            Text(row.value.isEmpty ? " " : row.value).padding(10)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 10))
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
            get: { rows.first { $0.id == id }?.value ?? "" },
            set: { new in
                guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
                let parts = new.components(separatedBy: .newlines)
                let kept = parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                if parts.count > 1 && kept.count <= 1 {
                    // Return: finish this row and start the next one.
                    rows[index].value = kept.first ?? ""
                    let next = Row(value: "")
                    rows.insert(next, at: index + 1)
                    focused = next.id
                } else if parts.count > 1 {
                    rows[index].value = kept.first ?? ""
                    let extra = kept.dropFirst().map { Row(value: $0) }
                    rows.insert(contentsOf: extra, at: index + 1)
                    focused = extra.last?.id ?? id
                } else {
                    rows[index].value = new
                }
            }
        )
    }
}
