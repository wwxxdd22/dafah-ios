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
}

struct Planned: Identifiable {
    let id = UUID()
    let date: Date
    let message: Message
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
    @Published var settings: Prefs {
        didSet { if settings != oldValue { changed() } }
    }
    @Published var messages: [Message] {
        didSet { if messages != oldValue { changed() } }
    }
    @Published var upcoming: [Planned] = []
    @Published var permission: UNAuthorizationStatus = .notDetermined

    private var pending: Task<Void, Never>?
    private var player: AVAudioPlayer?

    static let builtInSounds = ["soft", "bell", "pulse", "default", "none"]

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "settings"),
           let saved = try? JSONDecoder().decode(Prefs.self, from: data) {
            settings = saved
        } else {
            settings = Prefs()
        }
        if let data = defaults.data(forKey: "messages"),
           let saved = try? JSONDecoder().decode([Message].self, from: data) {
            messages = saved
        } else {
            messages = Store.seedMessages()
        }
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

    private func changed() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: "settings") }
        if let data = try? JSONEncoder().encode(messages) { defaults.set(data, forKey: "messages") }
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

    // MARK: الجدولة

    /// أوقات اليوم بالدقايق من نص الليل
    var dayTimes: [Int] {
        var out: [Int] = []
        var minute = settings.start
        let end = max(settings.end, settings.start)
        let step = max(5, settings.interval)
        while out.count < settings.count && minute <= end {
            out.append(minute)
            minute += step
        }
        return out
    }

    func todayProgress(now: Date) -> (done: Int, total: Int) {
        let cal = Calendar.current
        guard settings.active, settings.days.contains(cal.component(.weekday, from: now)) else { return (0, 0) }
        let parts = cal.dateComponents([.hour, .minute], from: now)
        let nowMinute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let times = dayTimes
        return (times.filter { $0 <= nowMinute }.count, times.count)
    }

    private func buildPlan(from now: Date, limit: Int) -> [Planned] {
        let cal = Calendar.current
        let active = messages.filter { $0.enabled }
        let pool = active.filter { $0.fixedMinute == nil }
        let fixed = active.filter { $0.fixedMinute != nil }
        if pool.isEmpty && fixed.isEmpty { return [] }

        let times = dayTimes
        var decks: [Slot: [Message]] = [:]
        var plan: [Planned] = []
        let today = cal.startOfDay(for: now)

        for offset in 0..<60 {
            if plan.count >= limit { break }
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { break }
            if !settings.days.contains(cal.component(.weekday, from: day)) { continue }
            let dayNumber = Int(day.timeIntervalSinceReferenceDate / 86400)

            var entries: [(minute: Int, index: Int, fixed: Message?)] = []
            for (index, minute) in times.enumerated() {
                entries.append((minute: minute, index: index, fixed: nil))
            }
            for message in fixed {
                entries.append((minute: message.fixedMinute ?? 0, index: 0, fixed: message))
            }
            entries.sort { $0.minute < $1.minute }

            for entry in entries {
                if plan.count >= limit { break }
                guard let date = cal.date(bySettingHour: entry.minute / 60, minute: entry.minute % 60, second: 0, of: day),
                      date > now else { continue }
                if let message = entry.fixed {
                    plan.append(Planned(date: date, message: message))
                    continue
                }
                if pool.isEmpty { continue }
                let slot = Slot.at(entry.minute)
                var candidates = pool.filter { $0.slot == .anytime || $0.slot == slot }
                if candidates.isEmpty { candidates = pool }

                if settings.shuffle {
                    var deck = decks[slot] ?? []
                    if deck.isEmpty { deck = candidates.shuffled() }
                    plan.append(Planned(date: date, message: deck.removeFirst()))
                    decks[slot] = deck
                } else {
                    let position = dayNumber * max(1, times.count) + entry.index
                    plan.append(Planned(date: date, message: candidates[position % candidates.count]))
                }
            }
        }
        return plan
    }

    /// الآيفون يسمح بـ64 إشعار مجدول، فنجدول 60 ونجدد كل ما انفتح التطبيق
    func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard settings.active else {
            upcoming = []
            return
        }
        let plan = buildPlan(from: Date(), limit: 60)
        let cal = Calendar.current
        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = item.message.title
            content.body = item.message.body
            content.sound = notificationSound(item.message.sound ?? settings.sound)
            let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            center.add(UNNotificationRequest(identifier: item.id.uuidString, content: content, trigger: trigger))
        }
        if plan.count == 60, let last = plan.last {
            let content = UNMutableNotificationContent()
            content.title = "افتح دفعة"
            content.body = "خلصت الرسائل المجدولة. افتح التطبيق مرة وتتجدد."
            content.sound = notificationSound(settings.sound)
            let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: last.date.addingTimeInterval(3600))
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            center.add(UNNotificationRequest(identifier: "renew", content: content, trigger: trigger))
        }
        upcoming = plan
    }

    func sendTest() {
        let source = upcoming.first?.message ?? messages.first { $0.enabled }
        let content = UNMutableNotificationContent()
        content.title = source?.title ?? "دفعة"
        content.body = source?.body ?? "هذا إشعار تجربة."
        content.sound = notificationSound(source?.sound ?? settings.sound)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "test", content: content, trigger: trigger))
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

    private func notificationSound(_ id: String) -> UNNotificationSound? {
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
