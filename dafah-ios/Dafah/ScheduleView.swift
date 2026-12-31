import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject var store: Store
    @State private var customOpen = false

    private let presets = [30, 60, 120, 180]
    private let days: [(number: Int, letter: String, name: String)] = [
        (7, "س", "السبت"), (1, "ح", "الأحد"), (2, "ن", "الاثنين"), (3, "ث", "الثلاثاء"),
        (4, "ر", "الأربعاء"), (5, "خ", "الخميس"), (6, "ج", "الجمعة")
    ]

    private var isCustom: Bool {
        customOpen || !presets.contains(store.settings.interval)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Header(title: "الجدولة", subtitle: "كم إشعار، ومتى، وكم بينها")
                    .appear(0)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("عدد الإشعارات")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(C.text)
                        Text("في اليوم")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                    }
                    Spacer()
                    stepButton("minus", "نقّص") {
                        if store.settings.count > 1 { store.settings.count -= 1 }
                    }
                    Text(String(store.settings.count))
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(C.text)
                        .frame(width: 44)
                    stepButton("plus", "زوّد") {
                        if store.settings.count < 24 { store.settings.count += 1 }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .glass(18)
                .appear(1)

                VStack(alignment: .leading, spacing: 12) {
                    Text("المدة بين كل إشعار")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(C.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets, id: \.self) { value in
                                Chip(title: intervalText(value), on: !isCustom && store.settings.interval == value) {
                                    customOpen = false
                                    store.settings.interval = value
                                }
                            }
                            Chip(title: "مدة مخصصة", on: isCustom, dashed: true) {
                                customOpen = true
                            }
                        }
                    }
                    if isCustom {
                        Stepper(value: $store.settings.interval, in: 5...720, step: 5) {
                            Text("كل " + intervalText(store.settings.interval))
                                .font(.system(size: 15))
                                .foregroundColor(C.text)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass(18)
                .appear(2)

                HStack(spacing: 12) {
                    timeCard("يبدأ من", $store.settings.start)
                    timeCard("يوقف عند", $store.settings.end)
                }
                .appear(3)

                VStack(alignment: .leading, spacing: 12) {
                    Text("الأيام")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(C.text)
                    HStack(spacing: 6) {
                        ForEach(days, id: \.number) { day in
                            let on = store.settings.days.contains(day.number)
                            Button {
                                toggle(day.number)
                            } label: {
                                Text(day.letter)
                                    .font(.system(size: 14, weight: on ? .semibold : .regular))
                                    .foregroundColor(on ? C.accent : C.muted)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? C.tint : C.chip))
                            }
                            .buttonStyle(Press())
                            .accessibilityLabel(day.name)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass(18)
                .appear(4)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("أوقات اليوم")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(C.text)
                        Spacer()
                        Text("\(String(store.dayTimes.count)) إشعارات")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(store.dayTimes, id: \.self) { minute in
                            Text(clockText(minute))
                                .font(.system(size: 13))
                                .foregroundColor(C.soft)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(C.chip))
                        }
                    }
                    if store.dayTimes.count < store.settings.count {
                        Text("الوقت يكفي \(String(store.dayTimes.count)) بس. وسّع الوقت أو قلّل المدة.")
                            .font(.system(size: 13))
                            .foregroundColor(C.accent)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass(18)
                .appear(5)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
    }

    private func toggle(_ day: Int) {
        var list = store.settings.days
        if let index = list.firstIndex(of: day) {
            list.remove(at: index)
        } else {
            list.append(day)
        }
        store.settings.days = list.sorted()
    }

    private func stepButton(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(C.text)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(C.chip))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line, lineWidth: 1))
        }
        .buttonStyle(Press())
        .accessibilityLabel(label)
    }

    private func timeCard(_ title: String, _ minute: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(C.muted)
            DatePicker(title, selection: minuteBinding(minute), displayedComponents: .hourAndMinute)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(18)
    }
}
