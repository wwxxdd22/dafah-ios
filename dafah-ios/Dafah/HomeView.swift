import SwiftUI
import UIKit
import UserNotifications

struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var tab: Screen
    @State private var panel: Panel?

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 20)) { context in
            content(now: context.date)
        }
        .sheet(item: $panel) { item in
            PanelView(panel: item)
                .inSheet(store)
        }
    }

    private func content(now: Date) -> some View {
        let next = store.upcoming.first(where: { $0.date > now })
        let progress = store.todayProgress(now: now)

        return ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("دفعة")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(C.text)
                    Spacer()
                    statusButton
                }
                .appear(0)

                if store.permission == .denied {
                    permissionCard
                        .appear(1)
                }

                nextCard(next: next, now: now, done: progress.done, total: progress.total)
                    .appear(1)

                if let next = next {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("شكل الإشعار الجاي")
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                        NotePreview(title: next.message.title, text: next.message.body)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glass()
                    .appear(2)
                }

                VStack(spacing: 0) {
                    row("عدد الإشعارات", "\(String(store.dayTimes.count)) في اليوم") { panel = .schedule }
                    divider
                    row("المدة بينها", "كل " + intervalText(store.settings.interval)) { panel = .schedule }
                    divider
                    row("الصوت", store.soundName(store.settings.sound)) { panel = .sound }
                    divider
                    row("مهام اليوم", taskSummary(now)) { tab = .tasks }
                }
                .glass()
                .appear(3)

                Button {
                    store.sendTest()
                } label: {
                    PrimaryLabel(title: "جرّب إشعار الحين")
                }
                .buttonStyle(Press())
                .appear(4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
    }

    // MARK: الحالة

    private var statusText: String {
        if store.sleeping { return "نايم" }
        return store.settings.active ? "شغّال" : "موقّف"
    }

    private var statusColor: Color {
        if store.sleeping { return Color(hex: 0x8FB4FF) }
        return store.settings.active ? Color(hex: 0x4ADE80) : C.muted
    }

    private var statusHint: String {
        if store.sleeping { return "وضع النوم شغال، اضغط عشان تطفيه" }
        return store.settings.active ? "الإشعارات شغالة، اضغط للإيقاف" : "الإشعارات موقفة، اضغط للتشغيل"
    }

    private var statusButton: some View {
        Button {
            if store.sleeping {
                store.setSleep(false)
            } else {
                store.settings.active.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(C.text)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .glass(22)
        }
        .buttonStyle(Press())
        .accessibilityLabel(statusHint)
    }

    private var sleepNote: String {
        if store.wakeMode == "time", let until = store.settings.sleepUntil {
            let day = Calendar.current.isDateInToday(until) ? "اليوم " : "بكرة "
            return "ترجع الإشعارات " + day + clockText(until)
        }
        return "ترجع لما تطفي وضع النوم."
    }

    private func headline(next: Planned?, now: Date) -> String {
        if !store.settings.active { return "الإشعارات موقّفة" }
        if store.sleeping { return "وضع النوم شغّال" }
        guard let next = next else { return "ما فيه شيء مجدول" }
        return relativeText(next.date, from: now)
    }

    private func taskSummary(_ now: Date) -> String {
        let total = store.tasks.count
        if total == 0 { return "ما فيه مهام" }
        let done = store.tasks.filter { store.isDone($0, on: now) }.count
        return "خلصت \(String(done)) من \(String(total))"
    }

    // MARK: البطاقات

    private func nextCard(next: Planned?, now: Date, done: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("الإشعار الجاي")
                Spacer()
                if let next = next {
                    Text(clockText(next.date))
                }
            }
            .font(.system(size: 14))
            .foregroundColor(C.muted)

            Text(headline(next: next, now: now))
                .font(.system(size: 38, weight: .bold))
                .foregroundColor(C.text)
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            if store.sleeping {
                Text(sleepNote)
                    .font(.system(size: 14))
                    .foregroundColor(C.soft)
            } else if total > 0 {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 5) {
                        ForEach(0..<total, id: \.self) { index in
                            Capsule()
                                .fill(index < done ? C.accent : Color.white.opacity(0.14))
                                .frame(height: 6)
                        }
                    }
                    .accessibilityHidden(true)
                    Text("وصلك اليوم \(String(done)) من \(String(total))")
                        .font(.system(size: 13))
                        .foregroundColor(C.muted)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("الإشعارات مقفلة من الآيفون")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(C.text)
            Text("فعّلها من الإعدادات عشان توصلك الرسائل.")
                .font(.system(size: 14))
                .foregroundColor(C.soft)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                PrimaryLabel(title: "افتح الإعدادات")
            }
            .buttonStyle(Press())
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private var divider: some View {
        Rectangle()
            .fill(C.line)
            .frame(height: 1)
    }

    private func row(_ title: String, _ value: String, _ action: @escaping () -> Void) -> some View {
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
}
