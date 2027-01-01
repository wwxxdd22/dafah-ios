import SwiftUI

/// محرر الملاحظة: كل سطر له نوع (نص، عنوان، نقطة، مهمة)، والعريض ينطبق على السطر كله
struct NoteEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var note: Note
    @State private var current: UUID?
    @FocusState private var focus: UUID?

    private var ordered: [Note] {
        store.notes.filter { $0.pinned } + store.notes.filter { !$0.pinned }
    }

    private var position: Int? {
        ordered.firstIndex(where: { $0.id == note.id })
    }

    private var active: NoteBlock? {
        note.blocks.first(where: { $0.id == current })
    }

    private var lastEdit: Date {
        store.notes.first(where: { $0.id == note.id })?.updated ?? note.updated
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    topBar
                    TextField("العنوان", text: $note.title)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(C.text)
                        .submitLabel(.next)
                        .onSubmit {
                            focusFirst()
                        }
                        .padding(.top, 12)
                    Text("آخر تعديل " + stampText(lastEdit))
                        .font(.system(size: 13))
                        .foregroundColor(C.muted)
                        .padding(.bottom, 8)
                    ForEach(note.blocks) { item in
                        line(item)
                    }
                    Button {
                        appendLine()
                    } label: {
                        Text("+ سطر جديد")
                            .font(.system(size: 15))
                            .foregroundColor(C.accent)
                            .frame(height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(Press())
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            toolbar
        }
        .presentationDragIndicator(.visible)
        .onChange(of: note) { value in
            store.saveNote(value)
        }
        .onChange(of: focus) { value in
            if let value = value {
                current = value
            }
        }
    }

    // MARK: الشريط العلوي

    private var topBar: some View {
        let count = ordered.count
        let index = position ?? 0
        return HStack(spacing: 6) {
            Button {
                dismiss()
            } label: {
                Text("تم")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Color.white)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(C.fill))
            }
            .buttonStyle(Press())
            Spacer(minLength: 4)
            arrow("chevron.backward", "الملاحظة السابقة", enabled: index > 0) {
                go(-1)
            }
            Text("\(String(index + 1)) من \(String(max(1, count)))")
                .font(.system(size: 13))
                .foregroundColor(C.muted)
            arrow("chevron.forward", "الملاحظة التالية", enabled: index < count - 1) {
                go(1)
            }
            Spacer(minLength: 4)
            Button {
                note.pinned.toggle()
            } label: {
                Image(systemName: note.pinned ? "pin.fill" : "pin")
                    .font(.system(size: 16))
                    .foregroundColor(note.pinned ? C.accent : C.soft)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(note.pinned ? C.tint : C.chip))
            }
            .buttonStyle(Press())
            .accessibilityLabel(note.pinned ? "إلغاء التثبيت" : "ثبّت الملاحظة")
        }
    }

    private func arrow(_ icon: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(C.text)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(Press())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private func go(_ delta: Int) {
        guard let index = position else { return }
        let list = ordered
        let target = index + delta
        if target < 0 || target >= list.count { return }
        focus = nil
        current = nil
        note = list[target]
    }

    // MARK: السطور

    private func hint(_ kind: BlockKind) -> String {
        switch kind {
        case .text: return "اكتب هنا"
        case .heading: return "عنوان"
        case .bullet: return "نقطة"
        case .check: return "مهمة"
        }
    }

    private func line(_ item: NoteBlock) -> some View {
        let struck = item.kind == .check && item.done
        let heavy = item.kind == .heading || item.bold
        return HStack(alignment: .top, spacing: 8) {
            if item.kind == .bullet {
                Circle()
                    .fill(C.accent)
                    .frame(width: 6, height: 6)
                    .padding(.top, 9)
                    .padding(.horizontal, 4)
                    .accessibilityHidden(true)
            }
            if item.kind == .check {
                Button {
                    edit(item.id) { block in
                        block.done.toggle()
                    }
                } label: {
                    CheckBox(on: item.done)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(Press())
                .accessibilityLabel(item.done ? "خلصت، اضغط للتراجع" : "علّم خلصت")
            }
            TextField(hint(item.kind), text: textBinding(item.id), axis: .vertical)
                .font(.system(size: item.kind == .heading ? 20 : 16, weight: heavy ? .bold : .regular))
                .foregroundColor(struck ? C.muted : C.text)
                .strikethrough(struck)
                .focused($focus, equals: item.id)
                .padding(.top, item.kind == .check ? 4 : 0)
                .onChange(of: item.text) { value in
                    if value.contains("\n") {
                        split(item.id)
                    }
                }
        }
        .padding(.vertical, item.kind == .heading ? 6 : 3)
    }

    private func textBinding(_ id: UUID) -> Binding<String> {
        Binding<String>(
            get: {
                note.blocks.first(where: { $0.id == id })?.text ?? ""
            },
            set: { value in
                edit(id) { block in
                    block.text = value
                }
            }
        )
    }

    private func edit(_ id: UUID?, _ change: (inout NoteBlock) -> Void) {
        guard let index = note.blocks.firstIndex(where: { $0.id == id }) else { return }
        var copy = note.blocks[index]
        change(&copy)
        note.blocks[index] = copy
    }

    private func focusSoon(_ id: UUID) {
        current = id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            focus = id
        }
    }

    private func focusFirst() {
        if let first = note.blocks.first {
            focusSoon(first.id)
        }
    }

    /// زر الإدخال يفتح سطر جديد من نفس النوع. ولو سطر القائمة فاضي يرجع نص عادي
    private func split(_ id: UUID) {
        guard let index = note.blocks.firstIndex(where: { $0.id == id }) else { return }
        let block = note.blocks[index]
        let parts = block.text.components(separatedBy: "\n")
        let head = parts.first ?? ""
        let rest = Array(parts.dropFirst())
        let inList = block.kind == .bullet || block.kind == .check
        let restEmpty = rest.allSatisfy { $0.isEmpty }

        var blocks = note.blocks
        if inList && head.isEmpty && restEmpty {
            blocks[index].text = ""
            blocks[index].kind = .text
            note.blocks = blocks
            return
        }

        blocks[index].text = head
        var added: [NoteBlock] = []
        for text in rest {
            var next = NoteBlock()
            next.kind = inList ? block.kind : .text
            next.text = text
            added.append(next)
        }
        blocks.insert(contentsOf: added, at: index + 1)
        note.blocks = blocks
        if let last = added.last {
            focusSoon(last.id)
        }
    }

    private func appendLine() {
        let next = NoteBlock()
        note.blocks.append(next)
        focusSoon(next.id)
    }

    private func removeCurrent() {
        guard let index = note.blocks.firstIndex(where: { $0.id == current }) else { return }
        var blocks = note.blocks
        blocks.remove(at: index)
        if blocks.isEmpty {
            blocks.append(NoteBlock())
        }
        note.blocks = blocks
        let next = blocks[min(max(0, index - 1), blocks.count - 1)]
        focusSoon(next.id)
    }

    // MARK: شريط التنسيق

    private func setKind(_ kind: BlockKind) {
        edit(current) { block in
            block.kind = (block.kind == kind) ? .text : kind
        }
    }

    private var toolbar: some View {
        let block = active
        return HStack(spacing: 4) {
            tool("عريض", on: block?.bold ?? false) {
                edit(current) { item in
                    item.bold.toggle()
                }
            }
            tool("عنوان", on: block?.kind == .heading) {
                setKind(.heading)
            }
            tool("قائمة", on: block?.kind == .bullet) {
                setKind(.bullet)
            }
            tool("مهمة", on: block?.kind == .check) {
                setKind(.check)
            }
            Spacer(minLength: 0)
            Button {
                removeCurrent()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 16))
                    .foregroundColor(C.danger)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(Press())
            .disabled(block == nil)
            .opacity(block == nil ? 0.4 : 1)
            .accessibilityLabel("احذف السطر")
        }
        .padding(4)
        .glass(16)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func tool(_ title: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        let usable = active != nil
        return Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: on ? .bold : .regular))
                .foregroundColor(Color.white)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? C.fill : Color.clear))
        }
        .buttonStyle(Press())
        .disabled(!usable)
        .opacity(usable ? 1 : 0.5)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
