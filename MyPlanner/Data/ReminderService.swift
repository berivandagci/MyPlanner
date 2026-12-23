import Foundation
import SwiftData
import UserNotifications

@MainActor
struct ReminderService {
    private let center = UNUserNotificationCenter.current()
    private let identifier = "myplanner.daily-planning"
    let context: ModelContext

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func enable(preference: AppPreferences) async throws -> Bool {
        var status = await authorizationStatus()
        if status == .notDetermined {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            status = await authorizationStatus()
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else {
            preference.remindersEnabled = false
            try context.save()
            return false
        }
        try await schedule(minutes: preference.reminderMinutes)
        preference.remindersEnabled = true
        try context.save()
        return true
    }

    func disable(preference: AppPreferences) throws {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        preference.remindersEnabled = false
        try context.save()
    }

    func updateTime(_ minutes: Int, preference: AppPreferences) async throws {
        if preference.remindersEnabled { try await schedule(minutes: minutes) }
        preference.reminderMinutes = minutes
        try context.save()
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
