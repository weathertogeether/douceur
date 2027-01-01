import SwiftUI
import UIKit
import SwiftData

@main
struct DouceurApp: App {
    @UIApplicationDelegateAdaptor(DouceurAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer

    init() {
        if !ProcessInfo.processInfo.arguments.contains("-ui-testing") { AppAppearance.setFirstLaunchDefault() }
        let navFont = AppFont.uiFont(family: AppFont.titleFamily, size: 34, weight: .bold)
        let inline = AppFont.uiFont(family: AppFont.titleFamily, size: 17, weight: .bold)
        // QA run 9, B6: заголовки листов — по теме (в тёмной светлые, как bloomInk).
        let ink = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(hex: 0xF4F0FA)
                : UIColor(red: 0.10, green: 0.09, blue: 0.13, alpha: 1)
        }
        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.largeTitleTextAttributes = [.font: navFont, .foregroundColor: ink]
        nav.titleTextAttributes = [.font: inline, .foregroundColor: ink]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UITabBar.appearance().unselectedItemTintColor = UIColor(red: 0.45, green: 0.42, blue: 0.53, alpha: 1)
        // UI-тесты запускаются с чистым хранилищем при каждом запуске.
        let inMemory = ProcessInfo.processInfo.arguments.contains("-ui-testing")
        do {
            container = try ModelContainer(
                for: Product.self, BrandShipment.self, DayNote.self, Brand.self,
                     CustomBadge.self, ProductMetric.self,
                     CustomSection.self, CustomCategory.self, ProductCollection.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
        } catch {
            fatalError("Не удалось создать хранилище: \(error)")
        }
        NotificationDelegate.container = container
        // Покупки: слушаем транзакции с самого запуска и сверяем право на Pro.
        Task { @MainActor in ProStore.shared.start() }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .toggleStyle(AppToggleStyle())
                .tint(Color.bloomInk)
                .onAppear { TapToDismissKeyboard.install(); AppAppearance.apply() }
                // 1.2 (20): тёмная тема «ночная лаванда» — по системной настройке телефона.
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            // Уходя в фон, сверяем напоминания с последними правками.
            // Вернулись в приложение — убираем в архив то, что пролежало в «Обновить» дольше срока.
            if phase == .active {
                DayClock.shared.refresh()
                Lifecycle.sweep(context: container.mainContext)
                // Подписка могла закончиться или продлиться, пока приложение было свёрнуто.
                Task { await ProStore.shared.refreshEntitlements() }
                Task { await NotificationDelegate.finishPending(context: container.mainContext) }
            }
            // Виджету – свежие сроки: и когда открыли, и когда свернули после правок.
            if phase == .active || phase == .background { WidgetBridge.refresh(context: container.mainContext) }
            if phase == .background {
                let context = container.mainContext
                let work = BackgroundWork(name: "reschedule-reminders")
                Task {
                    await ExpiryReminders.shared.rescheduleAll(context: context)
                    work.end()
                }
            }
        }
    }
}
