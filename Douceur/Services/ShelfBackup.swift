import CoreData
import Foundation
import SQLite3
import SwiftData
import UIKit

/// Копия полки одной папкой: база, фото и короткая справка.
/// Работает с обычными папками, про iCloud не знает: так её проверяют тесты.
enum ShelfBackup {
    struct Info: Codable, Equatable, Identifiable {
        var date: Date
        /// Номер сборки, которая сделала копию. Копию из более новой сборки не восстанавливаем.
        var build: Int
        var products: Int
        var device: String
        /// Папка копии. Заполняется при чтении, в файл не пишется.
        var folder: URL?
        var id: String { (folder?.lastPathComponent ?? "") + "\(date.timeIntervalSince1970)" }

        enum CodingKeys: String, CodingKey { case date, build, products, device }
    }

    enum Failure: LocalizedError {
        case database, missing, newer, unavailable, slow, damaged

        var errorDescription: String? {
            switch self {
            case .database: L("Не получилось прочитать базу.")
            case .damaged: L("Эта копия повреждена, восстановить её не получится. Полка осталась прежней.")
            case .missing: L("Копия не найдена.")
            case .newer: L("Эта копия сделана в более новой версии Douceur. Обновите приложение и попробуйте снова.")
            case .unavailable: L("iCloud недоступен. Войдите в iCloud в Настройках iPhone и включите iCloud Drive для Douceur.")
            case .slow: L("Копия не успела загрузиться из iCloud. Проверьте интернет и попробуйте ещё раз.")
            }
        }
    }

    private static let storeName = "shelf.store"
    private static let infoName = "info.json"
    private static let blobsName = "blobs"
    private static let emptyMark = "no-store"
    private static var fm: FileManager { .default }

    /// Папка, где база держит крупные фото.
    static func blobsFolder(for store: URL) -> URL {
        let name = store.deletingPathExtension().lastPathComponent
        return store.deletingLastPathComponent().appendingPathComponent(".\(name)_SUPPORT/_EXTERNAL_DATA", isDirectory: true)
    }

    private static func staging(for store: URL) -> URL {
        store.deletingLastPathComponent().appendingPathComponent("restore-staging", isDirectory: true)
    }

    private static func undo(for store: URL) -> URL {
        store.deletingLastPathComponent().appendingPathComponent("before-restore", isDirectory: true)
    }

    // MARK: Сохранить

    /// Обновляет копию в `folder`. Фото копируются только новые, справка пишется последней.
    static func make(store: URL, to folder: URL, info: Info) throws {
        let blobs = folder.appendingPathComponent(blobsName, isDirectory: true)
        try fm.createDirectory(at: blobs, withIntermediateDirectories: true)

        // 1. Целый снимок базы во временный файл: приложение при этом продолжает работать.
        let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".store")
        defer { try? fm.removeItem(at: temp) }
        try copyDatabase(from: store, to: temp)

        // 2. Фото, которых в копии ещё нет.
        let source = blobsFolder(for: store)
        let current = Set((try? fm.contentsOfDirectory(atPath: source.path)) ?? [])
        let saved = Set((try? fm.contentsOfDirectory(atPath: blobs.path)) ?? [])
        for name in current.subtracting(saved) {
            try fm.copyItem(at: source.appendingPathComponent(name), to: blobs.appendingPathComponent(name))
        }

        // 3. База на место, потом убираем фото удалённых средств.
        let target = folder.appendingPathComponent(storeName)
        if fm.fileExists(atPath: target.path) {
            _ = try fm.replaceItemAt(target, withItemAt: temp)
        } else {
            try fm.moveItem(at: temp, to: target)
        }
        for name in saved.subtracting(current) { try? fm.removeItem(at: blobs.appendingPathComponent(name)) }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(info).write(to: folder.appendingPathComponent(infoName), options: .atomic)
    }

    static func readInfo(_ folder: URL) -> Info? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(infoName)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard var info = try? decoder.decode(Info.self, from: data) else { return nil }
        info.folder = folder
        return info
    }

    /// Снимок базы средствами SQLite: получается целый файл, даже если база сейчас открыта.
    static func copyDatabase(from: URL, to: URL) throws {
        var source: OpaquePointer?
        var target: OpaquePointer?
        defer { sqlite3_close(source); sqlite3_close(target) }
        guard sqlite3_open_v2(from.path, &source, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK,
              sqlite3_open_v2(to.path, &target, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK,
              let backup = sqlite3_backup_init(target, "main", source, "main") else { throw Failure.database }
        sqlite3_busy_timeout(source, 3000)
        let step = sqlite3_backup_step(backup, -1)
        let finish = sqlite3_backup_finish(backup)
        guard step == SQLITE_DONE, finish == SQLITE_OK else { throw Failure.database }
    }

    /// Копия целая: база проходит проверку SQLite, в ней есть таблица средств и их не меньше, чем записано в описании.
    static func verify(_ database: URL, expectedProducts: Int) throws {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        // Открываем на запись: базу в режиме WAL только для чтения SQLite может не открыть. Файл – наша рабочая копия.
        guard sqlite3_open_v2(database.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { throw Failure.damaged }
        func firstValue(_ sql: String) -> String? {
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK,
                  sqlite3_step(statement) == SQLITE_ROW, let text = sqlite3_column_text(statement, 0) else { return nil }
            return String(cString: text)
        }
        guard firstValue("PRAGMA integrity_check") == "ok",
              let count = firstValue("SELECT count(*) FROM ZPRODUCT").flatMap({ Int($0) }),
              count >= expectedProducts else { throw Failure.damaged }
    }

    // MARK: Восстановить

    /// Шаг 1: складывает копию рядом с базой. Нынешняя полка пока не тронута.
    static func stage(from folder: URL, near store: URL, currentBuild: Int) throws {
        guard let info = readInfo(folder), fm.fileExists(atPath: folder.appendingPathComponent(storeName).path) else {
            throw Failure.missing
        }
        guard info.build <= currentBuild else { throw Failure.newer }
        let staging = staging(for: store)
        try? fm.removeItem(at: staging)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            try fm.copyItem(at: folder.appendingPathComponent(storeName), to: staging.appendingPathComponent(storeName))
            let blobs = folder.appendingPathComponent(blobsName)
            if fm.fileExists(atPath: blobs.path) {
                try fm.copyItem(at: blobs, to: staging.appendingPathComponent(blobsName))
            }
            // Пустой или обрезанный файл SQLite открывает без ошибки: проверяем копию до того, как трогать полку.
            try verify(staging.appendingPathComponent(storeName), expectedProducts: info.products)
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }

    /// Шаг 2: меняет базу на подготовленную копию. Прежняя полка откладывается на случай отката.
    /// Файлы открытой базы не переносятся: содержимое заменяется средствами самой базы.
    /// Возвращает false, если подготовленной копии нет.
    @discardableResult
    static func applyStaged(store: URL) throws -> Bool {
        let staging = staging(for: store)
        let staged = staging.appendingPathComponent(storeName)
        guard fm.fileExists(atPath: staged.path) else { return false }
        let undo = undo(for: store)
        try? fm.removeItem(at: undo)
        try fm.createDirectory(at: undo, withIntermediateDirectories: true)

        // 1. Целый снимок нынешней базы. Пока его нет, откатывать нечего и полка не тронута.
        if fm.fileExists(atPath: store.path) {
            let temp = undo.appendingPathComponent(storeName + ".part")
            try copyDatabase(from: store, to: temp)
            try fm.moveItem(at: temp, to: undo.appendingPathComponent(storeName))
        } else {
            try Data().write(to: undo.appendingPathComponent(emptyMark))
        }
        // 2. Фото прежней полки.
        let blobs = blobsFolder(for: store)
        if fm.fileExists(atPath: blobs.path) { try fm.moveItem(at: blobs, to: undo.appendingPathComponent(blobsName)) }

        // 3. Новая база и её фото.
        try replaceDatabase(at: store, with: staged)
        try? fm.removeItem(at: blobs)
        let stagedBlobs = staging.appendingPathComponent(blobsName)
        if fm.fileExists(atPath: stagedBlobs.path) {
            try fm.createDirectory(at: blobs.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.moveItem(at: stagedBlobs, to: blobs)
        }
        try? fm.removeItem(at: staging)
        return true
    }

    /// Восстановление удалось: отложенная прежняя полка больше не нужна.
    static func confirm(store: URL) {
        try? fm.removeItem(at: undo(for: store))
        try? fm.removeItem(at: staging(for: store))
    }

    /// Есть отложенная полка: восстановление началось и не было подтверждено.
    static func hasUnfinishedRestore(store: URL) -> Bool {
        fm.fileExists(atPath: undo(for: store).path)
    }

    /// Возвращает полку, отложенную при восстановлении.
    static func rollback(store: URL) {
        let undo = undo(for: store)
        defer {
            try? fm.removeItem(at: undo)
            try? fm.removeItem(at: staging(for: store))
        }
        let saved = undo.appendingPathComponent(storeName)
        let wasEmpty = fm.fileExists(atPath: undo.appendingPathComponent(emptyMark).path)
        // Снимка нет: до замены базы дело не дошло, полка на месте.
        guard fm.fileExists(atPath: saved.path) || wasEmpty else { return }
        if wasEmpty {
            for suffix in ["", "-wal", "-shm"] { try? fm.removeItem(at: URL(fileURLWithPath: store.path + suffix)) }
        } else {
            guard (try? replaceDatabase(at: store, with: saved)) != nil else { return }
        }
        let blobs = blobsFolder(for: store)
        try? fm.removeItem(at: blobs)
        let savedBlobs = undo.appendingPathComponent(blobsName)
        if fm.fileExists(atPath: savedBlobs.path) {
            try? fm.createDirectory(at: blobs.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fm.moveItem(at: savedBlobs, to: blobs)
        }
    }

    /// Заменяет содержимое базы другим файлом под её же блокировками: так можно и при открытой базе.
    private static func replaceDatabase(at store: URL, with source: URL) throws {
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: NSManagedObjectModel())
        try coordinator.replacePersistentStore(at: store, destinationOptions: nil,
                                               withPersistentStoreFrom: source, sourceOptions: nil,
                                               type: .sqlite)
    }
}

// MARK: - База приложения

/// Держит базу приложения и умеет заменить её копией без перезапуска.
@MainActor
final class ShelfStore: ObservableObject {
    static let shared = ShelfStore()

    @Published private(set) var container: ModelContainer
    /// Растёт после восстановления: приложение заново показывает заставку и читает новую базу.
    @Published private(set) var generation = 0
    let inMemory: Bool
    /// Когда полку вернули из копии. Минуту после этого Спун на главной говорит «Полка вернулась!».
    private(set) var restoredAt: Date?
    var justRestored: Bool {
        if ProcessInfo.processInfo.arguments.contains("-just-restored") { return true }
        return restoredAt.map { Date.now.timeIntervalSince($0) < 60 } ?? false
    }

    /// База лежит в папке приложения, как во всех прежних сборках, и сама в iCloud не синхронизируется.
    /// Без этих двух настроек SwiftData, увидев общую папку и контейнер iCloud, переносит базу и включает CloudKit.
    private static func configuration(inMemory: Bool) -> ModelConfiguration {
        ModelConfiguration(isStoredInMemoryOnly: inMemory, groupContainer: .none, cloudKitDatabase: .none)
    }

    static var storeURL: URL { configuration(inMemory: false).url }
    static var build: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }

    private init() {
        // UI-тесты запускаются с чистым хранилищем при каждом запуске.
        inMemory = ProcessInfo.processInfo.arguments.contains("-ui-testing")
        // Восстановление оборвалось на полпути (приложение закрыли): возвращаем прежнюю полку.
        if !inMemory, ShelfBackup.hasUnfinishedRestore(store: Self.storeURL) {
            ShelfBackup.rollback(store: Self.storeURL)
        }
        do {
            container = try Self.open(inMemory: inMemory)
        } catch {
            fatalError("Не удалось создать хранилище: \(error)")
        }
    }

    private static func open(inMemory: Bool) throws -> ModelContainer {
        try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self,
                 CustomBadge.self, ProductMetric.self,
                 CustomSection.self, CustomCategory.self, ProductCollection.self,
            configurations: configuration(inMemory: inMemory)
        )
    }

    /// Заменяет полку копией из папки. Если копия не открылась, возвращает прежнюю полку и бросает ошибку.
    func restore(from folder: URL) throws {
        guard !inMemory else { return }
        let store = Self.storeURL
        try ShelfBackup.stage(from: folder, near: store, currentBuild: Self.build)
        // Прежняя база больше ничего не пишет: всё сохранено, дальше её заменит новая.
        try? container.mainContext.save()
        container.mainContext.autosaveEnabled = false
        NotificationDelegate.container = nil
        var failure: Error?
        do {
            try ShelfBackup.applyStaged(store: store)
            container = try Self.open(inMemory: false)
            ShelfBackup.confirm(store: store)
            restoredAt = .now
        } catch {
            failure = error
            ShelfBackup.rollback(store: store)
            if let reopened = try? Self.open(inMemory: false) { container = reopened }
        }
        NotificationDelegate.container = container
        generation += 1
        if let failure { throw failure }
    }
}

// MARK: - iCloud

/// Копия полки в iCloud пользователя. У каждого устройства своя папка, чтобы копии не мешали друг другу.
enum CloudBackup {
    static let containerID = "iCloud.com.douceur.app"
    private static let lastKey = "cloudBackup.lastDate"
    private static let deviceKey = "cloudBackup.deviceID"

    static var lastDate: Date? { UserDefaults.standard.object(forKey: lastKey) as? Date }

    private static var deviceID: String {
        if let id = UserDefaults.standard.string(forKey: deviceKey) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: deviceKey)
        return id
    }

    /// Папка копий в iCloud. nil: в iCloud не вошли или он выключен для Douceur.
    private static func root() async -> URL? {
        await Task.detached(priority: .utility) {
            FileManager.default.url(forUbiquityContainerIdentifier: containerID)?
                .appendingPathComponent("Backups", isDirectory: true)
        }.value
    }

    static func isAvailable() async -> Bool { await root() != nil }

    /// Сохраняет копию сейчас.
    @MainActor
    static func save(context: ModelContext) async throws -> ShelfBackup.Info {
        guard let root = await root() else { throw ShelfBackup.Failure.unavailable }
        try? context.save()
        // Считаем как в профиле: только то, что стоит на полке, без архива.
        let count = ((try? context.fetch(FetchDescriptor<Product>())) ?? []).filter(\.isOnShelf).count
        let info = ShelfBackup.Info(date: .now, build: ShelfStore.build, products: count, device: UIDevice.current.name)
        let store = ShelfStore.storeURL
        let folder = root.appendingPathComponent(deviceID, isDirectory: true)
        let work = BackgroundWork(name: "cloud-backup")
        defer { work.end() }
        try await Task.detached(priority: .utility) {
            try ShelfBackup.make(store: store, to: folder, info: info)
        }.value
        UserDefaults.standard.set(info.date, forKey: lastKey)
        return info
    }

    /// Раз в сутки, когда приложение сворачивают. Пустую полку не сохраняем, чтобы не затереть копию.
    @MainActor
    static func saveIfDue(context: ModelContext) async {
        guard !ShelfStore.shared.inMemory else { return }
        if let last = lastDate, Date.now.timeIntervalSince(last) < 20 * 3600 { return }
        guard ((try? context.fetchCount(FetchDescriptor<Product>())) ?? 0) > 0 else { return }
        _ = try? await save(context: context)
    }

    /// Ждёт, пока файл загрузится из iCloud. false: не успел к сроку (нет сети).
    private static func downloaded(_ file: URL, by deadline: Date) async -> Bool {
        try? FileManager.default.startDownloadingUbiquitousItem(at: file)
        while true {
            var fresh = file
            fresh.removeAllCachedResourceValues()
            let status = (try? fresh.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
            // nil: файл не из iCloud (обычная папка), ждать нечего.
            if status == nil || status == .current { return true }
            if Date.now > deadline || Task.isCancelled { return false }
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    /// Копии со всех устройств, новые первыми.
    static func list() async -> [ShelfBackup.Info] {
        guard let root = await root() else { return [] }
        return await Task.detached(priority: .utility) {
            let fm = FileManager.default
            try? fm.startDownloadingUbiquitousItem(at: root)
            let folders = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            let deadline = Date.now.addingTimeInterval(15)
            var found: [ShelfBackup.Info] = []
            for folder in folders {
                guard await downloaded(folder.appendingPathComponent("info.json"), by: deadline),
                      let info = ShelfBackup.readInfo(folder) else { continue }
                found.append(info)
            }
            return found.sorted { $0.date > $1.date }
        }.value
    }

    /// Дожидается загрузки копии из iCloud и заменяет ею полку.
    @MainActor
    static func restore(_ info: ShelfBackup.Info) async throws {
        guard let folder = info.folder else { throw ShelfBackup.Failure.missing }
        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            let files = (fm.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey])?.allObjects as? [URL]) ?? []
            let plain = files.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true }
            for file in plain { try? fm.startDownloadingUbiquitousItem(at: file) }
            // Без сети не ждём вечно: через три минуты говорим, что копия не загрузилась.
            let deadline = Date.now.addingTimeInterval(180)
            for file in plain {
                guard await downloaded(file, by: deadline) else { throw ShelfBackup.Failure.slow }
            }
        }.value
        try Task.checkCancellation()
        try ShelfStore.shared.restore(from: folder)
    }
}
