import SwiftUI

let weekDays: [(number: Int, letter: String, name: String)] = [
    (7, "س", "السبت"), (1, "ح", "الأحد"), (2, "ن", "الاثنين"), (3, "ث", "الثلاثاء"),
    (4, "ر", "الأربعاء"), (5, "خ", "الخميس"), (6, "ج", "الجمعة")
]

/// الصفحات اللي تنفتح كورقة من الرئيسية أو الضبط
enum Panel: String, Identifiable {
    case schedule, sound, shortcuts

    var id: String { rawValue }
}

extension View {
    /// صف داخل List بدون خلفية ولا فواصل
    func plainRow(top: CGFloat = 6, bottom: CGFloat = 6) -> some View {
        self
            .listRowInsets(EdgeInsets(top: top, leading: 20, bottom: bottom, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    /// الورقة ما تورث إعدادات التطبيق دايم، فنعيدها هنا
    func inSheet(_ store: Store) -> some View {
        self
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar-u-nu-latn"))
            .preferredColorScheme(.dark)
    }
}

struct PanelView: View {
    let panel: Panel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Backdrop()
            content
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Text("إغلاق")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(C.text)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .glass(20)
            }
            .buttonStyle(Press())
            .padding(.top, 16)
            .padding(.trailing, 16)
        }
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private var content: some View {
        switch panel {
        case .schedule: ScheduleView()
        case .sound: SoundView()
        case .shortcuts: ShortcutsHelp()
        }
    }
}

struct SmallButton: View {
    let title: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(filled ? Color.white : C.text)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(filled ? C.fill : C.chip))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line, lineWidth: 1))
        }
        .buttonStyle(Press())
    }
}

struct DayPills: View {
    let selected: [Int]
    let toggle: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(weekDays, id: \.number) { day in
                pill(day.number, day.letter, day.name)
            }
        }
    }

    private func pill(_ number: Int, _ letter: String, _ name: String) -> some View {
        let on = selected.contains(number)
        return Button {
            toggle(number)
        } label: {
            Text(letter)
                .font(.system(size: 14, weight: on ? .semibold : .regular))
                .foregroundColor(on ? C.accent : C.muted)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? C.tint : C.chip))
        }
        .buttonStyle(Press())
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct CheckBox: View {
    let on: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(on ? C.fill : Color.clear)
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(on ? C.fill : Color.white.opacity(0.35), lineWidth: 2)
            if on {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color.white)
            }
        }
        .frame(width: 22, height: 22)
    }
}

/// دائرة المهمة: فاضية أو عليها صح
struct DoneCircle: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(on ? C.fill : Color.clear)
            Circle()
                .stroke(on ? C.fill : C.accent, lineWidth: 2)
            if on {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color.white)
            }
        }
        .frame(width: 26, height: 26)
    }
}
