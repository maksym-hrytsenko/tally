import Foundation
import TallyCore

/// Where the database lives, the same rule for the app and the widget extension.
///
/// The host app (Pocket or standalone Tally) names its App Group in Info.plist under
/// `PocketAppGroup`, and so does its widget extension. The data goes to
/// `<App Group>/Modules/tally/`, the one place both processes can read. Without an
/// App Group (a host built without one) it falls back to the module's private storage
/// directory, and the widgets show a hint instead of data.
public enum StorageLocation {
    public static let moduleID = "tally"
    public static let appGroupInfoKey = "PocketAppGroup"

    public static var appGroupID: String? {
        (Bundle.main.object(forInfoDictionaryKey: appGroupInfoKey) as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// `<App Group container>/Modules/tally`, nil when there is no usable App Group.
    public static var sharedDirectory: URL? {
        guard let group = appGroupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else { return nil }
        return container.appendingPathComponent("Modules/\(moduleID)", isDirectory: true)
    }

    /// The directory for the database: shared when possible, else `fallback`.
    public static func dataDirectory(fallback: URL) -> URL {
        sharedDirectory ?? fallback
    }

    /// Opens the store used by the widgets and app intents (shared directory only).
    public static func openSharedStore() -> HabitStore? {
        guard let directory = sharedDirectory else { return nil }
        return try? HabitStore(directory: directory)
    }
}

/// Settings the widget extension needs, mirrored by the app into the database.
public struct SharedSettings: Equatable, Sendable {
    public var clock: DayClock
    public var language: AppLanguage
    /// `<scheme>://tally/<route>` links that open the host app (pockethub or tally).
    public var linkScheme: String

    public init(clock: DayClock = DayClock(), language: AppLanguage = .system, linkScheme: String = "pockethub") {
        self.clock = clock
        self.language = language
        self.linkScheme = linkScheme
    }

    public static func load(from store: HabitStore) -> SharedSettings {
        SharedSettings(
            clock: DayClock(weekStart: Int(store.meta("weekStart") ?? "") ?? 2, dayEndHour: Int(store.meta("dayEndHour") ?? "") ?? 0),
            language: AppLanguage(rawValue: store.meta("language") ?? "") ?? .system,
            linkScheme: store.meta("linkScheme") ?? "pockethub"
        )
    }

    public func save(to store: HabitStore) {
        try? store.setMeta("weekStart", String(clock.weekStart))
        try? store.setMeta("dayEndHour", String(clock.dayEndHour))
        try? store.setMeta("language", language.rawValue)
        try? store.setMeta("linkScheme", linkScheme)
    }

    /// Link into the app: `<scheme>://tally/habit/<id>` or `<scheme>://tally`.
    public func link(_ route: String = "") -> URL {
        URL(string: "\(linkScheme)://\(StorageLocation.moduleID)\(route.isEmpty ? "" : "/" + route)")!
    }
}

/// Daily automatic backups (`Backups/tally-YYYY-MM-DD.json`, the last 14 kept) and manual ones.
public struct BackupManager: Sendable {
    public static let keep = 14
    public let directory: URL

    public init(storageDirectory: URL) {
        directory = storageDirectory.appendingPathComponent("Backups", isDirectory: true)
    }

    public struct Item: Identifiable, Hashable, Sendable {
        public var url: URL
        public var date: Date
        public var size: Int
        public var id: URL { url }
    }

    public func list() -> [Item] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys)) ?? []
        return files.filter { $0.pathExtension == "json" }.map { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            return Item(url: url, date: values?.contentModificationDate ?? .distantPast, size: values?.fileSize ?? 0)
        }.sorted { $0.date > $1.date }
    }

    /// Writes a backup file; `name` defaults to today's automatic name.
    @discardableResult
    public func write(_ backup: Backup, name: String? = nil, day: Day) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name ?? "tally-\(day.key).json")
        try backup.encoded().write(to: url, options: .atomic)
        prune()
        return url
    }

    public func delete(_ item: Item) {
        try? FileManager.default.removeItem(at: item.url)
    }

    private func prune() {
        for item in list().dropFirst(Self.keep) {
            delete(item)
        }
    }
}
