import SwiftUI
import UIKit
import UserNotifications

struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var tab: Screen

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 20)) { context in
            content(now: context.date)
        }
    }

    private func content(now: Date) -> some View {
        let next = store.upcoming.first { $0.date > now }
        let progress = store.todayProgress(now: now)

        return ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("دفعة")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(C.text)
                    Spacer()
                    Button {
                        store.settings.active.toggle()
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(store.settings.active ? Color(hex: 0x4ADE80) : C.muted)
                                .frame(width: 8, height: 8)
                            Text(store.settings.active ? "شغّال" : "موقّف")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(C.text)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .glass(22)
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel(store.settings.active ? "الإشعارات شغالة، اضغط للإيقاف" : "الإشعارات موقفة، اضغط للتشغيل")
                }
                .appear(0)

                if store.permission == .denied {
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
                    .appear(1)
                }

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

                    if progress.total > 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 5) {
                                ForEach(0..<progress.total, id: \.self) { index in
                                    Capsule()
                                        .fill(index < progress.done ? C.accent : Color.white.opacity(0.14))
                                        .frame(height: 6)
                                }
                            }
                            .accessibilityHidden(true)
                            Text("وصلك اليوم \(String(progress.done)) من \(String(progress.total))")
                                .font(.system(size: 13))
                                .foregroundColor(C.muted)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass()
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
                    row("عدد الإشعارات", "\(String(store.dayTimes.count)) في اليوم", .schedule)
                    Rectangle().fill(C.line).frame(height: 1)
                    row("المدة بينها", "كل " + intervalText(store.settings.interval), .schedule)
                    Rectangle().fill(C.line).frame(height: 1)
                    row("الصوت", store.soundName(store.settings.sound), .sound)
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

    private func headline(next: Planned?, now: Date) -> String {
        if !store.settings.active { return "الإشعارات موقّفة" }
        guard let next = next else { return "ما فيه شيء مجدول" }
        return relativeText(next.date, from: now)
    }

    private func row(_ title: String, _ value: String, _ target: Screen) -> some View {
        Button {
            tab = target
        } label: {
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
