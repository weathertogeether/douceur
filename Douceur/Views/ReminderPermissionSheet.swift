import SwiftUI
import SwiftData
import UIKit
import UserNotifications

/// Когда можно самим предложить включить напоминания. Чистое правило, проверяется модульными тестами.
enum ReminderPermissionPolicy {
    static let declinedKey = "reminder-permission-declined-at"
    /// После «Не сейчас» сами не предлагаем столько дней.
    static let pauseDays = 14

    static func shouldOffer(isPro: Bool, notDetermined: Bool, lastDeclined: Date?, now: Date, uiTesting: Bool) -> Bool {
        guard isPro, notDetermined, !uiTesting else { return false }
        guard let lastDeclined else { return true }
        // Часы перевели назад, и отказ оказался «в будущем»: не молчим вечно.
        if lastDeclined > now { return true }
        let pause: TimeInterval = TimeInterval(pauseDays) * 86_400
        return now.timeIntervalSince(lastDeclined) >= pause
    }
}

/// Лист-пояснение перед системным запросом уведомлений. Показывается из `ContentView`,
/// когда поверх ничего не открыто: после покупки Pro или после сохранения средства со сроком.
@MainActor
@Observable
final class ReminderPermissionPrompt {
    static let shared = ReminderPermissionPrompt()

    var isPresented = false
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private let defaults = UserDefaults.standard

    /// В UI-тестах и на снимках лист сам не появляется (`-allow-notif-prompt` возвращает его).
    private static var isUITesting: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-ui-testing") && !args.contains("-allow-notif-prompt")
    }

    /// Предложить, если есть Pro, систему ещё не спрашивали и «Не сейчас» было не меньше 14 дней назад.
    /// Ждёт, пока закроются листы (форма добавления, экран Pro), до 30 секунд; не дождался — промолчит до следующего повода.
    func offerIfNeeded() {
        guard !isPresented, waiting == nil, !Self.isUITesting else { return }
        waiting = Task { [weak self] in
            await self?.waitAndPresent()
            self?.waiting = nil
        }
    }

    private func waitAndPresent() async {
        let status = await ExpiryReminders.shared.authorizationStatus()
        let last = defaults.object(forKey: ReminderPermissionPolicy.declinedKey) as? Date
        guard ReminderPermissionPolicy.shouldOffer(isPro: ProAccess.isPro, notDetermined: status == .notDetermined,
                                                   lastDeclined: last, now: .now, uiTesting: Self.isUITesting) else { return }
        var freeInARow = 0
        for _ in 0..<75 {
            try? await Task.sleep(for: .milliseconds(400))
            if Task.isCancelled { return }
            freeInARow = Self.screenIsFree ? freeInARow + 1 : 0
            // Два раза подряд: лист под нами успел закрыться до конца.
            if freeInARow >= 2 {
                // Пока ждали, разрешение могли спросить в другом месте (лист «Напоминание») или Pro пропал.
                guard ProAccess.isPro, await ExpiryReminders.shared.authorizationStatus() == .notDetermined else { return }
                isPresented = true
                return
            }
        }
    }

    func markDeclined(now: Date = .now) {
        defaults.set(now, forKey: ReminderPermissionPolicy.declinedKey)
    }

    /// Приложение на экране, и поверх главного окна ничего не открыто.
    private static var screenIsFree: Bool {
        guard UIApplication.shared.applicationState == .active else { return false }
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?.rootViewController
        guard let root else { return false }
        return root.presentedViewController == nil
    }
}

/// Спун просит разрешения напоминать о сроках. «Разрешить» ведёт к системному запросу,
/// «Не сейчас» (и смахивание) системный запрос не тратит.
struct ReminderPermissionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var allowed = false

    var body: some View {
        VStack(spacing: 0) {
            MoodOrb(mood: .day, size: 64, emotion: .joy)
                .padding(.top, 28)

            Text(L("Можно я буду напоминать тебе о сроках? Напишу заранее, чтобы ничего не пропало зря"))
                .font(.app(size: 17, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(SpoonBubbleFill(), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.top, 12)

            Text(L("Только о сроках годности, без рекламы"))
                .font(.app(size: 13))
                .foregroundStyle(Color.bloomMuted)
                .multilineTextAlignment(.center)
                .padding(.top, 12)

            Spacer(minLength: 16)

            Button(L("Разрешить напоминания")) { allow() }
                .buttonStyle(BloomPrimaryButtonStyle())
                .accessibilityIdentifier("reminder-permission-allow")
            Button { dismiss() } label: {
                Text(L("Не сейчас")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomMuted)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            .accessibilityIdentifier("reminder-permission-later")
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(BloomBackground())
        .presentationDetents([.height(420), .large])
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
        .onDisappear {
            if !allowed { ReminderPermissionPrompt.shared.markDeclined() }
        }
    }

    private func allow() {
        allowed = true
        let context = modelContext
        dismiss()
        Task { @MainActor in
            // Системное окно показываем, когда лист уже ушёл.
            try? await Task.sleep(for: .milliseconds(350))
            if await ExpiryReminders.shared.requestPermissionIfNeeded() {
                ExpiryReminders.shared.scheduleSoon(context: context)
            }
        }
    }
}
