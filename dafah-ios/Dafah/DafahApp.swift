import SwiftUI
import UserNotifications

@main
struct DafahApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    private let delegate = NotifyDelegate()

    init() {
        UNUserNotificationCenter.current().delegate = delegate
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar-u-nu-latn"))
                .preferredColorScheme(.dark)
                .onAppear {
                    store.askPermission()
                }
                .onChange(of: phase) { value in
                    if value == .active {
                        store.refreshPermission()
                        store.reschedule()
                    }
                }
        }
    }
}

enum Screen: Int, CaseIterable, Identifiable {
    case home, schedule, messages, sound

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "الرئيسية"
        case .schedule: return "الجدولة"
        case .messages: return "الرسائل"
        case .sound: return "الصوت"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .schedule: return "clock"
        case .messages: return "bubble.left"
        case .sound: return "speaker.wave.2"
        }
    }
}

struct RootView: View {
    @State private var tab: Screen = .home

    var body: some View {
        ZStack(alignment: .bottom) {
            Backdrop()
            Group {
                switch tab {
                case .home: HomeView(tab: $tab)
                case .schedule: ScheduleView()
                case .messages: MessagesView()
                case .sound: SoundView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .id(tab)
            TabBar(tab: $tab)
        }
        .animation(.easeOut(duration: 0.2), value: tab)
    }
}

struct TabBar: View {
    @Binding var tab: Screen

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Screen.allCases) { item in
                Button {
                    tab = item
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 20))
                        Text(item.title)
                            .font(.system(size: 12, weight: tab == item ? .semibold : .regular))
                    }
                    .foregroundColor(tab == item ? C.accent : C.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(Press())
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .padding(.top, 6)
        .padding(.horizontal, 8)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Rectangle().fill(C.line).frame(height: 1), alignment: .top)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}
