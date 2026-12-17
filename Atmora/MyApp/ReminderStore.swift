import SwiftUI
import UserNotifications
import WidgetKit

struct WeatherReminder: Codable, Identifiable {
    let id: String
    let title: String
    let date: Date
    let repeats: Bool
    var nextDate: Date? {
        if !repeats { return date > .now ? date : nil }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Calendar.current.nextDate(after: .now, matching: parts, matchingPolicy: .nextTime)
    }
}

@MainActor @Observable
final class ReminderStore {
    private(set) var reminders: [WeatherReminder] = []
    var message: String?
    private let defaults: UserDefaults
    private let delegate = AtmoraNotificationDelegate()
    private var canSave = true
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "atmora.reminders") {
            do { reminders = try JSONDecoder().decode([WeatherReminder].self, from: data) }
            catch { canSave = false; message = "Saved reminders could not be loaded. Your saved data is unchanged." }
        }
        UNUserNotificationCenter.current().delegate = delegate
        syncWidget()
    }
    func add(title: String, date: Date, repeats: Bool) async -> Bool {
        guard canSave else { return false }
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, repeats || date > .now else { message = "Choose a title and a future reminder time."; return false }
        do {
            let center = UNUserNotificationCenter.current()
            let allowed = try await center.requestAuthorization(options: [.alert, .sound])
            guard allowed else { message = "Notifications are off. Enable them for Atmora in iOS Settings to receive reminders."; return false }
            let item = WeatherReminder(id: UUID().uuidString, title: title, date: date, repeats: repeats)
            let content = UNMutableNotificationContent(); content.title = "A little weather reminder"; content.body = title; content.sound = .default
            let components = Calendar.current.dateComponents(repeats ? [.hour, .minute] : [.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
            try await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
            reminders.append(item)
            do { try persist() } catch { reminders.removeLast(); center.removePendingNotificationRequests(withIdentifiers: [item.id]); throw error }
            message = nil; syncWidget(); return true
        } catch { message = "This reminder could not be scheduled. Please try again."; return false }
    }
    func remove(_ item: WeatherReminder) {
        guard canSave else { return }
        let old = reminders; reminders.removeAll { $0.id == item.id }
        do { try persist(); UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [item.id]); syncWidget() }
        catch { reminders = old; message = "The reminder could not be removed." }
    }
    func syncWidget() {
        let next = reminders.compactMap { reminder in reminder.nextDate.map { (reminder, $0) } }.min { $0.1 < $1.1 }
        WidgetDataStore.reminder(title: next?.0.title, date: next?.1, repeats: next?.0.repeats ?? false)
        WidgetCenter.shared.reloadAllTimelines()
    }
    private func persist() throws { defaults.set(try JSONEncoder().encode(reminders), forKey: "atmora.reminders") }
}
private final class AtmoraNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
