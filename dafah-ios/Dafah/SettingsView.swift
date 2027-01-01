import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var panel: Panel?

    private var swipeBinding: Binding<Bool> {
        Binding<Bool>(get: { store.settings.swipePages ?? true }, set: { store.settings.swipePages = $0 })
    }

    private var reverseBinding: Binding<Bool> {
        Binding<Bool>(get: { store.settings.reversePages ?? false }, set: { store.settings.reversePages = $0 })
    }

    private var sleepBinding: Binding<Bool> {
        Binding<Bool>(get: { store.sleeping }, set: { store.setSleep($0) })
    }

    private var wakeBinding: Binding<Int> {
        Binding<Int>(get: { store.wakeMinute }, set: { store.setWake(minute: $0) })
    }

    private var sleepStatus: String {
        let mode = store.wakeMode
        if mode == "time", let until = store.settings.sleepUntil {
            let day = Calendar.current.isDateInToday(until) ? "اليوم " : "بكرة "
            return "نايم الحين. ترجع الإشعارات " + day + clockText(until)
        }
        if mode == "open" { return "نايم الحين. ترجع أول ما تفتح التطبيق المرة الجاية" }
        return "نايم الحين. ترجع لما تطفيه بنفسك"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Header(title: "الضبط", subtitle: "الإشعارات والصوت ووضع النوم")
                    .appear(0)
                linksCard
                    .appear(1)
                sleepCard
                    .appear(2)
                wifiCard
                    .appear(3)
                swipeCard
                    .appear(4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
        .sheet(item: $panel) { item in
            PanelView(panel: item)
                .inSheet(store)
        }
    }

    private var linksCard: some View {
        VStack(spacing: 0) {
            link("الجدولة", "\(String(store.dayTimes.count)) في اليوم") {
                panel = .schedule
            }
            Rectangle()
                .fill(C.line)
                .frame(height: 1)
            link("الصوت", store.soundName(store.settings.sound)) {
                panel = .sound
            }
        }
        .glass(18)
    }

    private func link(_ title: String, _ value: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(C.text)
                Spacer()
                Text(value)
                    .font(.system(size: 15))
                    .foregroundColor(C.muted)
                    .lineLimit(1)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(C.muted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(Press())
    }

    private var sleepCard: some View {
        let mode = store.wakeMode
        return VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: sleepBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("وضع النوم")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(C.text)
                    Text(store.sleeping ? sleepStatus : "يوقف كل الإشعارات لين تصحى")
                        .font(.system(size: 13))
                        .foregroundColor(C.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(C.fill)

            Text("ترجع الإشعارات")
                .font(.system(size: 13))
                .foregroundColor(C.muted)
            HStack(spacing: 8) {
                Chip(title: "الساعة " + clockText(store.wakeMinute), on: mode == "time") {
                    store.setWake(mode: "time")
                }
                Chip(title: "يدوي", on: mode == "manual") {
                    store.setWake(mode: "manual")
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                Chip(title: "أول ما أفتح التطبيق", on: mode == "open") {
                    store.setWake(mode: "open")
                }
                Spacer(minLength: 0)
            }
            if mode == "time" {
                HStack {
                    Text("وقت الرجوع")
                        .font(.system(size: 15))
                        .foregroundColor(C.text)
                    Spacer()
                    DatePicker("وقت الرجوع", selection: minuteBinding(wakeBinding), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(18)
    }

    private var wifiCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("تلقائي مع الواي فاي")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(C.text)
            Text("من تطبيق الاختصارات في الآيفون: أول ما يتصل الواي فاي ترجع الإشعارات لحالها. تسويها مرة وحدة.")
                .font(.system(size: 14))
                .foregroundColor(C.soft)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                panel = .shortcuts
            } label: {
                Text("طريقة الإعداد")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(C.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(C.accent.opacity(0.6), lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(Press())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(18)
    }

    private var swipeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: swipeBinding) {
                Text("السحب يمين ويسار بين الصفحات")
                    .font(.system(size: 15))
                    .foregroundColor(C.text)
            }
            .tint(C.fill)
            if store.settings.swipePages ?? true {
                Toggle(isOn: reverseBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("اعكس اتجاه السحب")
                            .font(.system(size: 15))
                            .foregroundColor(C.text)
                        Text("شغّله إذا حسيت السحب مقلوب")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                    }
                }
                .tint(C.fill)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(18)
    }
}

/// شرح ربط التطبيق بالاختصارات
struct ShortcutsHelp: View {
    private let connect = [
        "افتح تطبيق الاختصارات (Shortcuts) وادخل تبويب الأتمتة (Automation).",
        "اضغط علامة + واختر Wi-Fi، وحدد شبكة البيت.",
        "اختر «تشغيل فورًا» (Run Immediately).",
        "في البحث اكتب دفعة، واختر «شغّل إشعارات دفعة»."
    ]

    private let pause = [
        "الواي فاي في الاختصارات يشتغل عند الاتصال بس، وما له خيار عند الانفصال.",
        "سوّ أتمتة ثانية واختر لها «التركيز» (Focus) مثل تركيز النوم، أو «وضع الطيران».",
        "عند التشغيل اختر «وقّف إشعارات دفعة»، وعند الإيقاف «شغّل إشعارات دفعة»."
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Header(title: "تلقائي مع الواي فاي", subtitle: "تسويها مرة وحدة من تطبيق الاختصارات")
                steps("ترجع الإشعارات أول ما يتصل الواي فاي", connect)
                steps("توقف تلقائي وقت النوم", pause)
                Button {
                    if let url = URL(string: "shortcuts://") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    PrimaryLabel(title: "افتح تطبيق الاختصارات")
                }
                .buttonStyle(Press())
                Text("لو ما لقيت أوامر دفعة في البحث، افتح دفعة مرة وارجع جرّب.")
                    .font(.system(size: 13))
                    .foregroundColor(C.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 64)
            .padding(.bottom, 40)
        }
    }

    private func steps(_ title: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(C.text)
            ForEach(lines.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 10) {
                    Text(String(index + 1))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(C.accent)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(C.tint))
                    Text(lines[index])
                        .font(.system(size: 15))
                        .foregroundColor(C.soft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(18)
    }
}
