import SwiftUI

struct NotesView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var editing: Note?
    @State private var mode: EditMode = .inactive

    private var searching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func matches(_ note: Note) -> Bool {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return true }
        if note.title.localizedCaseInsensitiveContains(text) { return true }
        return note.blocks.contains(where: { $0.text.localizedCaseInsensitiveContains(text) })
    }

    private var pinned: [Note] {
        store.notes.filter { $0.pinned && matches($0) }
    }

    private var others: [Note] {
        store.notes.filter { !$0.pinned && matches($0) }
    }

    /// الترتيب ينقفل وقت البحث، لأن القائمة وقتها ناقصة
    private var movePinned: ((IndexSet, Int) -> Void)? {
        if searching { return nil }
        return { from, to in
            store.moveNotes(pinned: true, from: from, to: to)
        }
    }

    private var moveOthers: ((IndexSet, Int) -> Void)? {
        if searching { return nil }
        return { from, to in
            store.moveNotes(pinned: false, from: from, to: to)
        }
    }

    private var countText: String {
        if store.notes.isEmpty { return "اكتب أي شيء تبغى ترجع له" }
        return "\(String(store.notes.count)) ملاحظات"
    }

    private var footer: String {
        if store.notes.isEmpty { return "ما عندك ملاحظات. اضغط «+ ملاحظة» وابدأ." }
        if pinned.isEmpty && others.isEmpty { return "ما لقيت شيء بهالكلمة." }
        if mode == .active { return "اسحب العلامة اللي على طرف الملاحظة عشان ترتبها." }
        return "اسحب الملاحظة عشان تحذفها، واضغط عليها مطوّل عشان تثبتها."
    }

    var body: some View {
        List {
            HStack(spacing: 8) {
                Header(title: "الملاحظات", subtitle: countText)
                if store.notes.count > 1 {
                    SmallButton(title: mode == .active ? "تم" : "ترتيب") {
                        withAnimation {
                            mode = (mode == .active) ? .inactive : .active
                        }
                    }
                }
                SmallButton(title: "+ ملاحظة", filled: true) {
                    create()
                }
            }
            .plainRow(top: 16)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(C.muted)
                    .accessibilityHidden(true)
                TextField("ابحث في ملاحظاتك", text: $query)
                    .font(.system(size: 15))
                    .foregroundColor(C.text)
                    .submitLabel(.search)
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .glass(14)
            .plainRow()

            if !pinned.isEmpty {
                label("المثبتة")
                ForEach(pinned) { note in
                    row(note)
                }
                .onMove(perform: movePinned)
            }

            if !others.isEmpty {
                if !pinned.isEmpty {
                    label("الباقي")
                }
                ForEach(others) { note in
                    row(note)
                }
                .onMove(perform: moveOthers)
            }

            Text(footer)
                .font(.system(size: 13))
                .foregroundColor(C.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .plainRow(top: 10)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, $mode)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: 70)
        }
        .sheet(item: $editing, onDismiss: { store.dropEmptyNotes() }) { note in
            NoteEditor(note: note)
                .inSheet(store)
        }
    }

    private func create() {
        mode = .inactive
        let note = Note()
        store.notes.insert(note, at: 0)
        editing = note
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(C.muted)
            .plainRow(top: 10, bottom: 0)
    }

    private func row(_ note: Note) -> some View {
        Group {
            if mode == .active {
                card(note)
            } else {
                Button {
                    editing = note
                } label: {
                    card(note)
                }
                .buttonStyle(Press())
            }
        }
        .plainRow()
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                store.removeNote(note.id)
            } label: {
                Label("حذف", systemImage: "trash")
            }
        }
        .contextMenu {
            Button {
                store.togglePin(note.id)
            } label: {
                Label(note.pinned ? "إلغاء التثبيت" : "ثبّتها فوق", systemImage: note.pinned ? "pin.slash" : "pin")
            }
            Button(role: .destructive) {
                store.removeNote(note.id)
            } label: {
                Label("حذف", systemImage: "trash")
            }
        }
    }

    private func card(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                if note.pinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 12))
                        .foregroundColor(C.accent)
                        .accessibilityLabel("مثبتة")
                }
                Text(note.title.isEmpty ? "بدون عنوان" : note.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(C.text)
                    .lineLimit(1)
            }
            Text(note.preview)
                .font(.system(size: 14))
                .foregroundColor(C.soft)
                .lineLimit(1)
            Text(stampText(note.updated))
                .font(.system(size: 12))
                .foregroundColor(C.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(16)
    }
}
