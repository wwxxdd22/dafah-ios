import AppIntents

/// أوامر تظهر في تطبيق الاختصارات، عشان الإشعارات توقف وترجع تلقائي
struct ResumeDafah: AppIntent {
    static var title: LocalizedStringResource = "شغّل إشعارات دفعة"
    static var description: IntentDescription? = IntentDescription("يطفي وضع النوم ويرجّع الإشعارات.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = Store.shared
        store.setSleep(false)
        store.reschedule()
        try? await Task.sleep(nanoseconds: 500_000_000)
        return .result()
    }
}

struct PauseDafah: AppIntent {
    static var title: LocalizedStringResource = "وقّف إشعارات دفعة"
    static var description: IntentDescription? = IntentDescription("يشغّل وضع النوم ويوقف الإشعارات.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = Store.shared
        store.setSleep(true)
        store.reschedule()
        try? await Task.sleep(nanoseconds: 500_000_000)
        return .result()
    }
}
