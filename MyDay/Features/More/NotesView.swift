import SwiftUI
import SwiftData

struct NotesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Note.updatedAt, order: .reverse) private var notes: [Note]
    @State private var search = ""
    @State private var creating = false

    private var filtered: [Note] {
        let list = search.isEmpty ? notes : notes.filter { $0.text.localizedCaseInsensitiveContains(search) }
        return list.sorted { ($0.isPinned ? 1 : 0, $0.updatedAt) > ($1.isPinned ? 1 : 0, $1.updatedAt) }
    }

    var body: some View {
        List {
            if filtered.isEmpty {
                EmptyStateView(systemImage: "note.text", title: "No notes", message: "Quick thoughts, ideas, lists: tap the pencil.")
                    .listRowBackground(Color.clear)
            }
            ForEach(filtered) { n in
                NavigationLink { NoteEditorView(note: n) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            if n.isPinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(Theme.accent) }
                            Text(n.title).font(.headline).lineLimit(1)
                        }
                        HStack(spacing: 6) {
                            Text(Fmt.relativeDay(n.updatedAt)).foregroundStyle(.secondary)
                            Text(n.preview).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .font(.subheadline)
                    }
                    .padding(.vertical, 2)
                }
                .swipeActions(edge: .leading) {
                    Button { n.isPinned.toggle(); try? context.save() } label: { Label(n.isPinned ? "Unpin" : "Pin", systemImage: "pin") }.tint(Theme.accent)
                }
            }
            .onDelete { idx in idx.map { filtered[$0] }.forEach { context.delete($0) }; try? context.save() }
        }
        .searchable(text: $search)
        .navigationTitle("Notes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { NoteEditorView(note: nil) } label: { Image(systemName: "square.and.pencil").font(.title3) }
            }
        }
    }
}

struct NoteEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let note: Note?
    @State private var text = ""
    @State private var created: Note?
    @FocusState private var focused: Bool

    var body: some View {
        TextEditor(text: $text)
            .focused($focused)
            .padding(.horizontal, 12)
            .scrollContentBackground(.hidden)
            .background(Color(.systemBackground))
            .navigationTitle(note == nil && created == nil ? "New note" : "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { persist(); dismiss() }.bold() }
                if let n = note ?? created {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: n.text) { Image(systemName: "square.and.arrow.up") }
                    }
                }
            }
            .onAppear {
                text = note?.text ?? ""
                if note == nil { focused = true }
            }
            .onDisappear { persist() }
    }

    private func persist() {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let n = note ?? created {
            if clean.isEmpty { context.delete(n) }
            else if n.text != text { n.text = text; n.updatedAt = Date() }
        } else if !clean.isEmpty {
            let n = Note(text: text)
            context.insert(n)
            created = n
        }
        try? context.save()
    }
}
