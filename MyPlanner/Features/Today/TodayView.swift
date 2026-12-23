import SwiftUI
import SwiftData
import Combine

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var tasks: [PlannerTask]
    @Query private var entries: [DailyTaskEntry]
    @Query private var plans: [DailyPlan]
    @Query private var evaluations: [DayEvaluation]
    @Query private var preferences: [AppPreferences]
    @State private var route: TaskEditorRoute?
    @State private var note: DailyNoteKind?
    @State private var reviewingEarlier = false
    @State private var currentDay = PlanningDay.key()

    private var service: TaskService { TaskService(context: context) }
    private var guidance: Bool { preferences.first?.showsPlanningGuidance ?? true }
    private var earlierCount: Int {
        tasks.filter { !$0.isCompleted && ($0.plannedDay.map { $0 < currentDay } ?? false) }.count
    }
    private var todayTasks: [PlannerTask] {
        tasks.filter { $0.plannedDay == currentDay && !$0.isCompleted }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }
    private var priorityPositions: [UUID: Int] {
        var positions: [UUID: Int] = [:]
        for entry in entries where entry.day == currentDay && entry.status == EntryStatus.planned.rawValue {
            if let position = entry.priorityPosition { positions[entry.taskID] = position }
        }
        return positions
    }
    private var plan: DailyPlan? { plans.first { $0.day == currentDay } }
    private var streak: StreakState { StreakState(evaluations: evaluations) }
    private var todayOutcome: DayOutcome? {
        evaluations.first(where: { $0.day == currentDay }).flatMap { DayOutcome(rawValue: $0.outcome) }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: return "Good morning"
        case 12..<18: return "Good afternoon"
        default: return "Good evening"
        }
    }

    var body: some View {
        PlannerPage {
            let positions = priorityPositions
            let priorities = todayTasks.filter { positions[$0.id] != nil }
                .sorted { (positions[$0.id] ?? 4) < (positions[$1.id] ?? 4) }
            VStack(alignment: .leading, spacing: 8) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PlannerStyle.secondaryText)
                Text(greeting)
                    .font(.system(.largeTitle, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                if guidance {
                    Label("Your daily planning space", systemImage: "leaf")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.sage)
                }
                if streak.current > 0 {
                    Label("\(streak.current) planning days", systemImage: "flame")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
            }
            if guidance && earlierCount > 0 && preferences.first?.deferredReviewDay != currentDay {
                PlannerCard {
                    Text("\(earlierCount) unfinished tasks from earlier days")
                        .font(.headline)
                    Text("Review them when you’re ready.")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                    if dynamicTypeSize >= .xxxLarge {
                        VStack(alignment: .leading, spacing: 12) { reviewActions }
                    } else {
                        HStack { reviewActions }
                    }
                }
            }
            if todayOutcome == .active {
                Label("Today’s plan is recorded", systemImage: "checkmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.sage)
            } else if todayOutcome == nil {
                Button("Plan ready", systemImage: "checkmark.circle") {
                    feedback.perform { try PlanningActivityService(context: context).planReady() }
                }
                .buttonStyle(.bordered)
            }
            if guidance || !(plan?.intention.isEmpty ?? true) {
              PlannerCard {
                Text("Daily intention").font(.headline).accessibilityAddTraits(.isHeader)
                if let intention = plan?.intention, !intention.isEmpty {
                    Text(intention)
                } else if guidance {
                    Text("What matters to you today?")
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
                Button("Edit intention") { note = .intention }
                    .font(.subheadline.weight(.semibold))
              }
            }
            PlannerCard {
                Text("Priorities").font(.headline).accessibilityAddTraits(.isHeader)
                if priorities.isEmpty {
                    Text(guidance ? "Choose up to three tasks from their menu, if you like." : "No priorities selected.")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                } else {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(priorities, id: \.id) { task in row(task, priority: positions[task.id]) }
                    }
                }
            }
            PlannerCard {
                Text("Today’s tasks").font(.headline).accessibilityAddTraits(.isHeader)
                let remaining = todayTasks.filter { positions[$0.id] == nil }
                if remaining.isEmpty {
                    Text(todayTasks.isEmpty ? "No tasks planned for today. Add a task when you’re ready." : "No other tasks planned for today.")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(remaining, id: \.id) { task in row(task, priority: nil) }
                }
            }
            if guidance || !(plan?.reflection.isEmpty ?? true) {
              PlannerCard {
                Text("Daily reflection").font(.headline).accessibilityAddTraits(.isHeader)
                if let reflection = plan?.reflection, !reflection.isEmpty {
                    Text(reflection)
                } else if guidance {
                    Text("A little space to look back on your day.")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
                Button("Edit reflection") { note = .reflection }
                    .font(.subheadline.weight(.semibold))
              }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading) {
                        addButton
                        optionsMenu
                    }
                } else {
                    HStack {
                        addButton
                        Spacer()
                        optionsMenu
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
            .background(PlannerStyle.background)
        }
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $route) { TaskEditor(route: $0) }
        .sheet(item: $note) { DailyNoteEditor(day: currentDay, kind: $0) }
        .sheet(isPresented: $reviewingEarlier) { EarlierTaskReview() }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
            currentDay = PlanningDay.key()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            currentDay = PlanningDay.key()
        }
    }

    private var addButton: some View {
        Button("Add a task", systemImage: "plus") {
            route = .create(day: currentDay, detailed: false)
        }
        .buttonStyle(.borderedProminent)
        .foregroundStyle(PlannerStyle.onSage)
    }

    @ViewBuilder private var reviewActions: some View {
        Button("Review tasks") { reviewingEarlier = true }
            .buttonStyle(.bordered)
        Button("Later") {
            guard let preference = preferences.first else { return }
            preference.deferredReviewDay = currentDay
            feedback.perform { try context.save() }
        }
    }

    private var optionsMenu: some View {
        Menu {
            Button("Detailed entry", systemImage: "square.and.pencil") {
                route = .create(day: currentDay, detailed: true)
            }
            Button("Daily intention", systemImage: "text.alignleft") { note = .intention }
            Button("Daily reflection", systemImage: "book") { note = .reflection }
            if earlierCount > 0 {
                Button("Review earlier tasks", systemImage: "clock") { reviewingEarlier = true }
            }
        } label: {
            Label("Today options", systemImage: "ellipsis.circle")
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Today options")
    }

    private func row(_ task: PlannerTask, priority: Int?) -> some View {
        TaskRow(task: task, onEdit: { route = .edit(task.id) }, priorityAction: {
            feedback.perform { try service.setPriority(priority == nil, taskID: task.id) }
        }, isPriority: priority != nil)
    }
}

enum DailyNoteKind: String, Identifiable {
    case intention, reflection
    var id: String { rawValue }
    var title: String { self == .intention ? "Daily intention" : "Daily reflection" }
}

struct DailyNoteEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var plans: [DailyPlan]
    let day: String
    let kind: DailyNoteKind
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(kind.title, text: $text, axis: .vertical)
                    .lineLimit(4...12)
            }
            .navigationTitle(kind.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let service = TaskService(context: context)
                        if feedback.perform({
                            try service.saveNote(day: day, intention: kind == .intention ? text : nil,
                                                 reflection: kind == .reflection ? text : nil)
                        }) { dismiss() }
                    }
                }
            }
            .plannerErrorAlert()
            .onAppear {
                let plan = plans.first { $0.day == day }
                text = (kind == .intention ? plan?.intention : plan?.reflection) ?? ""
            }
        }
    }
}
