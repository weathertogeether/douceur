import SwiftData
import SwiftUI

/// Профиль → «Копия в iCloud»: сохранить полку и восстановить её на новом телефоне.
struct BackupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var products: [Product]

    @State private var available: Bool?
    @State private var copies: [ShelfBackup.Info] = []
    @State private var busy = false
    @State private var message: String?
    @State private var asking: ShelfBackup.Info?

    /// Только для снимков: `-backup-demo` показывает экран с примером копий без iCloud.
    private let demo = ProcessInfo.processInfo.arguments.contains("-backup-demo")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BloomSheetHeader(title: L("Копия в iCloud")) { dismiss() }

                    Text(L("Полка с фото и оценками сохраняется в вашем iCloud. Копия пригодится, если вы смените телефон или удалите приложение."))
                        .font(.app(size: 15))
                        .foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)

                    if available == false {
                        card {
                            Text(L("iCloud недоступен"))
                                .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            Text(L("Войдите в iCloud в Настройках iPhone и включите iCloud Drive для Douceur."))
                                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        card {
                            Text(lastText)
                                .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(L("Douceur обновляет копию сам, раз в день."))
                                .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                            Button { save() } label: {
                                Text(busy ? L("Сохраняем…") : L("Сохранить сейчас"))
                            }
                            .buttonStyle(BloomPrimaryButtonStyle())
                            .disabled(busy || available == nil || products.isEmpty)
                            .padding(.top, 6)
                        }

                        if !copies.isEmpty {
                            Text(L("Восстановить"))
                                .font(.app(size: 17, weight: .semibold))
                                .foregroundStyle(Color.bloomInk)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.top, 24)
                            VStack(spacing: 0) {
                                ForEach(Array(copies.enumerated()), id: \.element.id) { index, copy in
                                    if index > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                                    Button { asking = copy } label: { row(copy) }
                                        .buttonStyle(.plain)
                                        .disabled(busy)
                                }
                            }
                            .padding(.horizontal, 16)
                            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.top, 10)
                        }
                    }

                    if let message {
                        Text(message)
                            .font(.app(size: 15))
                            .foregroundStyle(Color.bloomInk)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 16)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
            .background(Color.bloomCanvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
        .task { await reload() }
        .confirmationDialog(askTitle, isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            titleVisibility: .visible) {
            Button(L("Заменить полку копией"), role: .destructive) { if let asking { restore(asking) } }
            Button(L("Отмена"), role: .cancel) {}
        } message: {
            Text(L("Сейчас на полке: \(BloomFormat.products(products.filter(\.isOnShelf).count)). Всё, что добавлено после копии, пропадёт."))
        }
    }

    private var lastText: String {
        if let own = copies.first(where: { copy in CloudBackup.lastDate.map { abs($0.timeIntervalSince(copy.date)) < 2 } ?? false }) ?? (demo ? copies.first : nil) {
            return L("Последняя копия: \(BloomFormat.dateTime(own.date)), \(BloomFormat.products(own.products))")
        }
        if let date = CloudBackup.lastDate { return L("Последняя копия: \(BloomFormat.dateTime(date))") }
        return L("Копии с этого телефона пока нет")
    }

    private var askTitle: String {
        guard let asking else { return "" }
        return L("Восстановить копию от \(BloomFormat.dateTime(asking.date))? В ней \(BloomFormat.products(asking.products)).")
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.top, 20)
    }

    private func row(_ copy: ShelfBackup.Info) -> some View {
        HStack(spacing: 12) {
            SoftIcon(systemName: "icloud", tint: .aqua, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(BloomFormat.dateTime(copy.date))
                    .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Text("\(BloomFormat.products(copy.products)) · \(copy.device)")
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").accessibilityHidden(true)
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(L("Восстановить эту копию"))
    }

    private func reload() async {
        if demo {
            available = true
            let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: -$0, to: .now) ?? .now }
            copies = [.init(date: day(0), build: 33, products: products.count, device: "iPhone"),
                      .init(date: day(9), build: 32, products: 38, device: "iPad")]
            return
        }
        available = await CloudBackup.isAvailable()
        copies = await CloudBackup.list()
    }

    private func save() {
        busy = true
        message = nil
        Task {
            do {
                _ = try await CloudBackup.save(context: modelContext)
                message = L("Копия сохранена. В iCloud она загрузится, когда телефон будет в сети.")
            } catch {
                message = L("Не получилось сохранить копию. \(error.localizedDescription)")
            }
            await reload()
            busy = false
        }
    }

    private func restore(_ copy: ShelfBackup.Info) {
        busy = true
        message = L("Загружаем копию из iCloud…")
        Task {
            do {
                try await CloudBackup.restore(copy)
                // Приложение уже показывает заставку с восстановленной полкой, этот лист закрылся вместе с экраном.
            } catch {
                message = L("Не получилось восстановить копию, полка осталась прежней. \(error.localizedDescription)")
                busy = false
            }
        }
    }
}
