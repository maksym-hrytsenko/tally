import Foundation
import TallyCore

/// All Tally data in one SQLite file (`tally.sqlite`): habits and groups as JSON rows,
/// entries as plain columns, and `meta` for the settings the widgets need.
/// Shared by the app and the widget extension (see `StorageLocation`).
public final class HabitStore: @unchecked Sendable {
    public static let fileName = "tally.sqlite"
    static let schemaVersion = 1

    public let url: URL
    private let db: SQLiteDatabase
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public init(directory: URL) throws {
        url = directory.appendingPathComponent(Self.fileName)
        db = try SQLiteDatabase(url: url)
        try migrate()
    }

    private func migrate() throws {
        try db.execute("""
        CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS habits (id TEXT PRIMARY KEY, json TEXT NOT NULL, sort INTEGER NOT NULL DEFAULT 0, archived INTEGER NOT NULL DEFAULT 0);
        CREATE TABLE IF NOT EXISTS groups (id TEXT PRIMARY KEY, json TEXT NOT NULL, sort INTEGER NOT NULL DEFAULT 0);
        CREATE TABLE IF NOT EXISTS entries (
            habit_id TEXT NOT NULL, day TEXT NOT NULL, value REAL NOT NULL DEFAULT 0,
            skipped INTEGER NOT NULL DEFAULT 0, note TEXT NOT NULL DEFAULT '', updated REAL NOT NULL,
            PRIMARY KEY (habit_id, day));
        CREATE INDEX IF NOT EXISTS entries_day ON entries(day);
        """)
        if meta("schema") == nil {
            try setMeta("schema", String(Self.schemaVersion))
        }
    }

    // MARK: - Meta

    public func meta(_ key: String) -> String? {
        (try? db.query("SELECT value FROM meta WHERE key = ?", [key]))?.first?.first ?? nil
    }

    public func setMeta(_ key: String, _ value: String) throws {
        try db.query("INSERT INTO meta(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value", [key, value])
    }

    /// Bumped on every change, so other processes can tell their copy is stale.
    public var revision: Int { Int(meta("revision") ?? "0") ?? 0 }

    private func touch() {
        try? setMeta("revision", String(revision + 1))
    }

    // MARK: - Habits

    public func habits() throws -> [Habit] {
        try db.query("SELECT json FROM habits ORDER BY sort, rowid").compactMap { row in
            row[0].flatMap { $0.data(using: .utf8) }.flatMap { try? decoder.decode(Habit.self, from: $0) }
        }
    }

    public func habit(_ id: UUID) throws -> Habit? {
        try db.query("SELECT json FROM habits WHERE id = ?", [id.uuidString]).first?[0]
            .flatMap { $0.data(using: .utf8) }
            .flatMap { try? decoder.decode(Habit.self, from: $0) }
    }

    public func save(_ habit: Habit) throws {
        try db.query("""
        INSERT INTO habits(id, json, sort, archived) VALUES(?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET json = excluded.json, sort = excluded.sort, archived = excluded.archived
        """, [habit.id.uuidString, try json(habit), habit.sortOrder, habit.archived ? 1 : 0])
        touch()
    }

    /// Saves the new order (`sortOrder` = index).
    public func reorder(_ ids: [UUID]) throws {
        var all = Dictionary(uniqueKeysWithValues: try habits().map { ($0.id, $0) })
        try db.transaction { run in
            for (index, id) in ids.enumerated() {
                guard var habit = all[id] else { continue }
                habit.sortOrder = index
                all[id] = habit
                try run("UPDATE habits SET json = ?, sort = ? WHERE id = ?", [try json(habit), index, id.uuidString])
            }
        }
        touch()
    }

    /// Deletes the habit and its history for good (archiving is the default in the app).
    public func deleteHabit(_ id: UUID) throws {
        try db.transaction { run in
            try run("DELETE FROM entries WHERE habit_id = ?", [id.uuidString])
            try run("DELETE FROM habits WHERE id = ?", [id.uuidString])
        }
        touch()
    }

    // MARK: - Groups

    public func groups() throws -> [HabitGroup] {
        try db.query("SELECT json FROM groups ORDER BY sort, rowid").compactMap { row in
            row[0].flatMap { $0.data(using: .utf8) }.flatMap { try? decoder.decode(HabitGroup.self, from: $0) }
        }
    }

    public func save(_ group: HabitGroup) throws {
        try db.query("""
        INSERT INTO groups(id, json, sort) VALUES(?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET json = excluded.json, sort = excluded.sort
        """, [group.id.uuidString, try json(group), group.sortOrder])
        touch()
    }

    /// Deletes the group; its habits stay, without a group.
    public func deleteGroup(_ id: UUID) throws {
        for var habit in try habits() where habit.groupID == id {
            habit.groupID = nil
            try save(habit)
        }
        try db.query("DELETE FROM groups WHERE id = ?", [id.uuidString])
        touch()
    }

    // MARK: - Entries

    public func entries(habitID: UUID? = nil, from: Day? = nil, to: Day? = nil) throws -> [Entry] {
        var clauses: [String] = []
        var parameters: [Any?] = []
        if let habitID { clauses.append("habit_id = ?"); parameters.append(habitID.uuidString) }
        if let from { clauses.append("day >= ?"); parameters.append(from.key) }
        if let to { clauses.append("day <= ?"); parameters.append(to.key) }
        let filter = clauses.isEmpty ? "" : " WHERE " + clauses.joined(separator: " AND ")
        return try db.query("SELECT habit_id, day, value, skipped, note, updated FROM entries\(filter) ORDER BY day", parameters)
            .compactMap(Self.entry)
    }

    /// Entries grouped per habit and day, the shape `HabitRules` works with.
    public func entryMaps(from: Day? = nil, to: Day? = nil) throws -> [UUID: EntryMap] {
        var maps: [UUID: EntryMap] = [:]
        for entry in try entries(from: from, to: to) {
            maps[entry.habitID, default: [:]][entry.day] = entry
        }
        return maps
    }

    public func entry(habitID: UUID, day: Day) throws -> Entry? {
        try db.query("SELECT habit_id, day, value, skipped, note, updated FROM entries WHERE habit_id = ? AND day = ?",
                     [habitID.uuidString, day.key]).compactMap(Self.entry).first
    }

    /// Writes the entry, or removes the row when it holds nothing.
    public func save(_ entry: Entry) throws {
        if entry.isEmpty {
            try db.query("DELETE FROM entries WHERE habit_id = ? AND day = ?", [entry.habitID.uuidString, entry.day.key])
        } else {
            try db.query("""
            INSERT INTO entries(habit_id, day, value, skipped, note, updated) VALUES(?, ?, ?, ?, ?, ?)
            ON CONFLICT(habit_id, day) DO UPDATE SET value = excluded.value, skipped = excluded.skipped,
                note = excluded.note, updated = excluded.updated
            """, [entry.habitID.uuidString, entry.day.key, entry.value, entry.skipped ? 1 : 0, entry.note,
                  entry.updatedAt.timeIntervalSince1970])
        }
        touch()
    }

    private static func entry(_ row: [String?]) -> Entry? {
        guard row.count == 6, let id = row[0].flatMap(UUID.init(uuidString:)), let day = row[1].flatMap(Day.init(key:)) else { return nil }
        return Entry(habitID: id, day: day, value: Double(row[2] ?? "0") ?? 0, skipped: row[3] == "1",
                     note: row[4] ?? "", updatedAt: Date(timeIntervalSince1970: Double(row[5] ?? "0") ?? 0))
    }

    // MARK: - Backup

    public func backup(settings: [String: String] = [:]) throws -> Backup {
        Backup(habits: try habits(), groups: try groups(), entries: try entries(), settings: settings)
    }

    /// Replaces all data with the backup's content.
    public func restore(_ backup: Backup) throws {
        try db.transaction { run in
            try run("DELETE FROM entries", [])
            try run("DELETE FROM habits", [])
            try run("DELETE FROM groups", [])
            for habit in backup.habits {
                try run("INSERT INTO habits(id, json, sort, archived) VALUES(?, ?, ?, ?)",
                        [habit.id.uuidString, try json(habit), habit.sortOrder, habit.archived ? 1 : 0])
            }
            for group in backup.groups {
                try run("INSERT INTO groups(id, json, sort) VALUES(?, ?, ?)", [group.id.uuidString, try json(group), group.sortOrder])
            }
            for entry in backup.entries where !entry.isEmpty {
                try run("INSERT OR REPLACE INTO entries(habit_id, day, value, skipped, note, updated) VALUES(?, ?, ?, ?, ?, ?)",
                        [entry.habitID.uuidString, entry.day.key, entry.value, entry.skipped ? 1 : 0, entry.note,
                         entry.updatedAt.timeIntervalSince1970])
            }
        }
        touch()
    }

    /// Adds CSV rows: habits are matched by name (case-insensitive) and created when
    /// missing; the row's entry replaces the stored one. Returns (rows, new habits).
    @discardableResult
    public func importCSV(_ rows: [CSVRow], startDay: Day? = nil) throws -> (entries: Int, habits: Int) {
        var byName = Dictionary(try habits().map { ($0.name.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        var created = 0
        var order = (try habits().map(\.sortOrder).max() ?? -1) + 1
        for row in rows where byName[row.habit.lowercased()] == nil {
            let values = rows.filter { $0.habit.lowercased() == row.habit.lowercased() }
            let kind: HabitKind = row.kind == .check && values.contains(where: { $0.value > 1 }) ? .count : row.kind
            let first = values.map(\.day).min() ?? row.day
            let habit = Habit(name: row.habit, icon: "📌", color: Palette.colors[created % Palette.colors.count],
                              kind: kind, target: kind == .check ? 1 : max(values.map(\.value).max() ?? 1, 1),
                              unit: kind == .count ? row.unit : "", step: kind == .duration ? 300 : 1,
                              startDay: startDay.map { min($0, first) } ?? first, sortOrder: order)
            try save(habit)
            byName[row.habit.lowercased()] = habit
            created += 1
            order += 1
        }
        try db.transaction { run in
            for row in rows {
                guard let habit = byName[row.habit.lowercased()] else { continue }
                try run("INSERT OR REPLACE INTO entries(habit_id, day, value, skipped, note, updated) VALUES(?, ?, ?, ?, ?, ?)",
                        [habit.id.uuidString, row.day.key, row.value, row.skipped ? 1 : 0, row.note, Date().timeIntervalSince1970])
            }
        }
        touch()
        return (rows.count, created)
    }

    private func json<T: Encodable>(_ value: T) throws -> String {
        String(decoding: try encoder.encode(value), as: UTF8.self)
    }
}
