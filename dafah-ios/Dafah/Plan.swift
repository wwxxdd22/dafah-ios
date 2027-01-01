import SwiftUI
import UserNotifications

extension Store {
    /// أوقات اليوم بالدقايق من نص الليل
    var dayTimes: [Int] {
        var out: [Int] = []
        var minute = settings.start
        let end = max(settings.end, settings.start)
        let gap = max(5, settings.interval)
        while out.count < settings.count && minute <= end {
            out.append(minute)
            minute += gap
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

    /// خطة الرسائل: لكل يوم خاناته، والرسائل اللي لها عدد مرات تاخذ خاناتها أول
    func buildPlan(from start: Date, limit: Int) -> [Planned] {
        if limit <= 0 { return [] }
        let cal = Calendar.current
        let active = messages.filter { $0.enabled }
        if active.isEmpty { return [] }

        let times = dayTimes
        var decks: [Slot: [Message]] = [:]
        var plan: [Planned] = []
        let firstDay = cal.startOfDay(for: start)

        for offset in 0..<60 {
            if plan.count >= limit { break }
            guard let day = cal.date(byAdding: .day, value: offset, to: firstDay) else { break }
            let weekday = cal.component(.weekday, from: day)
            if !settings.days.contains(weekday) { continue }
            let todays = active.filter { $0.allowed(on: weekday) }
            if todays.isEmpty { continue }
            let dayIndex = dayNumber(day)

            var assigned: [Int: Message] = [:]
            for message in todays where message.fixedMinute == nil && message.times > 0 {
                var matching: [Int] = []
                var unused: [Int] = []
                for index in times.indices where assigned[index] == nil {
                    unused.append(index)
                    if message.slot == .anytime || Slot.at(times[index]) == message.slot {
                        matching.append(index)
                    }
                }
                let free = matching.count >= message.times ? matching : unused
                let take = min(message.times, free.count)
                if take == 0 { continue }
                for turn in 0..<take {
                    let position = Int((Double(turn) + 0.5) * Double(free.count) / Double(take))
                    assigned[free[min(position, free.count - 1)]] = message
                }
            }

            let auto = todays.filter { $0.fixedMinute == nil && $0.times == 0 }
            var entries: [(minute: Int, index: Int, message: Message?)] = []
            for (index, minute) in times.enumerated() {
                entries.append((minute: minute, index: index, message: assigned[index]))
            }
            for message in todays where message.fixedMinute != nil {
                entries.append((minute: message.fixedMinute ?? 0, index: 0, message: message))
            }
            entries.sort { $0.minute < $1.minute }

            for entry in entries {
                if plan.count >= limit { break }
                guard let date = cal.date(bySettingHour: entry.minute / 60, minute: entry.minute % 60, second: 0, of: day),
                      date > start else { continue }
                if let message = entry.message {
                    plan.append(Planned(date: date, message: message))
                    continue
                }
                if auto.isEmpty { continue }
                let slot = Slot.at(entry.minute)
                var candidates = auto.filter { $0.slot == .anytime || $0.slot == slot }
                if candidates.isEmpty { candidates = auto }

                if settings.shuffle {
                    var deck = decks[slot] ?? []
                    var picked: Message? = nil
                    var tries = 0
                    while picked == nil && tries < 300 {
                        tries += 1
                        if deck.isEmpty { deck = candidates.shuffled() }
                        let next = deck.removeFirst()
                        if next.allowed(on: weekday) { picked = next }
                    }
                    decks[slot] = deck
                    if let message = picked {
                        plan.append(Planned(date: date, message: message))
                    }
                } else {
                    let position = dayIndex * max(1, times.count) + entry.index
                    plan.append(Planned(date: date, message: candidates[position % candidates.count]))
                }
            }
        }
        return plan
    }

    /// تذكيرات المهام لليوم وبكرة، مجموعة حسب الوقت
    func buildReminders(from start: Date, limit: Int) -> [Reminder] {
        if limit <= 0 || tasks.isEmpty { return [] }
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let first = settings.start
        let last = max(settings.end, settings.start)
        var groups: [Date: [TaskItem]] = [:]

        for offset in 0..<2 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            for task in tasks where task.remind > 0 {
                let doneToday = isDone(task, on: now)
                if offset == 0 && doneToday { continue }
                if offset == 1 && doneToday && !task.daily { continue }
                let gap = max(15, task.remind)
                var minute = first
                while minute <= last {
                    if let date = cal.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day), date > start {
                        groups[date, default: []].append(task)
                    }
                    minute += gap
                }
            }
        }
        let dates = groups.keys.sorted().prefix(limit)
        return dates.map { Reminder(date: $0, tasks: groups[$0] ?? []) }
    }

    /// الآيفون يسمح بـ64 إشعار مجدول، فنجدول 60 ونجدد كل ما انفتح التطبيق
    func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard let start = planStart(Date()) else {
            upcoming = []
            reminders = []
            return
        }
        let cal = Calendar.current
        let taskPlan = buildReminders(from: start, limit: 24)
        let room = 60 - taskPlan.count
        let plan = buildPlan(from: start, limit: room)

        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = item.message.title
            content.body = item.message.body
            content.sound = notificationSound(item.message.sound ?? settings.sound)
            schedule(content, at: item.date, id: item.id.uuidString, calendar: cal)
        }
        for item in taskPlan {
            let content = UNMutableNotificationContent()
            if item.tasks.count == 1 {
                content.title = item.tasks[0].title
                content.body = "لسا ما خلصت. علّم عليها في دفعة أول ما تخلص."
            } else {
                content.title = "باقي عليك \(String(item.tasks.count)) مهام"
                content.body = item.tasks.map { $0.title }.joined(separator: "، ")
            }
            content.sound = notificationSound(settings.sound)
            schedule(content, at: item.date, id: "task-" + item.id.uuidString, calendar: cal)
        }
        if plan.count == room, let last = plan.last {
            let content = UNMutableNotificationContent()
            content.title = "افتح دفعة"
            content.body = "خلصت الرسائل المجدولة. افتح التطبيق مرة وتتجدد."
            content.sound = notificationSound(settings.sound)
            schedule(content, at: last.date.addingTimeInterval(3600), id: "renew", calendar: cal)
        }
        upcoming = plan
        reminders = taskPlan
    }

    private func schedule(_ content: UNMutableNotificationContent, at date: Date, id: String, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func sendTest() {
        let source = upcoming.first?.message ?? messages.first(where: { $0.enabled })
        let content = UNMutableNotificationContent()
        content.title = source?.title ?? "دفعة"
        content.body = source?.body ?? "هذا إشعار تجربة."
        content.sound = notificationSound(source?.sound ?? settings.sound)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "test", content: content, trigger: trigger))
    }
}
