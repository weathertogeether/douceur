import Foundation
import SwiftData
import UIKit
import UserNotifications

// `ProAccess` (правило доступа к Pro) живёт в Services/ProAccess.swift.

/// Локальные напоминания о сроках годности (функция Pro).
/// Разрешение спрашиваем не при запуске, а когда человек впервые открывает напоминание
/// или включает его. iOS хранит не больше 64 ожидающих уведомлений — ставим ближайшие.
@MainActor
final class ExpiryReminders {
    static let shared = ExpiryReminders()
    static let idPrefix = "expiry-"
    private static let limit = 60

    private var pending: Task<Void, Never>?
    private let center = UNUserNotificationCenter.current()

    /// Варианты «Напомнить за».
    static let leadOptions: [Int] = [0, 3, 7, 14, 30]

    static func leadTitle(_ days: Int) -> String {
        days == 0 ? L("В день окончания") : L("За \(days) \(BloomFormat.days(days))")
    }

    static func shortLeadTitle(_ days: Int) -> String {
        days == 0 ? L("в день окончания") : L("за \(days) дн")
    }

    // MARK: Разрешение

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Спрашивает разрешение, только если ещё не спрашивали. Возвращает, можно ли показывать уведомления.
    @discardableResult
    func requestPermissionIfNeeded() async -> Bool {
        let status = await authorizationStatus()
        switch status {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            return granted
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    // MARK: Расписание

    /// Когда сработает напоминание для средства (или nil, если не нужно).
    static func fireDate(for product: Product, now: Date = .now) -> Date? {
        guard product.reminderEnabled, product.isOnShelf, let expiry = product.effectiveExpiry else { return nil }
        let calendar = Calendar.current
        let expiryDay = calendar.startOfDay(for: expiry)
        func at(_ day: Date) -> Date? {
            calendar.date(bySettingHour: min(max(product.reminderHour, 0), 23), minute: 0, second: 0, of: day)
        }
        if let leadDay = calendar.date(byAdding: .day, value: -max(product.reminderLeadDays, 0), to: expiryDay),
           let date = at(leadDay), date > now {
            return date
        }
        // «За N дней» уже прошло (средство добавили, когда до конца срока меньше N дней) — NEW-08.
        // Не молчим до последнего дня: напоминаем в ближайший разумный момент после добавления
        // (от даты добавления/новой упаковки, чтобы при каждой перепланировке не сдвигать и не повторять):
        // до конца ≥ 2 дней — на следующий день в выбранный час, меньше — через час после добавления.
        // QA M2: и от момента, когда меняли напоминание или срок, — иначе у давно добавленного средства
        // «за 30 дней» при 12 оставшихся уезжало на день окончания.
        let anchor = max(product.createdAt, product.renewedAt ?? .distantPast, product.reminderAnchorAt ?? .distantPast)
        let anchorDay = calendar.startOfDay(for: anchor)
        let daysAtAnchor = calendar.dateComponents([.day], from: anchorDay, to: expiryDay).day ?? 0
        if daysAtAnchor >= 2 {
            if let nextDay = calendar.date(byAdding: .day, value: 1, to: anchorDay),
               let date = at(nextDay), date > now, date < expiryDay { return date }
        } else if daysAtAnchor >= 0 {
            let soon = anchor.addingTimeInterval(3600)
            if soon > now, soon < (at(expiryDay) ?? soon) { return soon }
        }
        // Иначе — в день окончания.
        if let date = at(expiryDay), date > now { return date }
        return nil
    }

    /// Все моменты, когда напомним о средстве: ближайший (`fireDate`) и, если он раньше дня окончания,
    /// ещё и сам день окончания. Раньше второе ставилось только при следующей перепланировке, то есть
    /// если приложение открывали между первым напоминанием и концом срока.
    static func fireDates(for product: Product, now: Date = .now) -> [Date] {
        guard let first = fireDate(for: product, now: now) else { return [] }
        guard let expiry = product.effectiveExpiry else { return [first] }
        let calendar = Calendar.current
        let expiryDay = calendar.startOfDay(for: expiry)
        guard first < expiryDay,
              let last = calendar.date(bySettingHour: min(max(product.reminderHour, 0), 23), minute: 0, second: 0, of: expiryDay),
              last > now else { return [first] }
        return [first, last]
    }

    /// Время напоминания для подписей: «10:00», а у срочного «через час» настоящее время.
    static func timeText(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// Текст уведомления: «Noni Energy Ampoule: срок через 7 дней».
    static func body(for product: Product, fireDate: Date) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: fireDate),
                                           to: calendar.startOfDay(for: product.effectiveExpiry ?? fireDate)).day ?? 0
        let when = days <= 0 ? L("срок заканчивается сегодня") : L("срок через \(days) \(BloomFormat.days(days))")
        return "\(product.displayName): \(when)"
    }

    /// Перепланировать всё с небольшой задержкой (несколько правок подряд — одно обновление).
    func scheduleSoon(context: ModelContext) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await self?.rescheduleAll(context: context)
        }
    }

    /// Снимает все наши напоминания и ставит заново ближайшие (не больше 60).
    func rescheduleAll(context: ModelContext) async {
        // 20.12: получения от брендов убраны — их отложенные напоминания о дедлайнах снимаем тоже.
        let ours = await center.pendingNotificationRequests().map(\.identifier).filter {
            $0.hasPrefix(Self.idPrefix) || $0.hasPrefix("shipment") || $0.hasPrefix("deadline") || $0.hasPrefix("brand-")
        }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        guard ProAccess.isPro else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        let now = Date.now
        // На средство до двух напоминаний: заранее и в день окончания. Берём ближайшие по времени.
        let planned = products
            .flatMap { product -> [(Product, Date, Bool)] in
                Self.fireDates(for: product, now: now).enumerated().map { (product, $0.element, $0.offset > 0) }
            }
            .sorted { $0.1 < $1.1 }
            .prefix(Self.limit)

        for (product, date, isLastDay) in planned {
            if product.uid.isEmpty { product.uid = UUID().uuidString }
            let content = UNMutableNotificationContent()
            content.title = L("Срок годности")
            content.body = Self.body(for: product, fireDate: date)
            content.sound = .default
            content.userInfo = ["productUID": product.uid]
            content.categoryIdentifier = NotificationDelegate.expiryCategory
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let identifier = Self.idPrefix + product.uid + (isLastDay ? "-day" : "")
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }
}

extension ExpiryReminders {
    /// Для проверки (симулятор и строка «Проверить напоминание» в Профиле): то же уведомление, что и по сроку,
    /// но через `seconds` секунд. Идентификатор без `expiry-`, поэтому перепланировка при сворачивании его не снимает.
    /// Возвращает false, если уведомления не разрешены.
    @discardableResult
    func scheduleDebug(for product: Product, after seconds: Double) async -> Bool {
        guard await requestPermissionIfNeeded() else { return false }
        if product.uid.isEmpty { product.uid = UUID().uuidString }
        let content = UNMutableNotificationContent()
        content.title = L("Срок годности")
        let fire = Date.now.addingTimeInterval(seconds)
        // Сколько дней до срока на самом деле осталось в момент показа.
        content.body = Self.body(for: product, fireDate: fire)
        content.sound = .default
        content.userInfo = ["productUID": product.uid]
        content.categoryIdentifier = NotificationDelegate.expiryCategory
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: "debug-reminder", content: content, trigger: trigger))
        return true
    }

    /// Средство для проверочного напоминания: на полке с ближайшим ещё не вышедшим сроком, иначе любое.
    static func debugTarget(in products: [Product], now: Date = .now) -> Product? {
        let shelf = products.filter(\.isOnShelf)
        let dated = shelf.compactMap { product -> (Product, Date)? in
            guard let expiry = product.effectiveExpiry, expiry > now else { return nil }
            return (product, expiry)
        }
        if let nearest = dated.min(by: { $0.1 < $1.1 }) { return nearest.0 }
        return shelf.first ?? products.first
    }
}

/// Просит у iOS время закончить короткую работу, когда приложение уходит в фон.
@MainActor
final class BackgroundWork {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// Куда перейти после нажатия на уведомление.
@MainActor
final class NotificationRouter: ObservableObject {
    static let shared = NotificationRouter()
    @Published var productUID: String?
}

/// Показывает уведомления и когда приложение открыто; по нажатию открывает карточку.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    static let expiryCategory = "expiry"
    static let finishAction = "finish"
    /// База приложения: кнопка в уведомлении работает и тогда, когда экран не открыт.
    @MainActor static var container: ModelContainer?

    /// Кнопка «Закончилось» под напоминанием о сроке.
    static func registerActions() {
        let finish = UNNotificationAction(identifier: finishAction, title: L("Закончилось"), options: [])
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: expiryCategory, actions: [finish], intentIdentifiers: [])
        ])
    }

    private static let pendingKey = "reminder-finish-pending"

    /// Нажатие запоминаем сразу: если процесс закроют до записи в базу, доделаем при открытии приложения.
    private static func remember(_ uid: String) {
        let pending = UserDefaults.standard.stringArray(forKey: pendingKey) ?? []
        UserDefaults.standard.set(pending.filter { $0 != uid } + [uid], forKey: pendingKey)
    }

    private static func forget(_ uid: String) {
        let pending = (UserDefaults.standard.stringArray(forKey: pendingKey) ?? []).filter { $0 != uid }
        UserDefaults.standard.set(pending.isEmpty ? nil : pending, forKey: pendingKey)
    }

    @MainActor
    static func finishPending(context: ModelContext) async {
        for uid in UserDefaults.standard.stringArray(forKey: pendingKey) ?? [] { await finish(uid: uid, context: context) }
    }

    /// Средство уходит в «Пора обновить», как по кнопке в карточке. Уже убранное с полки не трогаем.
    @MainActor
    static func finish(uid: String, context: ModelContext) async {
        let descriptor = FetchDescriptor<Product>(predicate: #Predicate { $0.uid == uid })
        guard let found = try? context.fetch(descriptor) else { return }
        guard let product = found.first, product.isOnShelf else { forget(uid); return }
        product.markFinished()
        guard (try? context.save()) != nil else { return }
        forget(uid)
        await ExpiryReminders.shared.rescheduleAll(context: context)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let uid = response.notification.request.content.userInfo["productUID"] as? String
        let action = response.actionIdentifier
        if let uid, action == Self.finishAction { Self.remember(uid) }
        Task { @MainActor in
            // Приложение в фоне: без этого iOS может усыпить его посреди записи, и «Закончилось» сработает только при открытии.
            let work = BackgroundWork(name: "notification-action")
            defer { work.end() }
            if let uid, action == Self.finishAction {
                if let context = Self.container?.mainContext { await Self.finish(uid: uid, context: context) }
            } else if let uid {
                NotificationRouter.shared.productUID = uid
            }
            completionHandler()
        }
    }
}

final class DouceurAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        NotificationDelegate.registerActions()
        return true
    }
}
