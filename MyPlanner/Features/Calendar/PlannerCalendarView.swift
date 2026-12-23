import SwiftUI
import SwiftData

private enum CalendarMode: String, CaseIterable, Identifiable {
    case month = "Month"
    case week = "Week"
    var id: String { rawValue }
}

private enum CalendarRoute: Identifiable {
    case day(String)
    case add(String)

    var id: String {
        switch self {
        case let .day(day): return "day-\(day)"
        case let .add(day): return "add-\(day)"
        }
    }
}

struct PlannerCalendarView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var evaluations: [DayEvaluation]
    @Query private var entries: [DailyTaskEntry]
    @Query private var plans: [DailyPlan]
    @State private var mode = CalendarMode.month
    @State private var anchor = Date.now
    @State private var selected = PlanningDay.key()
    @State private var route: CalendarRoute?

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.locale = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }

    private var weekdays: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return (0..<7).map { symbols[($0 + start) % 7] }
    }

    private var cells: [String?] {
        let start: Date
        if mode == .month {
            guard let interval = calendar.dateInterval(of: .month, for: anchor),
                  let range = calendar.range(of: .day, in: .month, for: anchor) else { return [] }
            start = interval.start
            let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
            var result = Array<String?>(repeating: nil, count: offset)
            for index in 0..<range.count {
                if let date = calendar.date(byAdding: .day, value: index, to: start) {
                    result.append(PlanningDay.key(for: date))
                }
            }
            while result.count % 7 != 0 { result.append(nil) }
            return result
        }
        let weekday = calendar.component(.weekday, from: anchor)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        guard let first = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: anchor)) else { return [] }
        start = first
        return (0..<7).map { index in
            calendar.date(byAdding: .day, value: index, to: start).map { PlanningDay.key(for: $0) }
        }
    }

    private var periodTitle: String {
        if mode == .month { return anchor.formatted(.dateTime.month(.wide).year()) }
        let weekday = calendar.component(.weekday, from: anchor)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        let first = calendar.date(byAdding: .day, value: -offset, to: anchor) ?? anchor
        let last = calendar.date(byAdding: .day, value: 6, to: first) ?? first
        return "\(first.formatted(date: .abbreviated, time: .omitted)) – \(last.formatted(date: .abbreviated, time: .omitted))"
    }

    var body: some View {
        PlannerPage {
            Picker("Calendar view", selection: $mode) {
                ForEach(CalendarMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            PlannerCard {
                if dynamicTypeSize >= .xxxLarge {
                    Text(periodTitle).font(.headline).accessibilityAddTraits(.isHeader)
                    HStack {
                        previousButton
                        Spacer()
                        nextButton
                    }
                } else {
                    HStack {
                        previousButton
                        Spacer()
                        Text(periodTitle)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        nextButton
                    }
                }
                if dynamicTypeSize >= .xxxLarge {
                    ForEach(cells.compactMap { $0 }, id: \.self) { day in
                        Button {
                            selected = day
                            if let date = PlanningDay.date(for: day) { anchor = date }
                            route = .day(day)
                        } label: {
                            Text(dayAccessibility(day, outcome: outcome(day),
                                hasPlan: entries.contains { $0.day == day && $0.status == EntryStatus.planned.rawValue },
                                isToday: day == PlanningDay.key()))
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                    }
                } else {
                  let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
                  LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(PlannerStyle.secondaryText)
                            .accessibilityHidden(true)
                    }
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                        if let day {
                            dayCell(day)
                        } else {
                            Color.clear.frame(height: 44).accessibilityHidden(true)
                        }
                    }
                  }
                }
            }
            Button("Return to today", systemImage: "location.circle") {
                anchor = .now
                selected = PlanningDay.key()
            }
            .font(.subheadline)

            PlannerCard {
                Text(PlanningDay.label(for: selected))
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if let intention = plans.first(where: { $0.day == selected })?.intention, !intention.isEmpty {
                    Text(intention).foregroundStyle(PlannerStyle.secondaryText)
                }
                let count = entries.filter { $0.day == selected }.count
                Text(count == 0 ? "No tasks recorded for this day. Open the day to plan a task." : "\(count) task associations")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
                if dynamicTypeSize >= .xxxLarge {
                    VStack(alignment: .leading, spacing: 12) { dayActions }
                } else {
                    HStack {
                        Button("Open day") { route = .day(selected) }
                        Spacer()
                        Button("Quick add", systemImage: "plus") { route = .add(selected) }
                    }
                }
            }
        }
        .navigationTitle("Calendar")
        .sheet(item: $route) { route in
            switch route {
            case let .day(day): DayPlanSheet(day: day)
            case let .add(day): TaskEditor(route: .create(day: day, detailed: false))
            }
        }
    }

    private var previousButton: some View {
        Button { shift(-1) } label: {
            Image(systemName: "chevron.left").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Previous period")
    }

    private var nextButton: some View {
        Button { shift(1) } label: {
            Image(systemName: "chevron.right").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Next period")
    }

    @ViewBuilder private var dayActions: some View {
        Button("Open day") { route = .day(selected) }
        Button("Quick add", systemImage: "plus") { route = .add(selected) }
    }

    private func shift(_ amount: Int) {
        let component: Calendar.Component = mode == .month ? .month : .day
        let step = mode == .month ? amount : amount * 7
        if let next = calendar.date(byAdding: component, value: step, to: anchor) {
            anchor = next
            selected = PlanningDay.key(for: next)
        }
    }

    private func outcome(_ day: String) -> DayOutcome? {
        evaluations.first { $0.day == day }.flatMap { DayOutcome(rawValue: $0.outcome) }
    }

    private func dayCell(_ day: String) -> some View {
        let isToday = day == PlanningDay.key()
        let state = outcome(day)
        let hasPlan = entries.contains { $0.day == day && $0.status == EntryStatus.planned.rawValue }
        let number = PlanningDay.date(for: day).map { calendar.component(.day, from: $0) } ?? 0
        return Button {
            selected = day
            if let date = PlanningDay.date(for: day) { anchor = date }
            route = .day(day)
        } label: {
            VStack(spacing: 2) {
                Text("\(number)")
                    .font(.subheadline.weight(isToday || selected == day ? .semibold : .regular))
                    .frame(width: 32, height: 32)
                    .background {
                        PlanningDayMarker(outcome: state)
                    }
                    .overlay {
                        if isToday || selected == day {
                            Circle().strokeBorder(PlannerStyle.sage, lineWidth: 1.5)
                                .padding(-2)
                        }
                    }
                Circle()
                    .fill(hasPlan && day > PlanningDay.key() ? PlannerStyle.blue : .clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayAccessibility(day, outcome: state, hasPlan: hasPlan, isToday: isToday))
        .accessibilityAddTraits(selected == day ? .isSelected : [])
    }

    private func dayAccessibility(_ day: String, outcome: DayOutcome?, hasPlan: Bool, isToday: Bool) -> String {
        var labels = [PlanningDay.label(for: day)]
        if isToday { labels.append("Today") }
        switch outcome {
        case .active: labels.append("Active planning day")
        case .recovery: labels.append("Recovery day")
        case .missed: labels.append("Missed day")
        case nil: break
        }
        if hasPlan { labels.append("Tasks planned") }
        return labels.joined(separator: ", ")
    }
}

private enum DayPlanRoute: Identifiable {
    case create(String, Bool)
    case edit(UUID)
    case history(UUID, String)
    case note(DailyNoteKind)

    var id: String {
        switch self {
        case let .create(day, detailed): return "create-\(day)-\(detailed)"
        case let .edit(id): return "edit-\(id)"
        case let .history(id, _): return "history-\(id)"
        case let .note(kind): return "note-\(kind.rawValue)"
        }
    }
}

struct DayPlanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var plans: [DailyPlan]
    @Query private var entries: [DailyTaskEntry]
    @Query private var tasks: [PlannerTask]
    @Query private var evaluations: [DayEvaluation]
    let day: String
    @State private var route: DayPlanRoute?

    private var plan: DailyPlan? { plans.first { $0.day == day } }
    private var isPast: Bool { day < PlanningDay.key() }
    private var dayEntries: [DailyTaskEntry] {
        entries.filter { $0.day == day }.sorted {
            let left = $0.priorityPosition ?? 4
            let right = $1.priorityPosition ?? 4
            if left != right { return left < right }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    private var outcomeLabel: String? {
        guard let value = evaluations.first(where: { $0.day == day })?.outcome,
              let outcome = DayOutcome(rawValue: value) else { return nil }
        switch outcome {
        case .active: return "Active planning day"
        case .recovery: return "Recovery day"
        case .missed: return "Unplanned day"
        }
    }

    var body: some View {
        NavigationStack {
            PlannerPage {
                if let outcomeLabel {
                    Label(outcomeLabel, systemImage: "calendar")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
                noteCard(.intention, text: plan?.intention)
                PlannerCard {
                    Text("Priorities").font(.headline)
                    let priorities = dayEntries.filter { $0.priorityPosition != nil }
                    if priorities.isEmpty {
                        Text("No priorities selected.")
                            .font(.subheadline)
                            .foregroundStyle(PlannerStyle.secondaryText)
                    }
                    ForEach(priorities, id: \.id) { entry in entryRow(entry) }
                }
                PlannerCard {
                    Text("Tasks").font(.headline)
                    let remaining = dayEntries.filter { $0.priorityPosition == nil }
                    if remaining.isEmpty {
                        Text("No tasks recorded for this day. Use Quick add to plan one.")
                            .font(.subheadline)
                            .foregroundStyle(PlannerStyle.secondaryText)
                    }
                    ForEach(remaining, id: \.id) { entry in entryRow(entry) }
                    Button("Quick add", systemImage: "plus") { route = .create(day, false) }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(PlannerStyle.onSage)
                    Button("Detailed entry") { route = .create(day, true) }
                        .font(.subheadline)
                }
                noteCard(.reflection, text: plan?.reflection)
            }
            .navigationTitle(PlanningDay.label(for: day))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(item: $route) { route in
                switch route {
                case let .create(day, detailed): TaskEditor(route: .create(day: day, detailed: detailed))
                case let .edit(id): TaskEditor(route: .edit(id))
                case let .history(id, title): HistoryTitleEditor(entryID: id, title: title)
                case let .note(kind): DailyNoteEditor(day: day, kind: kind)
                }
            }
            .plannerErrorAlert()
        }
    }

    private func noteCard(_ kind: DailyNoteKind, text: String?) -> some View {
        PlannerCard {
            Text(kind.title).font(.headline)
            if let text, !text.isEmpty { Text(text) }
            Button("Edit \(kind == .intention ? "intention" : "reflection")") { route = .note(kind) }
                .font(.subheadline.weight(.medium))
        }
    }

    @ViewBuilder private func entryRow(_ entry: DailyTaskEntry) -> some View {
        let task = tasks.first { $0.id == entry.taskID }
        if !isPast, entry.status == EntryStatus.planned.rawValue, let task {
            TaskRow(task: task, onEdit: { route = .edit(task.id) }, priorityAction: {
                feedback.perform {
                    try TaskService(context: context).setPriority(entry.priorityPosition == nil, taskID: task.id)
                }
            }, isPriority: entry.priorityPosition != nil)
        } else {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title)
                    if let status = statusLabel(entry) {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(PlannerStyle.secondaryText)
                    }
                }
                Spacer()
                Menu {
                    Button("Correct historical title") { route = .history(entry.id, entry.title) }
                    if let task {
                        Button("Edit current task") { route = .edit(task.id) }
                    }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Historical task actions")
            }
        }
    }

    private func statusLabel(_ entry: DailyTaskEntry) -> String? {
        switch EntryStatus(rawValue: entry.status) {
        case .moved:
            return entry.destinationDay.map { "Moved to \(PlanningDay.label(for: $0))" } ?? "Moved"
        case .removed: return "Moved to Inbox"
        case .deleted: return "Task deleted"
        case .planned, nil: return nil
        }
    }
}
