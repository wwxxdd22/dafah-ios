import SwiftUI

struct TasksView: View {
    @EnvironmentObject var store: Store
    @State private var draft = ""
    @State private var expanded: UUID?
    @FocusState private var typing: Bool

    private var todo: [TaskItem] {
        store.tasks.filter { !store.isDone($0) }
    }

    private var finished: [TaskItem] {
        store.tasks.filter { store.isDone($0) }
    }

    private var summary: String {
        if store.tasks.isEmpty { return "اكتب اللي تبغى تنجزه اليوم" }
        return "خلصت \(String(finished.count)) من \(String(store.tasks.count))"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Header(title: "مهام اليوم", subtitle: summary)
                    .appear(0)

                if !store.tasks.isEmpty {
                    ProgressView(value: Double(finished.count), total: Double(store.tasks.count))
                        .tint(C.accent)
                        .accessibilityLabel("تقدم المهام")
                }

                HStack(spacing: 8) {
                    TextField("اكتب مهمة واضغط إضافة", text: $draft)
                        .font(.system(size: 15))
                        .foregroundColor(C.text)
                        .focused($typing)
                        .submitLabel(.done)
                        .onSubmit {
                            add()
                        }
                    Button {
                        add()
                    } label: {
                        Text("إضافة")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Color.white)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(C.fill))
                    }
                    .buttonStyle(Press())
                }
                .padding(.leading, 14)
                .padding(.trailing, 6)
                .padding(.vertical, 6)
                .glass(16)
                .appear(1)

                ForEach(todo) { task in
                    card(task)
                }

                if !finished.isEmpty {
                    Text("خلصت")
                        .font(.system(size: 13))
                        .foregroundColor(C.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    ForEach(finished) { task in
                        doneCard(task)
                    }
                }

                if store.tasks.isEmpty {
                    Text("ما عندك مهام. اكتب أول وحدة فوق، والتطبيق يذكّرك فيها لين تخلصها.")
                        .font(.system(size: 14))
                        .foregroundColor(C.muted)
                        .multilineTextAlignment(.center)
                        .padding(.top, 24)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func add() {
        store.addTask(draft)
        draft = ""
    }

    private func meta(_ task: TaskItem) -> String {
        if task.remind == 0 { return "بدون تذكير" }
        var text = "يذكّرك كل " + intervalText(task.remind)
        let now = Date()
        let next = store.reminders.first(where: { item in
            item.date > now && item.tasks.contains(where: { $0.id == task.id })
        })
        if let next = next {
            text += "، الجاي " + clockText(next.date)
        }
        return text
    }

    private func card(_ task: TaskItem) -> some View {
        let isOpen = expanded == task.id
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                Button {
                    store.toggleDone(task.id)
                } label: {
                    DoneCircle(on: false)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(Press())
                .accessibilityLabel("علّم خلصت: " + task.title)

                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        expanded = isOpen ? nil : task.id
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(task.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(C.text)
                                .multilineTextAlignment(.leading)
                            Text(meta(task))
                                .font(.system(size: 13))
                                .foregroundColor(C.muted)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(C.muted)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(Press())
                .accessibilityHint("يفتح خيارات التذكير")
            }
            if isOpen {
                options(task)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(16)
    }

    private func setRemind(_ task: TaskItem, _ minutes: Int) {
        store.updateTask(task.id) { item in
            item.remind = minutes
        }
    }

    private func options(_ task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("يذكّرني لين أخلصها")
                .font(.system(size: 13))
                .foregroundColor(C.muted)
            HStack(spacing: 8) {
                Chip(title: "كل 30 دقيقة", on: task.remind == 30) { setRemind(task, 30) }
                Chip(title: "كل ساعة", on: task.remind == 60) { setRemind(task, 60) }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                Chip(title: "كل ساعتين", on: task.remind == 120) { setRemind(task, 120) }
                Chip(title: "بدون تذكير", on: task.remind == 0, dashed: true) { setRemind(task, 0) }
                Spacer(minLength: 0)
            }
            Toggle(isOn: dailyBinding(task)) {
                Text("تتكرر كل يوم")
                    .font(.system(size: 15))
                    .foregroundColor(C.text)
            }
            .tint(C.fill)
            Button {
                store.removeTask(task.id)
                expanded = nil
            } label: {
                Text("احذف المهمة")
                    .font(.system(size: 15))
                    .foregroundColor(C.danger)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.danger.opacity(0.4), lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(Press())
        }
        .padding(.leading, 8)
    }

    private func dailyBinding(_ task: TaskItem) -> Binding<Bool> {
        Binding<Bool>(
            get: { task.daily },
            set: { value in
                store.updateTask(task.id) { item in
                    item.daily = value
                }
            }
        )
    }

    private func doneCard(_ task: TaskItem) -> some View {
        Button {
            store.toggleDone(task.id)
        } label: {
            HStack(spacing: 4) {
                DoneCircle(on: true)
                    .frame(width: 44, height: 44)
                Text(task.title)
                    .font(.system(size: 16))
                    .foregroundColor(C.muted)
                    .strikethrough(true, color: C.muted)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(16)
        }
        .buttonStyle(Press())
        .accessibilityLabel("رجّعها غير منتهية: " + task.title)
    }
}
