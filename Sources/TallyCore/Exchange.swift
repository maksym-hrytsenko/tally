import Foundation

/// Full copy of the data: the export file and the automatic backups (`.json`).
public struct Backup: Codable, Equatable, Sendable {
    public static let formatName = "tally-backup"
    public static let currentVersion = 1

    public var format: String
    public var version: Int
    public var exportedAt: Date
    public var habits: [Habit]
    public var groups: [HabitGroup]
    public var entries: [Entry]
    /// App settings as strings (`weekStart`, `dayEndHour`, `theme`, `language`, …).
    public var settings: [String: String]

    public init(habits: [Habit], groups: [HabitGroup], entries: [Entry], settings: [String: String] = [:], exportedAt: Date = Date()) {
        self.format = Self.formatName
        self.version = Self.currentVersion
        self.exportedAt = exportedAt
        self.habits = habits
        self.groups = groups
        self.entries = entries
        self.settings = settings
    }

    public enum Failure: Error, Equatable {
        case notABackup
        case newerVersion(Int)
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        struct Header: Decodable { var format: String?; var version: Int? }
        let header = try? decoder.decode(Header.self, from: data)
        guard header?.format == formatName else { throw Failure.notABackup }
        if let version = header?.version, version > currentVersion { throw Failure.newerVersion(version) }
        return try decoder.decode(Backup.self, from: data)
    }
}

/// One line of the CSV export: one habit on one day.
public struct CSVRow: Equatable, Sendable {
    public var day: Day
    public var habit: String
    public var kind: HabitKind
    public var value: Double
    public var unit: String
    public var skipped: Bool
    public var note: String

    public init(day: Day, habit: String, kind: HabitKind, value: Double, unit: String = "", skipped: Bool = false, note: String = "") {
        self.day = day
        self.habit = habit
        self.kind = kind
        self.value = value
        self.unit = unit
        self.skipped = skipped
        self.note = note
    }
}

/// CSV for spreadsheets: `date,habit,kind,value,unit,skipped,note` (RFC 4180 quoting,
/// dot as decimal separator, durations in seconds).
public enum CSVExchange {
    public static let header = ["date", "habit", "kind", "value", "unit", "skipped", "note"]

    public enum Failure: Error, Equatable {
        case missingColumns([String])
        case badLine(Int)
    }

    public static func export(habits: [Habit], entries: [Entry]) -> String {
        let byID = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
        let rows = entries
            .compactMap { entry -> CSVRow? in
                guard let habit = byID[entry.habitID], !entry.isEmpty else { return nil }
                return CSVRow(day: entry.day, habit: habit.name, kind: habit.kind, value: entry.value,
                              unit: habit.kind == .duration ? "s" : habit.unit, skipped: entry.skipped, note: entry.note)
            }
            .sorted { ($0.day, $0.habit) < ($1.day, $1.habit) }
        var lines = [header.joined(separator: ",")]
        for row in rows {
            lines.append([row.day.key, row.habit, row.kind.rawValue, plain(row.value), row.unit,
                          row.skipped ? "1" : "0", row.note].map(quote).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func parse(_ text: String) throws -> [CSVRow] {
        let table = records(text)
        guard let head = table.first?.map({ $0.trimmingCharacters(in: .whitespaces).lowercased() }) else { return [] }
        let required = ["date", "habit", "value"]
        let missing = required.filter { !head.contains($0) }
        guard missing.isEmpty else { throw Failure.missingColumns(missing) }
        func column(_ name: String, _ record: [String]) -> String {
            guard let index = head.firstIndex(of: name), index < record.count else { return "" }
            return record[index].trimmingCharacters(in: .whitespaces)
        }
        var rows: [CSVRow] = []
        for (offset, record) in table.dropFirst().enumerated() where !(record.count == 1 && record[0].isEmpty) {
            let name = column("habit", record)
            let rawValue = column("value", record).replacingOccurrences(of: ",", with: ".")
            guard let day = Day(key: column("date", record)), !name.isEmpty,
                  let value = rawValue.isEmpty ? 0 : Double(rawValue)
            else { throw Failure.badLine(offset + 2) }
            let kind = HabitKind(rawValue: column("kind", record)) ?? .check
            let skipped = ["1", "true", "yes"].contains(column("skipped", record).lowercased())
            rows.append(CSVRow(day: day, habit: name, kind: kind, value: value, unit: column("unit", record), skipped: skipped, note: column("note", record)))
        }
        return rows
    }

    /// A number without a locale: "3", "2.5".
    public static func plain(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(value)
    }

    static func quote(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// Splits CSV text into records, honoring quoted fields with commas and newlines.
    static func records(_ text: String) -> [[String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var quoted = false
        var iterator = Array(text.replacingOccurrences(of: "\r\n", with: "\n")).makeIterator()
        var pending: Character? = nil
        while let char = pending ?? iterator.next() {
            pending = nil
            if quoted {
                if char == "\"" {
                    if let next = iterator.next() {
                        if next == "\"" { field.append("\"") } else { quoted = false; pending = next }
                    } else { quoted = false }
                } else {
                    field.append(char)
                }
                continue
            }
            switch char {
            case "\"": quoted = true
            case ",": record.append(field); field = ""
            case "\n": record.append(field); records.append(record); record = []; field = ""
            default: field.append(char)
            }
        }
        if !field.isEmpty || !record.isEmpty {
            record.append(field)
            records.append(record)
        }
        return records
    }
}
