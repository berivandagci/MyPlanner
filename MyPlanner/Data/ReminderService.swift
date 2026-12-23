import Foundation
import SwiftData
import UserNotifications
import Observation

@MainActor
struct ReminderService {
    private let center = UNUserNotificationCenter.current()
    private let identifier = "myplanner.daily-planning"
    let context: ModelContext

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func requestAuthorization() async throws -> UNAuthorizationStatus {
        _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        return await authorizationStatus()
    }

    func reconcile(preference: AppPreferences, status: UNAuthorizationStatus) async throws {
        guard preference.remindersEnabled, Self.canNotify(status) else {
            cancelAll()
            return
        }
        let minutes = preference.reminderMinutes
        let pending = await center.pendingNotificationRequests()
        if let trigger = pending.first(where: { $0.identifier == identifier })?.trigger as? UNCalendarNotificationTrigger,
           trigger.repeats, trigger.dateComponents.hour == minutes / 60,
           trigger.dateComponents.minute == minutes % 60 {
            return
        }
        try await schedule(minutes: minutes)
    }

    static func canNotify(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional || status == .ephemeral
    }

    func cancelAll() {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    private func schedule(minutes: Int) async throws {
        let content = UNMutableNotificationContent()
        content.title = "MyPlanner"
        content.body = "A little time to plan your day, whenever you’re ready."
        content.sound = .default
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

@MainActor
@Observable
final class ReminderState {
    private(set) var authorization: UNAuthorizationStatus?
    private(set) var busy = false
    private(set) var errorMessage: String?
    private var refreshPending = false

    func clearError() { errorMessage = nil }

    func refresh(context: ModelContext) async {
        guard !busy else {
            refreshPending = true
            return
        }
        await perform(context: context) { _, _ in }
    }

    func setEnabled(_ enabled: Bool, context: ModelContext) async {
        await perform(context: context) { preference, service in
            if enabled, self.authorization == .notDetermined {
                self.authorization = try await service.requestAuthorization()
            }
            if enabled, let status = self.authorization, !ReminderService.canNotify(status) {
                return
            }
            preference.remindersEnabled = enabled
            try context.save()
        }
    }

    func setTime(_ minutes: Int, context: ModelContext) async {
        await perform(context: context) { preference, _ in
            preference.reminderMinutes = minutes
            try context.save()
        }
    }

    private func perform(context: ModelContext,
                         action: (AppPreferences, ReminderService) async throws -> Void) async {
        guard !busy else { return }
        busy = true
        errorMessage = nil
        defer {
            busy = false
            if refreshPending {
                refreshPending = false
                Task { await self.refresh(context: context) }
            }
        }
        let service = ReminderService(context: context)
        authorization = await service.authorizationStatus()
        do {
            guard let preference = try context.fetch(FetchDescriptor<AppPreferences>()).first else { return }
            do {
                try await action(preference, service)
            } catch {
                context.rollback()
                throw error
            }
            if !preference.remindersEnabled || !ReminderService.canNotify(authorization ?? .notDetermined) {
                service.cancelAll()
            }
            try await service.reconcile(preference: preference, status: authorization ?? .notDetermined)
        } catch {
            errorMessage = "MyPlanner couldn’t update the daily reminder. Please try again. \(error.localizedDescription)"
        }
    }
}
