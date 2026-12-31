import SwiftUI

struct EditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var draft: Message
    let isNew: Bool

    private var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Button {
                            dismiss()
                        } label: {
                            Text("إلغاء")
                                .font(.system(size: 15))
                                .foregroundColor(C.soft)
                                .frame(height: 44)
                        }
                        Spacer()
                        Text(isNew ? "رسالة جديدة" : "تعديل رسالة")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(C.text)
                        Spacer()
                        Button {
                            save()
                        } label: {
                            Text("حفظ")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Color.white)
                                .padding(.horizontal, 16)
                                .frame(height: 44)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(C.fill))
                        }
                        .buttonStyle(Press())
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.5)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("العنوان", count: draft.title.count, limit: 40)
                        TextField("مثال: ابدأ بالثقيلة", text: $draft.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(C.text)
                            .padding(.horizontal, 14)
                            .frame(height: 50)
                            .glass(14)
                            .onChange(of: draft.title) { value in
                                if value.count > 40 { draft.title = String(value.prefix(40)) }
                            }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("النص", count: draft.body.count, limit: 120)
                        TextEditor(text: $draft.body)
                            .font(.system(size: 15))
                            .foregroundColor(C.text)
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(height: 96)
                            .glass(14)
                            .onChange(of: draft.body) { value in
                                if value.count > 120 { draft.body = String(value.prefix(120)) }
                            }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("متى تطلع")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Slot.allCases) { slot in
                                    Chip(title: slot.title, on: draft.fixedMinute == nil && draft.slot == slot) {
                                        draft.fixedMinute = nil
                                        draft.slot = slot
                                    }
                                }
                                Chip(title: "وقت محدد", on: draft.fixedMinute != nil, dashed: true) {
                                    if draft.fixedMinute == nil { draft.fixedMinute = 540 }
                                }
                            }
                        }
                        if draft.fixedMinute != nil {
                            HStack {
                                Text("توصلك كل يوم الساعة")
                                    .font(.system(size: 15))
                                    .foregroundColor(C.text)
                                Spacer()
                                DatePicker("الوقت", selection: minuteBinding(fixedBinding), displayedComponents: .hourAndMinute)
                                    .labelsHidden()
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 52)
                            .glass(16)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 0) {
                        Menu {
                            Button("نفس العام") { draft.sound = nil }
                            ForEach(store.allSoundIDs, id: \.self) { id in
                                Button(store.soundName(id)) { draft.sound = id }
                            }
                        } label: {
                            HStack {
                                Text("صوت هالرسالة")
                                    .font(.system(size: 15))
                                    .foregroundColor(C.text)
                                Spacer()
                                Text(draft.sound.map { store.soundName($0) } ?? "نفس العام")
                                    .font(.system(size: 15))
                                    .foregroundColor(C.muted)
                                    .lineLimit(1)
                                Image(systemName: "chevron.forward")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(C.muted)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        Rectangle().fill(C.line).frame(height: 1)
                        Toggle(isOn: $draft.enabled) {
                            Text("مفعّلة")
                                .font(.system(size: 15))
                                .foregroundColor(C.text)
                        }
                        .tint(C.fill)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                    }
                    .glass(16)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("كذا بتوصلك")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                        NotePreview(title: draft.title, text: draft.body, trailing: "الحين")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if !isNew {
                        Button {
                            store.messages.removeAll { $0.id == draft.id }
                            dismiss()
                        } label: {
                            Text("احذف الرسالة")
                                .font(.system(size: 15))
                                .foregroundColor(C.danger)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(C.danger.opacity(0.4), lineWidth: 1))
                        }
                        .buttonStyle(Press())
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 30)
            }
        }
    }

    private var fixedBinding: Binding<Int> {
        Binding<Int>(get: { draft.fixedMinute ?? 540 }, set: { draft.fixedMinute = $0 })
    }

    private func fieldLabel(_ title: String, count: Int, limit: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(String(count)) / \(String(limit))")
        }
        .font(.system(size: 13))
        .foregroundColor(C.muted)
    }

    private func save() {
        var message = draft
        message.title = message.title.trimmingCharacters(in: .whitespacesAndNewlines)
        message.body = message.body.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = store.messages.firstIndex(where: { $0.id == message.id }) {
            store.messages[index] = message
        } else {
            store.messages.insert(message, at: 0)
        }
        dismiss()
    }
}
