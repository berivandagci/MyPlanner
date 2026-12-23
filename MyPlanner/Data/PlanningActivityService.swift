import Foundation
import SwiftData

struct StreakState {
    private(set) var current = 0
    private(set) var best = 0
    private(set) var streakID: UUID?
    private(set) var recoveryAvailable = false
    private(set) var replenishmentProgress = 0

    init(evaluations: [DayEvaluation] = []) {
        for evaluation in evaluations.sorted(by: { $0.day < $1.day }) {
            if let outcome = DayOutcome(rawValue: evaluation.outcome) {
                apply(outcome, id: evaluation.id)
            }
        }
    }

    mutating func apply(_ outcome: DayOutcome, id: UUID) {
        switch outcome {
        case .active:
            if streakID == nil {
                streakID = id
                recoveryAvailable = true
                replenishmentProgress = 0
            } else if !recoveryAvailable {
                replenishmentProgress += 1
                if replenishmentProgress >= 7 {
                    recoveryAvailable = true
                }
            }
            current += 1
            best = max(best, current)
        case .recovery:
            recoveryAvailable = false
            replenishmentProgress = 0
        case .missed:
            current = 0
            streakID = nil
            recoveryAvailable = false
            replenishmentProgress = 0
        }
    }
}

@MainActor
struct PlanningActivityService {
    let context: ModelContext

    // Call from launch, foreground and calendar/time zone changes.
    func reconcile(now: Date = .now, timeZone: TimeZone = .current) throws {
        do {
            _ = try reconcileInTransaction(now: now, timeZone: timeZone)
            if context.hasChanges { try context.save() }
        } catch {
            context.rollback()
            throw error
        }
    }

    // The caller saves this together with the qualifying plan change.
    func recordTodayInTransaction(now: Date = .now, timeZone: TimeZone = .current) throws {
        let (_, lastDay) = try reconcileInTransaction(now: now, timeZone: timeZone)
        let today = PlanningDay.key(for: now, timeZone: timeZone)
        // A finalized date, including one revisited during travel, stays unchanged.
        if let lastDay, lastDay >= today { return }
        let evaluation = DayEvaluation(day: today, outcome: DayOutcome.active.rawValue, timeZoneID: timeZone.identifier)
        context.insert(evaluation)
        context.insert(PlanningRecord(day: today, activityAt: now, timeZoneID: timeZone.identifier))
    }

    func planReady() throws {
        do {
            try recordTodayInTransaction()
            if context.hasChanges { try context.save() }
        } catch {
            context.rollback()
            throw error
        }
    }

    private func reconcileInTransaction(now: Date, timeZone: TimeZone) throws -> (StreakState, String?) {
        let preferences = try context.fetch(FetchDescriptor<AppPreferences>()).first
        let previousZone = preferences?.lastObservedTimeZoneID.flatMap(TimeZone.init(identifier:)) ?? timeZone
        let localToday = PlanningDay.key(for: now, timeZone: timeZone)
        let previousZoneToday = PlanningDay.key(for: now, timeZone: previousZone)
        // Evaluate elapsed days in the last observed zone, and honor a forward
        // local date change. Never reopen a finalized date.
        let cutoff = max(localToday, previousZoneToday)
        let evaluations = try context.fetch(FetchDescriptor<DayEvaluation>(
            sortBy: [SortDescriptor(\.day)]
        ))
        var state = StreakState(evaluations: evaluations)
        var lastDay = evaluations.last?.day
        if let last = lastDay, var day = PlanningDay.next(after: last) {
            while day < cutoff {
                let outcome: DayOutcome
                if state.current > 0 && state.recoveryAvailable, let streakID = state.streakID {
                    outcome = .recovery
                    context.insert(RecoveryRecord(day: day, timeZoneID: previousZone.identifier, streakID: streakID))
                } else {
                    outcome = .missed
                }
                let evaluation = DayEvaluation(day: day, outcome: outcome.rawValue, timeZoneID: previousZone.identifier)
                context.insert(evaluation)
                state.apply(outcome, id: evaluation.id)
                lastDay = day
                guard let next = PlanningDay.next(after: day), next > day else { break }
                day = next
            }
        }
        if let preferences, preferences.lastObservedTimeZoneID != timeZone.identifier {
            preferences.lastObservedTimeZoneID = timeZone.identifier
        }
        return (state, lastDay)
    }
}
