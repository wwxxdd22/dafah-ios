import SwiftUI
import UserNotifications
import AVFoundation
import AudioToolbox

enum Slot: String, Codable, CaseIterable, Identifiable {
    case anytime, morning, work, night

    var id: String { rawValue }

    var title: String {
        switch self {
        case .anytime: return "أي وقت"
        case .morning: return "الصبح"
        case .work: return "الشغل"
        case .night: return "الليل"
        }
    }

    static func at(_ minute: Int) -> Slot {
        if minute < 720 { return .morning }
        if minute < 1080 { return .work }
        return .night
    }
}

struct Message: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var body: String
    var slot: Slot = .anytime
    var fixedMinute: Int? = nil
    var sound: String? = nil
    var enabled = true
    // الحقلين الجايين انضافوا بعد أول نسخة، فلازم يبقون اختياريين عشان الرسائل المحفوظة قبل تنقرأ
    var repeatCount: Int? = nil
    var days: [Int]? = nil

    /// كم مرة مضمونة في اليوم. صفر يعني تطلع حسب الدور
    var times: Int { max(0, repeatCount ?? 0) }

    func allowed(on weekday: Int) -> Bool {
        guard let days = days else { return true }
        return days.contains(weekday)
    }
}

struct CustomSound: Codable, Identifiable, Equatable {
    var file: String
    var name: String
    var id: String { file }
}

struct Prefs: Codable, Equatable {
    var active = true
    var count = 8
    var interval = 120
    var start = 480
    var end = 1320
    var days: [Int] = [1, 2, 3, 4, 5, 7]
    var shuffle = true
    var sound = "soft"
    var customSounds: [CustomSound] = []
    // اللي تحت انضاف بعد أول نسخة، فيبقى اختياري عشان الإعدادات المحفوظة قبل تنقرأ
    var sleepOn: Bool? = nil
    var wakeMode: String? = nil
    var wakeMinute: Int? = nil
    var sleepUntil: Date? = nil
    var swipePages: Bool? = nil
    var reversePages: Bool? = nil
}

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    /// كل كم دقيقة يذكّر. صفر يعني بدون تذكير
    var remind = 60
    var daily = false
    /// رقم اليوم اللي خلصت فيه
    var doneDay: Int? = nil
}

enum BlockKind: String, Codable {
    case text, heading, bullet, check
}

struct NoteBlock: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: BlockKind = .text
    var text = ""
    var bold = false
    var done = false
}

struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var blocks: [NoteBlock] = [NoteBlock()]
    var pinned = false
    var updated = Date()

    var isEmpty: Bool {
        if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        return blocks.allSatisfy { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var preview: String {
        for block in blocks {
            let line = block.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty { return line }
        }
        return "بدون نص"
    }
}

struct Planned: Identifiable {
    let id = UUID()
    let date: Date
    let message: Message
}

/// تذكير واحد يجمع كل المهام اللي وقتها نفس الدقيقة
struct Reminder: Identifiable {
    let id = UUID()
    let date: Date
    let tasks: [TaskItem]
}

private struct Seed: Decodable {
    let t: String
    let b: String
}

final class NotifyDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published var settings: Prefs {
        didSet { if settings != oldValue { changed() } }
    }
    @Published var messages: [Message] {
        didSet { if messages != oldValue { changed() } }
    }
    @Published var tasks: [TaskItem] {
        didSet { if tasks != oldValue { changed() } }
    }
    @Published var notes: [Note] {
        didSet { if notes != oldValue { write(notes, "notes") } }
    }
    @Published var upcoming: [Planned] = []
    @Published var reminders: [Reminder] = []
    @Published var permission: UNAuthorizationStatus = .notDetermined

    var wentBackground = false
    private var pending: Task<Void, Never>?
    private var player: AVAudioPlayer?

    static let builtInSounds = ["soft", "bell", "pulse", "default", "none"]

    init() {
        settings = Store.read(Prefs.self, "settings") ?? Prefs()
        messages = Store.read([Message].self, "messages") ?? Store.seedMessages()
        tasks = Store.read([TaskItem].self, "tasks") ?? []
        notes = Store.read([Note].self, "notes") ?? []
    }

    private static func seedMessages() -> [Message] {
        guard let url = Bundle.main.url(forResource: "messages", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let seed = try? JSONDecoder().decode([String: [Seed]].self, from: data) else {
            return [Message(title: "ابدأ بالثقيلة", body: "خلّصها الصبح، وبقية اليوم عليك هيّن.", slot: .morning)]
        }
        var out: [Message] = []
        let groups: [(String, Slot)] = [("morning", .morning), ("noon", .work), ("night", .night)]
        for (key, slot) in groups {
            for item in seed[key] ?? [] {
                out.append(Message(title: item.t, body: item.b, slot: slot))
            }
        }
        return out
    }

    // MARK: الحفظ

    private static func read<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func write<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func changed() {
        write(settings, "settings")
        write(messages, "messages")
        write(tasks, "tasks")
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return }
            self.reschedule()
        }
    }

    // MARK: الإذن

    func askPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
            Task { @MainActor in
                self.refreshPermission()
                self.reschedule()
            }
        }
    }

    func refreshPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { current in
            let status = current.authorizationStatus
            Task { @MainActor in
                self.permission = status
            }
        }
    }

    // MARK: وضع النوم

    var sleeping: Bool { settings.sleepOn ?? false }
    var wakeMode: String { settings.wakeMode ?? "time" }
    var wakeMinute: Int { settings.wakeMinute ?? settings.start }

    func nextWake(minute: Int, from now: Date = Date()) -> Date {
        let cal = Calendar.current
        let today = cal.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now) ?? now
        if today > now { return today }
        return cal.date(byAdding: .day, value: 1, to: today) ?? today
    }

    func setSleep(_ on: Bool) {
        var next = settings
        next.sleepOn = on
        next.sleepUntil = on ? nextWake(minute: wakeMinute) : nil
        settings = next
    }

    func setWake(mode: String) {
        var next = settings
        next.wakeMode = mode
        settings = next
    }

    func setWake(minute: Int) {
        var next = settings
        next.wakeMinute = minute
        if sleeping { next.sleepUntil = nextWake(minute: minute) }
        settings = next
    }

    /// ينادى أول ما ينفتح التطبيق: يطفي وضع النوم إذا جاء وقته
    func wakeIfDue(returned: Bool) {
        guard sleeping else { return }
        if wakeMode == "time" {
            if let until = settings.sleepUntil, Date() >= until { setSleep(false) }
        } else if wakeMode == "open" && returned {
            setSleep(false)
        }
    }

    /// من متى تبدأ الجدولة. nil يعني لا تجدول شيء
    func planStart(_ now: Date) -> Date? {
        if !settings.active { return nil }
        if !sleeping { return now }
        if wakeMode == "time", let until = settings.sleepUntil { return max(now, until) }
        return nil
    }

    // MARK: المهام

    func isDone(_ task: TaskItem, on date: Date = Date()) -> Bool {
        task.doneDay == dayNumber(date)
    }

    func addTask(_ title: String) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return }
        tasks.append(TaskItem(title: clean))
    }

    func updateTask(_ id: UUID, _ edit: (inout TaskItem) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        var copy = tasks[index]
        edit(&copy)
        tasks[index] = copy
    }

    func toggleDone(_ id: UUID) {
        let today = dayNumber(Date())
        updateTask(id) { item in
            item.doneDay = (item.doneDay == today) ? nil : today
        }
    }

    func removeTask(_ id: UUID) {
        tasks.removeAll { $0.id == id }
    }

    /// أول ما يبدأ يوم جديد: المهام المنتهية اللي ما تتكرر تنشال
    func rollDay() {
        let today = dayNumber(Date())
        let kept = tasks.filter { $0.daily || $0.doneDay == nil || $0.doneDay == today }
        if kept.count != tasks.count { tasks = kept }
    }

    // MARK: الملاحظات

    func saveNote(_ note: Note) {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else {
            notes.insert(note, at: 0)
            return
        }
        if notes[index] == note { return }
        var copy = note
        copy.updated = Date()
        notes[index] = copy
    }

    func removeNote(_ id: UUID) {
        notes.removeAll { $0.id == id }
    }

    func togglePin(_ id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].pinned.toggle()
    }

    func moveNotes(pinned: Bool, from: IndexSet, to: Int) {
        var top = notes.filter { $0.pinned }
        var rest = notes.filter { !$0.pinned }
        if pinned {
            top.move(fromOffsets: from, toOffset: to)
        } else {
            rest.move(fromOffsets: from, toOffset: to)
        }
        notes = top + rest
    }

    func dropEmptyNotes() {
        let kept = notes.filter { !$0.isEmpty }
        if kept.count != notes.count { notes = kept }
    }

    // MARK: الأصوات

    var allSoundIDs: [String] {
        Store.builtInSounds + settings.customSounds.map { "custom:" + $0.file }
    }

    func soundName(_ id: String) -> String {
        switch id {
        case "soft": return "نقرة هادية"
        case "bell": return "جرس"
        case "pulse": return "نبضة"
        case "default": return "صوت الآيفون الافتراضي"
        case "none": return "بدون صوت"
        default:
            let file = String(id.dropFirst(7))
            return settings.customSounds.first { $0.file == file }?.name ?? "صوت مخصص"
        }
    }

    private var soundsFolder: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sounds", isDirectory: true)
    }

    func notificationSound(_ id: String) -> UNNotificationSound? {
        if id == "none" { return nil }
        if id == "default" { return UNNotificationSound.default }
        let file = id.hasPrefix("custom:") ? String(id.dropFirst(7)) : id + ".wav"
        return UNNotificationSound(named: UNNotificationSoundName(rawValue: file))
    }

    func play(_ id: String) {
        player?.stop()
        if id == "none" { return }
        if id == "default" {
            AudioServicesPlaySystemSound(1007)
            return
        }
        let url: URL?
        if id.hasPrefix("custom:") {
            url = soundsFolder.appendingPathComponent(String(id.dropFirst(7)))
        } else {
            url = Bundle.main.url(forResource: id, withExtension: "wav")
        }
        guard let fileURL = url else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        player = try? AVAudioPlayer(contentsOf: fileURL)
        player?.play()
    }

    /// يحول أي ملف صوتي لصيغة يقبلها الإشعار، ويقصه على 29 ثانية
    func importSound(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let input = try AVAudioFile(forReading: url)
        let format = input.processingFormat
        let frames = AVAudioFrameCount(min(Double(input.length), format.sampleRate * 29))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try input.read(into: buffer, frameCount: frames)

        try FileManager.default.createDirectory(at: soundsFolder, withIntermediateDirectories: true)
        let file = UUID().uuidString + ".caf"
        let output = try AVAudioFile(forWriting: soundsFolder.appendingPathComponent(file),
                                     settings: [
                                        AVFormatIDKey: kAudioFormatLinearPCM,
                                        AVSampleRateKey: format.sampleRate,
                                        AVNumberOfChannelsKey: format.channelCount,
                                        AVLinearPCMBitDepthKey: 16,
                                        AVLinearPCMIsFloatKey: false,
                                        AVLinearPCMIsBigEndianKey: false
                                     ],
                                     commonFormat: format.commonFormat,
                                     interleaved: format.isInterleaved)
        try output.write(from: buffer)

        let name = url.deletingPathExtension().lastPathComponent
        settings.customSounds.append(CustomSound(file: file, name: name))
        settings.sound = "custom:" + file
    }

    func removeSound(_ sound: CustomSound) {
        let id = "custom:" + sound.file
        try? FileManager.default.removeItem(at: soundsFolder.appendingPathComponent(sound.file))
        for index in messages.indices where messages[index].sound == id {
            messages[index].sound = nil
        }
        var next = settings
        next.customSounds.removeAll { $0.file == sound.file }
        if next.sound == id { next.sound = "soft" }
        settings = next
    }
}

// MARK: نصوص الوقت

/// رقم اليوم المحلي، عشان نعرف المهمة خلصت اليوم ولا قبل
func dayNumber(_ date: Date) -> Int {
    Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
}

func clockText(_ minute: Int) -> String {
    let hour = minute / 60
    let rest = minute % 60
    let hour12 = hour % 12 == 0 ? 12 : hour % 12
    return "\(hour12):\(rest < 10 ? "0" : "")\(rest) \(hour < 12 ? "ص" : "م")"
}

func clockText(_ date: Date) -> String {
    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
    return clockText((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
}

func intervalText(_ minutes: Int) -> String {
    if minutes < 60 { return "\(minutes) دقيقة" }
    if minutes == 60 { return "ساعة" }
    if minutes == 120 { return "ساعتين" }
    if minutes % 60 == 0 { return "\(minutes / 60) ساعات" }
    return "\(minutes / 60) س و\(minutes % 60) د"
}

func stampText(_ date: Date) -> String {
    let cal = Calendar.current
    if cal.isDateInToday(date) { return "اليوم " + clockText(date) }
    if cal.isDateInYesterday(date) { return "أمس" }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ar-u-nu-latn")
    formatter.dateFormat = "d MMMM"
    return formatter.string(from: date)
}

func relativeText(_ date: Date, from now: Date) -> String {
    let minutes = max(1, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    if minutes == 1 { return "بعد دقيقة" }
    if minutes == 2 { return "بعد دقيقتين" }
    if minutes <= 10 { return "بعد \(minutes) دقايق" }
    if minutes < 60 { return "بعد \(minutes) دقيقة" }
    if minutes < 1440 {
        let hours = minutes / 60
        let rest = minutes % 60
        let head = hours == 1 ? "بعد ساعة" : (hours == 2 ? "بعد ساعتين" : "بعد \(hours) ساعات")
        return rest == 0 ? head : head + " و\(rest) د"
    }
    let days = minutes / 1440
    return days == 1 ? "بكرة" : "بعد \(days) أيام"
}
