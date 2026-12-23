import SwiftUI
import SwiftData

enum TaskEditorRoute: Identifiable {
    case create(day: String?, detailed: Bool)
    case edit(UUID)
    case history(UUID)

    var id: String {
        switch self {
        case let .create(day, detailed): return "new-\(day ?? "inbox")-\(detailed)"
        case let .edit(id): return "edit-\(id)"
        case let .history(id): return "history-\(id)"
        }
    }
}

struct TaskEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PlannerFeedback.self) private var feedback
    @Query(sort: \TaskCategory.sortOrder) private var categories: [TaskCategory]
    @Query private var entries: [DailyTaskEntry]
    let route: TaskEditorRoute

    @State private var draft = TaskDraft()
    @State private var hasPlannedDay = false
    @State private var hasDueDay = false
    @State private var hasTime = false
    @State private var plannedDate = Date.now
    @State private var dueDate = Date.now
    @State private var time = Date.now
    @State private var showDetails = false
    @State private var loaded = false
    @State private var loadFailed = false
    @State private var historyEntry: DailyTaskEntry?
    @FocusState private var titleFocused: Bool

    private var editingID: UUID? {
        if case let .edit(id) = route { return id }
        return nil
    }

    private var service: TaskService { TaskService(context: context) }

    var body: some View {
        NavigationStack {
          Group {
            if loadFailed {
                ContentUnavailableView {
                    Label("Couldn’t load task", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("The task couldn’t be opened. Try again or cancel to return to your tasks.")
                } actions: {
                    Button("Try again") {
                        loadFailed = false
                        load()
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
            Form {
                Section {
                    TextField("Task title", text: $draft.title)
                        .textInputAutocapitalization(.sentences)
                        .focused($titleFocused)
                }
                Section {
                    DisclosureGroup("Task details", isExpanded: $showDetails) {
                        Toggle("Planned date", isOn: $hasPlannedDay)
                        if hasPlannedDay {
                            DatePicker("Day", selection: $plannedDate, displayedComponents: .date)
                            Toggle("Time", isOn: $hasTime)
                            if hasTime {
                                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                            }
                            Toggle("Daily priority", isOn: $draft.isPriority)
                        }
                        Toggle("Due date", isOn: $hasDueDay)
                        if hasDueDay {
                            DatePicker("Deadline", selection: $dueDate, displayedComponents: .date)
                        }
                        Picker("Category", selection: $draft.categoryID) {
                            Text("None").tag(nil as UUID?)
                            ForEach(categories, id: \.id) { category in
                                Text(category.name).tag(Optional(category.id))
                            }
                        }
                        TextField("Notes", text: $draft.notes, axis: .vertical)
                            .lineLimit(3...8)
                    }
                }
                if let editingID {
                    let history = entries.filter { $0.taskID == editingID && $0.day != draft.plannedDay }
                        .sorted { $0.day > $1.day }
                    if !history.isEmpty {
                        Section("Earlier associations") {
                            ForEach(history, id: \.id) { entry in
                                Button {
                                    historyEntry = entry
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(entry.title)
                                        Text(PlanningDay.label(for: entry.day))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            }
          }
            .navigationTitle(editingID == nil ? "Add task" : "Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !loaded)
                }
            }
            .sheet(item: $historyEntry) { entry in
                HistoryTitleEditor(entryID: entry.id, title: entry.title)
            }
            .plannerErrorAlert()
            .onAppear {
                load()
                if case .create = route { titleFocused = true }
            }
        }
    }

    private func load() {
        guard !loaded && !loadFailed else { return }
        switch route {
        case let .create(day, detailed):
            draft = TaskDraft(plannedDay: day)
            hasPlannedDay = day != nil
            if let day, let date = PlanningDay.date(for: day) { plannedDate = date }
            showDetails = detailed
        case let .edit(id):
            do {
                let task = try service.task(id: id)
                let priority = try service.entries(for: id).contains {
                    $0.day == task.plannedDay && $0.priorityPosition != nil
                }
                draft = TaskDraft(task: task, priority: priority)
                if let day = task.plannedDay, let date = PlanningDay.date(for: day) {
                    hasPlannedDay = true
                    plannedDate = date
                }
                if let day = task.dueDay, let date = PlanningDay.date(for: day) {
                    hasDueDay = true
                    dueDate = date
                }
                if let minutes = task.timeMinutes {
                    hasTime = true
                    time = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
                }
                showDetails = true
            } catch {
                loadFailed = true
                return
            }
        case .history:
            dismiss()
            return
        }
        loaded = true
    }

    private func save() {
        draft.plannedDay = hasPlannedDay ? PlanningDay.key(for: plannedDate) : nil
        draft.dueDay = hasDueDay ? PlanningDay.key(for: dueDate) : nil
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        draft.timeMinutes = hasPlannedDay && hasTime ? (parts.hour ?? 0) * 60 + (parts.minute ?? 0) : nil
        draft.isPriority = hasPlannedDay && draft.isPriority
        if feedback.perform(failureMessage: "The task couldn’t be saved. Your changes are still here. Please try again.", {
            try service.save(draft, taskID: editingID)
        }) { dismiss() }
    }
}

struct HistoryTitleEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PlannerFeedback.self) private var feedback
    let entryID: UUID
    @State var title: String

    var body: some View {
        NavigationStack {
            Form {
                TextField("Historical title", text: $title)
                Text("This correction only changes the historical display.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Edit history")
            .plannerErrorAlert()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if feedback.perform({ try TaskService(context: context).correctHistoryTitle(entryID: entryID, title: title) }) {
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}
