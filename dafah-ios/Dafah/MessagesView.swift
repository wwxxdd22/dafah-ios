import SwiftUI

struct MessagesView: View {
    @EnvironmentObject var store: Store
    @State private var filter: Slot = .anytime
    @State private var editing: Message?

    private var shown: [Message] {
        filter == .anytime ? store.messages : store.messages.filter { $0.slot == filter }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                HStack {
                    Header(title: "الرسائل",
                           subtitle: "\(String(store.messages.count)) رسالة، \(String(store.messages.filter { $0.enabled }.count)) مفعّلة")
                    Button {
                        editing = Message(title: "", body: "")
                    } label: {
                        Text("+ رسالة")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Color.white)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(C.fill))
                    }
                    .buttonStyle(Press())
                }
                .appear(0)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(title: "الكل", on: filter == .anytime) { filter = .anytime }
                        Chip(title: Slot.morning.title, on: filter == .morning) { filter = .morning }
                        Chip(title: Slot.work.title, on: filter == .work) { filter = .work }
                        Chip(title: Slot.night.title, on: filter == .night) { filter = .night }
                    }
                }
                .appear(1)

                Toggle(isOn: $store.settings.shuffle) {
                    Text("ترتيب عشوائي")
                        .font(.system(size: 15))
                        .foregroundColor(C.text)
                }
                .tint(C.fill)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .glass(16)
                .appear(2)

                ForEach(shown) { message in
                    Button {
                        editing = message
                    } label: {
                        card(message)
                    }
                    .buttonStyle(Press())
                }

                if shown.isEmpty {
                    Text("ما فيه رسائل هنا. أضف وحدة من زر «+ رسالة».")
                        .font(.system(size: 14))
                        .foregroundColor(C.muted)
                        .padding(.top, 20)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
        .sheet(item: $editing) { message in
            EditView(draft: message, isNew: !store.messages.contains { $0.id == message.id })
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar-u-nu-latn"))
                .preferredColorScheme(.dark)
        }
    }

    private func card(_ message: Message) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Text(message.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(message.enabled ? C.text : C.muted)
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
        return message.slot.title
    }
}
