import SwiftUI
import SwiftData
import UserNotifications

/// Напоминание для одного средства: срок, «напомнить за», время, вкл/выкл.
/// Оформлено как лист «Оттенок»: заголовок Playfair, чёрная капсула «Готово», белые строки.
struct ProductReminderSheet: View {
    @Bindable var product: Product
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @State private var status: UNAuthorizationStatus = .notDetermined

    private let hours = Array(7...22)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BloomSheetHeader(title: L("Напоминание")) { dismiss() }

                Text(product.displayName)
                    .font(.app(size: 15))
                    .foregroundStyle(Color.bloomMuted)
                    .lineLimit(1)
                    .padding(.top, -8)

                // Срок и переключатель
                VStack(spacing: 0) {
                    BloomValueRow(title: L("Годен до"), value: expiryText, chevron: false)
                    divider
                    HStack(spacing: 12) {
                        Text(L("Напомнить")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        Spacer(minLength: 8)
                        Toggle(L("Напомнить"), isOn: enabledBinding).toggleStyle(InkToggleStyle())
                    }
                    .frame(minHeight: 54)
                }
                .padding(.horizontal, 16)
                .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                if product.effectiveExpiry == nil {
                    Text(L("Сначала укажите срок годности или срок после вскрытия в разделе «Сроки», тогда будет о чём напомнить."))
                        .font(.app(size: 13))
                        .foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }

                if product.reminderEnabled {
                    Text(L("Напомнить за"))
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .padding(.leading, 4)
                    VStack(spacing: 0) {
                        ForEach(Array(ExpiryReminders.leadOptions.enumerated()), id: \.element) { index, days in
                            if index > 0 { divider }
                            Button {
                                product.reminderLeadDays = days
                                UISelectionFeedbackGenerator().selectionChanged()
                            } label: {
                                HStack {
                                    Text(ExpiryReminders.leadTitle(days))
                                        .font(.app(size: 15, weight: product.reminderLeadDays == days ? .semibold : .regular))
                                        .foregroundStyle(Color.bloomInk)
                                    Spacer()
                                    if product.reminderLeadDays == days {
                                        Image(systemName: "checkmark").accessibilityHidden(true).font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(Color.bloomInk)
                                    }
                                }
                                .frame(minHeight: 50)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(product.reminderLeadDays == days ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    VStack(spacing: 0) {
                        Menu {
                            Picker(L("Время"), selection: $product.reminderHour) {
                                ForEach(hours, id: \.self) { Text(hourText($0)).tag($0) }
                            }
                        } label: {
                            BloomValueRow(title: L("Время"), value: hourText(product.reminderHour))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    summary
                }

                if status == .denied {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("Уведомления для Douceur выключены в Настройках, напоминание не придёт."))
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        } label: {
                            Text(L("Открыть Настройки"))
                                .font(.app(size: 15, weight: .semibold))
                                .foregroundStyle(Color.bloomOnAction)
                                .padding(.horizontal, 18)
                                .frame(height: 44)
                                .background(Color.bloomAction, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                Text(L("Напоминания о сроках входят в Douceur Pro. Сейчас бесплатно."))
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Color.bloomCanvas.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task {
            // Разрешение спрашиваем здесь, а не при запуске приложения.
            let args = ProcessInfo.processInfo.arguments
            if product.reminderEnabled, ProAccess.isPro, !args.contains("-ui-testing") || args.contains("-allow-notif-prompt") {
                await ExpiryReminders.shared.requestPermissionIfNeeded()
            }
            status = await ExpiryReminders.shared.authorizationStatus()
        }
        .onDisappear {
            ExpiryReminders.shared.scheduleSoon(context: modelContext)
        }
        .onChange(of: product.reminderLeadDays) { _, _ in product.reminderAnchorAt = .now }
        .onChange(of: product.reminderHour) { _, _ in product.reminderAnchorAt = .now }
        .onChange(of: product.reminderEnabled) { _, _ in product.reminderAnchorAt = .now }
    }

    private var divider: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { product.reminderEnabled },
            set: { on in
                withAnimation(.snappy) { product.reminderEnabled = on }
                if on {
                    Task {
                        await ExpiryReminders.shared.requestPermissionIfNeeded()
                        status = await ExpiryReminders.shared.authorizationStatus()
                    }
                }
            }
        )
    }

    private var expiryText: String {
        guard let date = product.effectiveExpiry else { return L("Не указан") }
        let f = AppLocale.dateFormatter(ru: "d MMM yyyy", template: "dMMMyyyy")
        return f.string(from: date)
    }

    private func hourText(_ hour: Int) -> String { String(format: "%02d:00", hour) }

    @ViewBuilder private var summary: some View {
        if let date = ExpiryReminders.fireDate(for: product) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "bell").accessibilityHidden(true)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Напомним \(BloomFormat.dayMonthYear(date)) в \(ExpiryReminders.timeText(date))"))
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                    Text(ExpiryReminders.body(for: product, fireDate: date))
                        .font(.app(size: 13))
                        .foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 4)
        } else if product.effectiveExpiry != nil {
            Text(product.daysUntilExpiry == 0
                 ? L("Срок заканчивается сегодня, а время напоминания уже прошло.")
                 : L("Срок уже прошёл, напоминать не о чем."))
                .font(.app(size: 13))
                .foregroundStyle(Color.bloomMuted)
                .padding(.horizontal, 4)
        }
    }
}
