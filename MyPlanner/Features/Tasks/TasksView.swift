import SwiftUI
import SwiftData

private enum TaskSection: String, CaseIterable, Identifiable {
    case inbox = "Inbox"
    case scheduled = "Scheduled"
    case earlier = "Earlier"
    case completed = "Completed"
    var id: String { rawValue }
}

struct TasksView: View {
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var tasks: [PlannerTask]
    @State private var section = TaskSection.inbox
    @State private var search = ""
    @State private var route: TaskEditorRoute?
    @State private var collapsedDays: Set<String> = []

    private var today: String { PlanningDay.key() }
    private var service: TaskService { TaskService(context: context) }
    private var matching: [PlannerTask] {
        tasks.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }
    }
    private var scheduled: [PlannerTask] {
        matching.filter { !$0.isCompleted && ($0.plannedDay.map { $0 >= today } ?? false) }
    }
    private var days: [String] { Set(scheduled.compactMap(\.plannedDay)).sorted() }

    var body: some View {
        PlannerPage {
            Picker("Task section", selection: $section) {
                ForEach(TaskSection.allCases) { item in Text(item.rawValue).tag(item) }
            }
            .pickerStyle(.segmented)

            switch section {
            case .inbox:
                taskGroup(matching.filter { !$0.isCompleted && $0.plannedDay == nil }, empty: "Your Inbox is clear.")
            case .scheduled:
                if days.isEmpty { emptyMessage("No upcoming tasks planned.") }
                ForEach(days, id: \.self) { day in
                    PlannerCard {
                        DisclosureGroup(isExpanded: expansion(for: day)) {
                            ForEach(sorted(scheduled.filter { $0.plannedDay == day }), id: \.id) { task in
                                row(task)
                            }
                        } label: {
                            Text(dayLabel(day)).font(.headline)
                        }
                    }
                }
            case .earlier:
                taskGroup(matching.filter { !$0.isCompleted && ($0.plannedDay.map { $0 < today } ?? false) },
                          empty: "No unfinished tasks from earlier days.")
            case .completed:
                taskGroup(matching.filter(\.isCompleted), empty: "Completed tasks will appear here.")
            }
        }
        .navigationTitle("Tasks")
        .searchable(text: $search, prompt: "Search tasks")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button("Quick add", systemImage: "plus") { route = .create(day: nil, detailed: false) }
                    Button("Detailed entry", systemImage: "square.and.pencil") { route = .create(day: nil, detailed: true) }
                } label: {
                    Label("Add task", systemImage: "plus")
                }
            }
        }
        .sheet(item: $route) { TaskEditor(route: $0) }
    }

    private func sorted(_ tasks: [PlannerTask]) -> [PlannerTask] {
        tasks.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private func row(_ task: PlannerTask) -> some View {
        TaskRow(task: task, onEdit: { route = .edit(task.id) })
    }

    @ViewBuilder private func taskGroup(_ tasks: [PlannerTask], empty: String) -> some View {
        if tasks.isEmpty {
            emptyMessage(search.isEmpty ? empty : "No matching tasks.")
        } else {
            PlannerCard {
                ForEach(sorted(tasks), id: \.id) { task in row(task) }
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

    private func dayLabel(_ day: String) -> String {
        if day == today { return "Today" }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
        if day == PlanningDay.key(for: tomorrow) { return "Tomorrow" }
        return PlanningDay.label(for: day)
    }
}
