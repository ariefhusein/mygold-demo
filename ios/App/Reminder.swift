import Foundation
import UserNotifications

/// Pengingat menabung setiap bulan, dijadwalkan di HP tanpa server.
struct Reminder: Codable {
    var enabled = false
    var day = 1
    var hour = 9
    var minute = 0

    private static let id = "pengingat-menabung"

    static var saved: Reminder {
        UserDefaults.standard.data(forKey: "pengingat").flatMap { try? JSONDecoder().decode(Reminder.self, from: $0) } ?? Reminder()
    }

    /// Pengingat dianggap mati bila izin notifikasinya dicabut di Pengaturan iPhone.
    static func current() async -> Reminder {
        var reminder = saved
        if reminder.enabled, await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied { reminder.enabled = false }
        return reminder
    }

    /// Mengembalikan false bila izin notifikasi ditolak.
    func save() async -> Bool {
        let center = UNUserNotificationCenter.current()
        var next = self
        next.day = min(28, max(1, day)) // tanggal 29-31 tidak ada di semua bulan
        next.hour = min(23, max(0, hour))
        next.minute = min(59, max(0, minute))
        if next.enabled {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
            let content = UNMutableNotificationContent()
            content.title = "Waktunya menabung emas"
            content.body = "Catat pembelian bulan ini dan lihat kemajuan targetmu."
            content.sound = .default
            let when = DateComponents(day: next.day, hour: next.hour, minute: next.minute)
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
            guard (try? await center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: trigger))) != nil else { return false }
        } else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.id])
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(next), forKey: "pengingat")
        return true
    }
}
