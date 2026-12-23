import SwiftUI
import SwiftData

private struct InsightDay: Identifiable {
    let id: String
}

private struct CategoryCount: Identifiable {
    let category: TaskCategory
    let count: Int
    var id: UUID { category.id }
}

struct InsightsView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var evaluations: [DayEvaluation]
    @Query private var tasks: [PlannerTask]
    @Query(sort: \TaskCategory.sortOrder) private var categories: [TaskCategory]
    @State private var showTasks = false
    @State private var month = Date.now
    @State private var selectedDay: InsightDay?

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.locale = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }

    private var streak: StreakState { StreakState(evaluations: evaluations) }
    private var monthKey: String { String(PlanningDay.key(for: month).prefix(7)) }
    private var monthTitle: String { month.formatted(.dateTime.month(.wide).year()) }
    private var isCurrentMonth: Bool { monthKey == String(PlanningDay.key().prefix(7)) }
    private var monthEvaluations: [DayEvaluation] { evaluations.filter { $0.day.hasPrefix(monthKey + "-") } }
    private var plannedCount: Int { monthEvaluations.filter { $0.outcome == DayOutcome.active.rawValue }.count }
    private var weekCompleted: Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now) else { return 0 }
        return tasks.filter { task in
            task.isCompleted && (task.completedAt.map { $0 >= week.start && $0 < week.end } ?? false)
        }.count
    }
    private var openCount: Int { tasks.filter { !$0.isCompleted }.count }
    private var topCategories: [CategoryCount] {
        var counts: [CategoryCount] = []
        for category in categories {
            let count = tasks.filter { $0.categoryID == category.id }.count
            if count > 0 {
                counts.append(CategoryCount(category: category, count: count))
            }
        }
        counts.sort { left, right in
            if left.count == right.count { return left.category.sortOrder < right.category.sortOrder }
            return left.count > right.count
        }
        return Array(counts.prefix(3))
    }

    var body: some View {
        PlannerPage {
            overviewCard
            rhythmCard
            recoveryCard
            taskCard
        }
        .navigationTitle("Insights")
        .sheet(item: $selectedDay) { DayPlanSheet(day: $0.id) }
    }

    private var overviewCard: some View {
        PlannerCard {
                Label("Planning overview", systemImage: "leaf")
                    .font(.headline)
                    .foregroundStyle(PlannerStyle.sage)
                    .accessibilityAddTraits(.isHeader)
                statRow("Current streak", value: "\(streak.current) days")
                statRow("Longest streak", value: "\(streak.best) days")
                Divider()
                monthNavigation
                Text("Planned on \(plannedCount) days")
                    .font(.system(.title2, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Text(monthTitle)
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
        }
    }

    private var rhythmCard: some View {
        PlannerCard {
                Text("Planning rhythm").font(.headline).accessibilityAddTraits(.isHeader)
                Text(monthTitle)
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
                rhythmGrid
                VStack(alignment: .leading, spacing: 8) {
                    legend("Planned", outcome: .active)
                    legend("Recovery", outcome: .recovery)
                    legend("Unplanned", outcome: .missed)
                }
                if monthEvaluations.isEmpty {
                    Text("No planning history recorded for this month yet.")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
        }
    }

    private var recoveryCard: some View {
        PlannerCard {
                Text("Recovery").font(.headline).accessibilityAddTraits(.isHeader)
                if streak.current == 0 {
                    Text("A new streak starts with one recovery day available.")
                        .foregroundStyle(PlannerStyle.secondaryText)
                } else if streak.recoveryAvailable {
                    Label("Recovery available", systemImage: "moon")
                        .foregroundStyle(PlannerStyle.lavender)
                } else {
                    Text("Recovery used")
                        .foregroundStyle(PlannerStyle.secondaryText)
                    ProgressView(value: Double(streak.replenishmentProgress), total: 7)
                        .tint(PlannerStyle.sage)
                        .accessibilityLabel("Recovery replenishment")
                    Text("\(streak.replenishmentProgress) of 7 consecutive planning days")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
        }
    }

    private var taskCard: some View {
        PlannerCard {
                DisclosureGroup("Task overview", isExpanded: $showTasks) {
                    statRow("Open tasks", value: "\(openCount)")
                    statRow("Completed this week", value: "\(weekCompleted)")
                    if !topCategories.isEmpty {
                        Text("Most used categories")
                            .font(.subheadline.weight(.medium))
                        ForEach(topCategories) { item in
                            statRow(item.category.name, value: "\(item.count)")
                        }
                    }
                }
        }
    }

    private var monthNavigation: some View {
        Group {
            if dynamicTypeSize >= .xxxLarge {
                Text(monthTitle).font(.headline)
                HStack {
                    previousMonthButton
                    Spacer()
                    nextMonthButton
                }
            } else {
                HStack {
                    previousMonthButton
                    Spacer()
                    Text(monthTitle).font(.headline)
                    Spacer()
                    nextMonthButton
                }
            }
        }
    }

    @ViewBuilder private func statRow(_ title: String, value: String) -> some View {
        if dynamicTypeSize >= .xxxLarge {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).foregroundStyle(PlannerStyle.secondaryText)
                Text(value)
            }
        } else {
            LabeledContent(title, value: value)
        }
    }

    private var previousMonthButton: some View {
        Button { changeMonth(-1) } label: {
            Image(systemName: "chevron.left").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Previous month")
    }

    private var nextMonthButton: some View {
        Button { changeMonth(1) } label: {
            Image(systemName: "chevron.right").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Next month")
        .disabled(isCurrentMonth)
    }

    private func changeMonth(_ amount: Int) {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let next = calendar.date(byAdding: .month, value: amount, to: start) else { return }
        if String(PlanningDay.key(for: next).prefix(7)) <= String(PlanningDay.key().prefix(7)) {
            month = next
        }
    }

    private var monthCells: [String?] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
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

    private var weekdayLabels: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[($0 + calendar.firstWeekday - 1) % 7] }
    }

    private var rhythmGrid: some View {
        Group {
            if dynamicTypeSize >= .xxxLarge {
                ForEach(monthCells.compactMap { $0 }.filter { $0 <= PlanningDay.key() }, id: \.self) { day in
                    let outcome = monthEvaluations.first(where: { $0.day == day }).flatMap { DayOutcome(rawValue: $0.outcome) }
                    Button {
                        selectedDay = InsightDay(id: day)
                    } label: {
                        Text("\(PlanningDay.label(for: day)), \(outcomeName(outcome, day: day, today: PlanningDay.key()))")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                }
            } else {
                compactRhythmGrid
            }
        }
    }

    private var compactRhythmGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
            ForEach(Array(weekdayLabels.enumerated()), id: \.offset) { _, label in
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(PlannerStyle.secondaryText)
                    .accessibilityHidden(true)
            }
            ForEach(Array(monthCells.enumerated()), id: \.offset) { _, day in
                if let day {
                    rhythmDay(day)
                } else {
                    Color.clear.frame(height: 36).accessibilityHidden(true)
                }
            }
        }
    }

    private func rhythmDay(_ day: String) -> some View {
        let outcome = monthEvaluations.first(where: { $0.day == day }).flatMap { DayOutcome(rawValue: $0.outcome) }
        let today = PlanningDay.key()
        let number = PlanningDay.date(for: day).map { calendar.component(.day, from: $0) } ?? 0
        return Button {
            selectedDay = InsightDay(id: day)
        } label: {
            ZStack {
                dayMarker(outcome)
                    .frame(width: 30, height: 30)
                Text("\(number)")
                    .font(.caption.weight(day == today ? .semibold : .regular))
                    .foregroundStyle(day > today ? PlannerStyle.secondaryText : PlannerStyle.text)
            }
            .frame(maxWidth: .infinity, minHeight: 36)
            .contentShape(Rectangle())
            .overlay {
                if day == today { Circle().stroke(PlannerStyle.sage, lineWidth: 1).frame(width: 32, height: 32) }
            }
        }
        .buttonStyle(.plain)
        .disabled(day > today)
        .accessibilityLabel("\(PlanningDay.label(for: day)), \(outcomeName(outcome, day: day, today: today))")
    }

    @ViewBuilder private func dayMarker(_ outcome: DayOutcome?) -> some View {
        switch outcome {
        case .active: Circle().fill(PlannerStyle.sageSurface)
        case .recovery: Circle().stroke(PlannerStyle.lavender, lineWidth: 1.5)
        case .missed: Circle().stroke(PlannerStyle.secondaryText.opacity(0.35), lineWidth: 1)
        case nil: Color.clear
        }
    }

    private func outcomeName(_ outcome: DayOutcome?, day: String, today: String) -> String {
        let status: String
        switch outcome {
        case .active: status = "Planned"
        case .recovery: status = "Recovery"
        case .missed: status = "Unplanned"
        case nil: status = day > today ? "Future day" : "No recorded outcome"
        }
        return day == today ? "Today, \(status)" : status
    }

    private func legend(_ title: String, outcome: DayOutcome) -> some View {
        HStack(spacing: 10) {
            dayMarker(outcome).frame(width: 18, height: 18)
            Text(title).font(.caption)
        }
        .accessibilityElement(children: .combine)
    }
}
