import SwiftUI
import UserNotifications

@main
struct DafahApp: App {
    @StateObject private var store = Store.shared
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
                    store.rollDay()
                    store.wakeIfDue(returned: false)
                    store.askPermission()
                }
                .onChange(of: phase) { value in
                    if value == .background {
                        store.wentBackground = true
                    }
                    if value == .active {
                        store.rollDay()
                        store.wakeIfDue(returned: store.wentBackground)
                        store.wentBackground = false
                        store.refreshPermission()
                        store.reschedule()
                    }
                }
        }
    }
}

enum Screen: Int, CaseIterable, Identifiable {
    case home, tasks, notes, messages, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "الرئيسية"
        case .tasks: return "المهام"
        case .notes: return "الملاحظات"
        case .messages: return "الرسائل"
        case .settings: return "الضبط"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .tasks: return "checkmark.circle"
        case .notes: return "note.text"
        case .messages: return "bubble.left"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab: Screen = .home

    /// ترتيب الصفحات في السحب. ينعكس من الضبط لو الاتجاه طلع مقلوب على الجهاز
    private var order: [Screen] {
        if store.settings.reversePages ?? false {
            return Array(Screen.allCases.reversed())
        }
        return Screen.allCases
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Backdrop()
            if store.settings.swipePages ?? true {
                TabView(selection: $tab) {
                    ForEach(order) { screen in
                        page(screen)
                            .tag(screen)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            } else {
                page(tab)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                    .id(tab)
            }
            TabBar(tab: $tab)
        }
        .animation(.easeOut(duration: 0.2), value: tab)
    }

    @ViewBuilder
    private func page(_ screen: Screen) -> some View {
        switch screen {
        case .home: HomeView(tab: $tab)
        case .tasks: TasksView()
        case .notes: NotesView()
        case .messages: MessagesView()
        case .settings: SettingsView()
        }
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
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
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
        .padding(.horizontal, 6)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Rectangle().fill(C.line).frame(height: 1), alignment: .top)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}
