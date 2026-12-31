import SwiftUI
import UniformTypeIdentifiers

struct SoundView: View {
    @EnvironmentObject var store: Store
    @State private var importing = false
    @State private var failed = false

    private let bars: [CGFloat] = [8, 20, 26, 14, 22, 10, 16, 8, 12, 6, 4]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Header(title: "الصوت", subtitle: "اضغط زر التشغيل تسمعه قبل تختار")
                    .appear(0)

                HStack(spacing: 14) {
                    Button {
                        store.play(store.settings.sound)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 18))
                            .foregroundColor(Color.white)
                            .frame(width: 52, height: 52)
                            .background(Circle().fill(C.fill))
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel("شغّل الصوت الحالي")

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(store.soundName(store.settings.sound))
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(C.text)
                                .lineLimit(1)
                            Spacer()
                            Text("الصوت الحالي")
                                .font(.system(size: 13))
                                .foregroundColor(C.muted)
                        }
                        HStack(alignment: .center, spacing: 3) {
                            ForEach(bars.indices, id: \.self) { index in
                                Capsule()
                                    .fill(index < 5 ? C.accent : Color.white.opacity(0.25))
                                    .frame(width: 4, height: bars[index])
                            }
                        }
                        .frame(height: 26)
                        .accessibilityHidden(true)
                    }
                }
                .padding(16)
                .glass(18)
                .appear(1)

                VStack(spacing: 0) {
                    ForEach(Store.builtInSounds, id: \.self) { id in
                        soundRow(id: id, custom: nil)
                        if id != Store.builtInSounds.last || !store.settings.customSounds.isEmpty {
                            Rectangle().fill(C.line).frame(height: 1)
                        }
                    }
                    ForEach(store.settings.customSounds) { sound in
                        soundRow(id: "custom:" + sound.file, custom: sound)
                        if sound.id != store.settings.customSounds.last?.id {
                            Rectangle().fill(C.line).frame(height: 1)
                        }
                    }
                }
                .glass(18)
                .appear(2)

                Button {
                    importing = true
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("+ أضف صوتك")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(C.accent)
                        Text("من الملفات. الأطول من 29 ثانية ينقص تلقائي.")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(Press())
                .appear(3)

                Text("الاهتزاز ووضع الصامت يتبعون إعدادات الآيفون نفسه.")
                    .font(.system(size: 13))
                    .foregroundColor(C.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appear(4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [UTType.audio]) { result in
            switch result {
            case .success(let url):
                do {
                    try store.importSound(from: url)
                } catch {
                    failed = true
                }
            case .failure:
                break
            }
        }
        .alert("ما قدرت أقرأ الملف", isPresented: $failed) {
            Button("تمام", role: .cancel) {}
        } message: {
            Text("جرّب ملف صوتي ثاني، مثل mp3 أو m4a أو wav.")
        }
    }

    private func soundRow(id: String, custom: CustomSound?) -> some View {
        let selected = store.settings.sound == id
        return HStack(spacing: 6) {
            Button {
                store.settings.sound = id
                store.play(id)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .stroke(selected ? C.accent : Color.white.opacity(0.3), lineWidth: 2)
                            .frame(width: 20, height: 20)
                        if selected {
                            Circle().fill(C.accent).frame(width: 10, height: 10)
                        }
                    }
                    Text(store.soundName(id))
                        .font(.system(size: 15, weight: selected ? .semibold : .regular))
                        .foregroundColor(C.text)
                        .lineLimit(1)
                    Spacer()
                }
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(Press())
            .accessibilityAddTraits(selected ? .isSelected : [])

            if let sound = custom {
                Button {
                    store.removeSound(sound)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15))
                        .foregroundColor(C.danger)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("احذف " + sound.name)
            }

            if id != "none" {
                Button {
                    store.play(id)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14))
                        .foregroundColor(C.soft)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("شغّل " + store.soundName(id))
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
    }
}
