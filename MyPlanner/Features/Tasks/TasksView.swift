import SwiftUI
import SwiftData
import Combine
import UIKit

private enum TaskSection: String, CaseIterable, Identifiable {
    case inbox = "Inbox"
    case scheduled = "Scheduled"
    case earlier = "Earlier"
    case completed = "Completed"
    var id: String { rawValue }
}

struct TasksView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var tasks: [PlannerTask]
    @State private var section = TaskSection.inbox
    @State private var search = ""
    @State private var route: TaskEditorRoute?
    @State private var collapsedDays: Set<String> = []
    @State private var filters = TaskFilters()
    @State private var showingFilters = false
    @State private var reviewingEarlier = false
    @State private var today = PlanningDay.key()

    private var service: TaskService { TaskService(context: context) }
    private var matching: [PlannerTask] {
        tasks.filter { task in
            (search.isEmpty || task.title.localizedCaseInsensitiveContains(search)) && filters.matches(task)
        }
    }
    private var scheduled: [PlannerTask] {
        matching.filter { !$0.isCompleted && ($0.plannedDay.map { $0 >= today } ?? false) }
    }
    private var days: [String] { Set(scheduled.compactMap(\.plannedDay)).sorted() }

    var body: some View {
        PlannerPage {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    sectionPicker.pickerStyle(.menu)
                } else {
                    sectionPicker.pickerStyle(.segmented)
                }
            }
            if filters.isActive {
                HStack {
                    Text("Filters applied").font(.subheadline)
                    Spacer()
                    Button("Clear") { filters = TaskFilters() }
                }
            }
            if dynamicTypeSize >= .xxxLarge {
                VStack(alignment: .leading, spacing: 12) { captureButtons }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        quickAddButton.fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 12)
                        detailedButton.fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(alignment: .leading, spacing: 12) { captureButtons }
                }
            }

            switch section {
            case .inbox:
                taskGroup(matching.filter { !$0.isCompleted && $0.plannedDay == nil }, empty: "Your Inbox is clear. Use Quick add to capture a task.")
            case .scheduled:
                if days.isEmpty {
                    emptyMessage(search.isEmpty && !filters.isActive
                        ? "No scheduled tasks yet. Add a task and choose a planned date."
                        : "No matching scheduled tasks. Try changing your search or filters.")
                }
                ForEach(days.filter { day in
                    day == today || day == tomorrow
                }, id: \.self) { day in
                    scheduledGroup(day)
                }
                let upcoming = days.filter { $0 > tomorrow }
                if !upcoming.isEmpty {
                    PlannerCard {
                        DisclosureGroup("Upcoming", isExpanded: expansion(for: "upcoming")) {
                            ForEach(upcoming, id: \.self) { day in
                                DisclosureGroup(PlanningDay.label(for: day), isExpanded: expansion(for: day)) {
                                    LazyVStack(alignment: .leading, spacing: 8) {
                                        ForEach(sorted(scheduled.filter { $0.plannedDay == day }), id: \.id) { task in
                                            row(task)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            case .earlier:
                Button("Review earlier tasks", systemImage: "clock") { reviewingEarlier = true }
                    .disabled(!tasks.contains { !$0.isCompleted && ($0.plannedDay.map { $0 < today } ?? false) })
                taskGroup(matching.filter { !$0.isCompleted && ($0.plannedDay.map { $0 < today } ?? false) },
                          empty: "No unfinished tasks from earlier days. Tasks left on a previous day will appear here.")
            case .completed:
                taskGroup(matching.filter(\.isCompleted), empty: "Completed tasks will appear here when you finish a task.")
            }
        }
        .navigationTitle("Tasks")
        .searchable(text: $search, prompt: "Search tasks")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Add task", systemImage: "plus") { route = .create(day: nil, detailed: false) }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showingFilters = true
                } label: {
                    Label("Filters", systemImage: filters.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
            }
        }
        .sheet(item: $route) { TaskEditor(route: $0) }
        .sheet(isPresented: $showingFilters) { TaskFilterSheet(filters: $filters) }
        .sheet(isPresented: $reviewingEarlier) { EarlierTaskReview() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in today = PlanningDay.key() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in today = PlanningDay.key() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in today = PlanningDay.key() }
    }

    private func sorted(_ tasks: [PlannerTask]) -> [PlannerTask] {
        tasks.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private var quickAddButton: some View {
        Button("Quick add", systemImage: "plus") { route = .create(day: nil, detailed: false) }
            .font(.subheadline.weight(.medium))
    }

    private var detailedButton: some View {
        Button("Detailed entry") { route = .create(day: nil, detailed: true) }
            .font(.subheadline.weight(.medium))
    }

    @ViewBuilder private var captureButtons: some View {
        quickAddButton
        detailedButton
    }

    private var sectionPicker: some View {
        Picker("Task section", selection: $section) {
            ForEach(TaskSection.allCases) { item in Text(item.rawValue).tag(item) }
        }
    }

    private func row(_ task: PlannerTask) -> some View {
        TaskRow(task: task, onEdit: { route = .edit(task.id) }, showPlannedDay: section == .earlier || section == .completed)
    }

    private var tomorrow: String {
        PlanningDay.next(after: today) ?? today
    }

    private func scheduledGroup(_ day: String) -> some View {
        PlannerCard {
            DisclosureGroup(isExpanded: expansion(for: day)) {
                ForEach(sorted(scheduled.filter { $0.plannedDay == day }), id: \.id) { task in
                    row(task)
                }
            } label: {
                Text(day == today ? "Today" : "Tomorrow")
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    @ViewBuilder private func taskGroup(_ tasks: [PlannerTask], empty: String) -> some View {
        if tasks.isEmpty {
            emptyMessage(search.isEmpty && !filters.isActive ? empty : "No matching tasks. Try changing your search or filters.")
        } else {
            PlannerCard {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(sorted(tasks), id: \.id) { task in row(task) }
                }
            }
        }
    }

    private func emptyMessage(_ message: String) -> some View {
        PlannerCard {
            Text(message).foregroundStyle(PlannerStyle.secondaryText)
        }
    }

    private func expansion(for day: String) -> Binding<Bool> {
        Binding(get: { !collapsedDays.contains(day) }, set: { expanded in
            if expanded { collapsedDays.remove(day) } else { collapsedDays.insert(day) }
        })
    }

}

private struct TaskFilters {
    enum Planned: String, CaseIterable, Identifiable {
        case any = "Any"
        case inbox = "Inbox"
        case date = "Specific date"
        var id: String { rawValue }
    }

    enum Status: String, CaseIterable, Identifiable {
        case any = "Any"
        case open = "Open"
        case completed = "Completed"
        var id: String { rawValue }
    }

    var categoryID: UUID?
    var planned = Planned.any
    var plannedDay = PlanningDay.key()
    var dueDay: String?
    var status = Status.any

    var isActive: Bool { categoryID != nil || planned != .any || dueDay != nil || status != .any }

    func matches(_ task: PlannerTask) -> Bool {
        if let categoryID, task.categoryID != categoryID { return false }
        if planned == .inbox && task.plannedDay != nil { return false }
        if planned == .date && task.plannedDay != plannedDay { return false }
        if let dueDay, task.dueDay != dueDay { return false }
        if status == .open && task.isCompleted { return false }
        if status == .completed && !task.isCompleted { return false }
        return true
    }
}

private struct TaskFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TaskCategory.sortOrder) private var categories: [TaskCategory]
    @Binding var filters: TaskFilters

    var body: some View {
        NavigationStack {
            Form {
                Picker("Category", selection: $filters.categoryID) {
                    Text("Any").tag(nil as UUID?)
                    ForEach(categories, id: \.id) { category in
                        Text(category.name).tag(Optional(category.id))
                    }
                }
                Picker("Planned date", selection: $filters.planned) {
                    ForEach(TaskFilters.Planned.allCases) { Text($0.rawValue).tag($0) }
                }
                if filters.planned == .date {
                    DatePicker("Planned day", selection: dayBinding(\.plannedDay), displayedComponents: .date)
                }
                Toggle("Filter by due date", isOn: Binding(
                    get: { filters.dueDay != nil },
                    set: { filters.dueDay = $0 ? PlanningDay.key() : nil }
                ))
                if filters.dueDay != nil {
                    DatePicker("Due day", selection: Binding(
                        get: { filters.dueDay.flatMap { PlanningDay.date(for: $0) } ?? .now },
                        set: { filters.dueDay = PlanningDay.key(for: $0) }
                    ), displayedComponents: .date)
                }
                Picker("Status", selection: $filters.status) {
                    ForEach(TaskFilters.Status.allCases) { Text($0.rawValue).tag($0) }
                }
                Button("Clear filters") { filters = TaskFilters() }
            }
            .navigationTitle("Filters")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func dayBinding(_ keyPath: WritableKeyPath<TaskFilters, String>) -> Binding<Date> {
        Binding(get: { PlanningDay.date(for: filters[keyPath: keyPath]) ?? .now },
                set: { filters[keyPath: keyPath] = PlanningDay.key(for: $0) })
    }
}

struct EarlierTaskReview: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var tasks: [PlannerTask]
    @State private var rescheduling: PlannerTask?

    private var earlier: [PlannerTask] {
        let today = PlanningDay.key()
        return tasks.filter { !$0.isCompleted && ($0.plannedDay.map { $0 < today } ?? false) }
            .sorted { ($0.plannedDay ?? "") < ($1.plannedDay ?? "") }
    }

    var body: some View {
        NavigationStack {
            List {
                if earlier.isEmpty {
                    Text("No earlier tasks to review.")
                        .foregroundStyle(.secondary)
                }
                ForEach(earlier, id: \.id) { task in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(task.title).font(.headline)
                        if let day = task.plannedDay {
                            Text(PlanningDay.label(for: day))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if dynamicTypeSize >= .xxxLarge {
                            VStack(alignment: .leading, spacing: 12) { actions(for: task) }
                        } else {
                            HStack {
                                Button("Today") { move(task, to: PlanningDay.key()) }
                                Spacer()
                                Button("Choose date") { rescheduling = task }
                                Spacer()
                                Button("Inbox") { move(task, to: nil) }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle("Review tasks")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(item: $rescheduling) { task in TaskRescheduleSheet(taskID: task.id) }
            .plannerErrorAlert()
        }
    }

    private func move(_ task: PlannerTask, to day: String?) {
        feedback.perform { try TaskService(context: context).schedule(taskID: task.id, day: day) }
    }

    @ViewBuilder private func actions(for task: PlannerTask) -> some View {
        Button("Today") { move(task, to: PlanningDay.key()) }
        Button("Choose date") { rescheduling = task }
        Button("Inbox") { move(task, to: nil) }
    }
}

private struct TaskRescheduleSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PlannerFeedback.self) private var feedback
    let taskID: UUID
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Planned day", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("Choose a day")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Move") {
                        if feedback.perform({
                            try TaskService(context: context).schedule(taskID: taskID, day: PlanningDay.key(for: date))
                        }) { dismiss() }
                    }
                }
            }
            .plannerErrorAlert()
        }
    }
}
