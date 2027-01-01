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
        case database, missing, newer

        var errorDescription: String? {
            switch self {
            case .database: "Не получилось прочитать базу."
            case .missing: "Копия не найдена или ещё не загрузилась из iCloud."
            case .newer: "Эта копия сделана в более новой версии Douceur. Обновите приложение и попробуйте снова."
            }
        }
    }

    private static let storeName = "shelf.store"
    private static let infoName = "info.json"
    private static let blobsName = "blobs"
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
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }

    /// Шаг 2: меняет базу на подготовленную копию. Прежняя полка откладывается на случай отката.
    /// Возвращает false, если подготовленной копии нет.
    @discardableResult
    static func applyStaged(store: URL) throws -> Bool {
        let staging = staging(for: store)
        let staged = staging.appendingPathComponent(storeName)
        guard fm.fileExists(atPath: staged.path) else { return false }
        let undo = undo(for: store)
        try? fm.removeItem(at: undo)
        try fm.createDirectory(at: undo, withIntermediateDirectories: true)

        for suffix in ["", "-wal", "-shm"] {
            let file = URL(fileURLWithPath: store.path + suffix)
            if fm.fileExists(atPath: file.path) {
                try fm.moveItem(at: file, to: undo.appendingPathComponent(storeName + suffix))
            }
        }
        let blobs = blobsFolder(for: store)
        if fm.fileExists(atPath: blobs.path) { try fm.moveItem(at: blobs, to: undo.appendingPathComponent(blobsName)) }

        try fm.moveItem(at: staged, to: store)
        let stagedBlobs = staging.appendingPathComponent(blobsName)
        if fm.fileExists(atPath: stagedBlobs.path) {
            try fm.createDirectory(at: blobs.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.moveItem(at: stagedBlobs, to: blobs)
        }
        try? fm.removeItem(at: staging)
        return true
    }

    /// Возвращает полку, отложенную при восстановлении.
    static func rollback(store: URL) {
        let undo = undo(for: store)
        guard fm.fileExists(atPath: undo.appendingPathComponent(storeName).path) else { return }
        let blobs = blobsFolder(for: store)
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(fileURLWithPath: store.path + suffix)
            try? fm.removeItem(at: file)
            try? fm.moveItem(at: undo.appendingPathComponent(storeName + suffix), to: file)
        }
        try? fm.removeItem(at: blobs)
        try? fm.moveItem(at: undo.appendingPathComponent(blobsName), to: blobs)
        try? fm.removeItem(at: undo)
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

    static var storeURL: URL { ModelConfiguration(isStoredInMemoryOnly: false).url }
    static var build: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }

    private init() {
        // UI-тесты запускаются с чистым хранилищем при каждом запуске.
        inMemory = ProcessInfo.processInfo.arguments.contains("-ui-testing")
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
            configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
        )
    }

    /// Заменяет полку копией из папки. Если копия не открылась, возвращает прежнюю полку и бросает ошибку.
    func restore(from folder: URL) throws {
        guard !inMemory else { return }
        let store = Self.storeURL
        try ShelfBackup.stage(from: folder, near: store, currentBuild: Self.build)
        try? container.mainContext.save()
        NotificationDelegate.container = nil
        var failure: Error?
        do {
            try ShelfBackup.applyStaged(store: store)
            container = try Self.open(inMemory: false)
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
        guard let root = await root() else { throw ShelfBackup.Failure.missing }
        try? context.save()
        let count = (try? context.fetchCount(FetchDescriptor<Product>())) ?? 0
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

    /// Копии со всех устройств, новые первыми.
    static func list() async -> [ShelfBackup.Info] {
        guard let root = await root() else { return [] }
        return await Task.detached(priority: .utility) {
            let fm = FileManager.default
            try? fm.startDownloadingUbiquitousItem(at: root)
            let folders = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            return folders.compactMap { folder -> ShelfBackup.Info? in
                let file = folder.appendingPathComponent("info.json")
                try? fm.startDownloadingUbiquitousItem(at: file)
                var info: ShelfBackup.Info?
                NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: nil) { _ in
                    info = ShelfBackup.readInfo(folder)
                }
                return info
            }
            .sorted { $0.date > $1.date }
        }.value
    }

    /// Дожидается загрузки копии из iCloud и заменяет ею полку.
    @MainActor
    static func restore(_ info: ShelfBackup.Info) async throws {
        guard let folder = info.folder else { throw ShelfBackup.Failure.missing }
        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            let files = (fm.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey])?.allObjects as? [URL]) ?? []
            for file in files {
                if (try? file.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true { continue }
                try? fm.startDownloadingUbiquitousItem(at: file)
                var coordination: NSError?
                // Чтение через координатор ждёт, пока файл загрузится из iCloud.
                NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &coordination) { _ in }
                if let coordination { throw coordination }
            }
        }.value
        try ShelfStore.shared.restore(from: folder)
    }
}
