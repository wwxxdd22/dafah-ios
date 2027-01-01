import SwiftUI

struct MessagesView: View {
    @EnvironmentObject var store: Store
    @State private var filter: Slot = .anytime
    @State private var editing: Message?
    @State private var selecting = false
    @State private var picked: Set<UUID> = []
    @State private var confirming = false

    private var shown: [Message] {
        filter == .anytime ? store.messages : store.messages.filter { $0.slot == filter }
    }

    private var summary: String {
        let active = store.messages.filter { $0.enabled }.count
        return "\(String(store.messages.count)) رسالة، \(String(active)) مفعّلة"
    }

    private var footer: String {
        if shown.isEmpty { return "ما فيه رسائل هنا. أضف وحدة من زر «+ رسالة»." }
        if selecting { return "اضغط على الرسائل اللي تبغى تحذفها." }
        return "اسحب الرسالة عشان تحذفها، أو اضغط عليها مطوّل لخيارات أكثر."
    }

    var body: some View {
        List {
            HStack(spacing: 8) {
                Header(title: "الرسائل", subtitle: summary)
                if selecting {
                    SmallButton(title: "إلغاء") {
                        stopSelecting()
                    }
                } else {
                    SmallButton(title: "تحديد") {
                        selecting = true
                    }
                    SmallButton(title: "+ رسالة", filled: true) {
                        editing = Message(title: "", body: "")
                    }
                }
            }
            .plainRow(top: 16)

            HStack(spacing: 8) {
                Chip(title: "الكل", on: filter == .anytime) { filter = .anytime }
                Chip(title: Slot.morning.title, on: filter == .morning) { filter = .morning }
                Chip(title: Slot.work.title, on: filter == .work) { filter = .work }
                Chip(title: Slot.night.title, on: filter == .night) { filter = .night }
                Spacer(minLength: 0)
            }
            .plainRow()

            Toggle(isOn: $store.settings.shuffle) {
                Text("ترتيب عشوائي")
                    .font(.system(size: 15))
                    .foregroundColor(C.text)
            }
            .tint(C.fill)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .glass(16)
            .plainRow()

            ForEach(shown) { message in
                row(message)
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
        .safeAreaInset(edge: .bottom) {
            bottomBar
        }
        .sheet(item: $editing) { message in
            EditView(draft: message, isNew: !store.messages.contains(where: { $0.id == message.id }))
                .inSheet(store)
        }
        .confirmationDialog("تحذف الرسائل المحددة؟", isPresented: $confirming, titleVisibility: .visible) {
            Button("احذف \(String(picked.count)) رسالة", role: .destructive) {
                let gone = picked
                store.messages.removeAll { gone.contains($0.id) }
                stopSelecting()
            }
            Button("إلغاء", role: .cancel) {}
        }
    }

    private func stopSelecting() {
        selecting = false
        picked = []
    }

    private func toggle(_ id: UUID) {
        if picked.contains(id) {
            picked.remove(id)
        } else {
            picked.insert(id)
        }
    }

    private func remove(_ id: UUID) {
        store.messages.removeAll { $0.id == id }
    }

    private func flipEnabled(_ id: UUID) {
        guard let index = store.messages.firstIndex(where: { $0.id == id }) else { return }
        store.messages[index].enabled.toggle()
    }

    @ViewBuilder
    private var bottomBar: some View {
        if selecting {
            Button {
                if !picked.isEmpty {
                    confirming = true
                }
            } label: {
                Text(picked.isEmpty ? "حدد الرسائل أول" : "احذف المحدد (\(String(picked.count)))")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(picked.isEmpty ? C.chip : Color(hex: 0xB3261E)))
            }
            .buttonStyle(Press())
            .padding(.horizontal, 20)
            .padding(.bottom, 78)
        } else {
            Color.clear.frame(height: 70)
        }
    }

    private func row(_ message: Message) -> some View {
        let isPicked = picked.contains(message.id)
        return Button {
            if selecting {
                toggle(message.id)
            } else {
                editing = message
            }
        } label: {
            HStack(spacing: 10) {
                if selecting {
                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22))
                        .foregroundColor(isPicked ? C.accent : C.muted)
                }
                card(message)
            }
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .plainRow()
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                remove(message.id)
            } label: {
                Label("حذف", systemImage: "trash")
            }
        }
        .contextMenu {
            Button {
                flipEnabled(message.id)
            } label: {
                Label(message.enabled ? "وقّفها" : "فعّلها", systemImage: message.enabled ? "pause.circle" : "play.circle")
            }
            Button {
                selecting = true
                picked = [message.id]
            } label: {
                Label("حدد أكثر من رسالة", systemImage: "checkmark.circle")
            }
            Button(role: .destructive) {
                remove(message.id)
            } label: {
                Label("حذف", systemImage: "trash")
            }
        }
    }

    private func card(_ message: Message) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Text(message.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(message.enabled ? C.text : C.muted)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text(tag(message))
                    .font(.system(size: 12))
                    .foregroundColor(message.enabled ? C.accent : C.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(message.enabled ? C.tint : C.chip))
            }
            Text(message.body)
                .font(.system(size: 14))
                .foregroundColor(message.enabled ? C.soft : C.muted)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(16)
        .opacity(message.enabled ? 1 : 0.75)
    }

    private func tag(_ message: Message) -> String {
        if !message.enabled { return "موقّفة" }
        if let minute = message.fixedMinute { return clockText(minute) }
        if message.times > 0 { return message.slot.title + " ×" + String(message.times) }
        return message.slot.title
    }
}
