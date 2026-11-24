import Foundation

/// A calendar day in the user's "logical" day (see `DayClock`), stored as `yyyy-MM-dd`.
/// Comparable by string, which matches chronological order.
public struct Day: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let key: String

    public init?(key: String) {
        guard key.count == 10, Day.parse(key) != nil else { return nil }
        self.key = key
    }

    public init(date: Date, calendar: Calendar = .tally) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        key = String(format: "%04d-%02d-%02d", parts.year ?? 2000, parts.month ?? 1, parts.day ?? 1)
    }

    public init(year: Int, month: Int, day: Int) {
        key = String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Noon of the day, a time that never falls into a DST gap.
    public func date(calendar: Calendar = .tally) -> Date {
        let (y, m, d) = Day.parse(key) ?? (2000, 1, 1)
        return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? Date()
    }

    public func adding(days: Int, calendar: Calendar = .tally) -> Day {
        Day(date: calendar.date(byAdding: .day, value: days, to: date(calendar: calendar)) ?? date(calendar: calendar), calendar: calendar)
    }

    /// Whole days from `self` to `other` (positive when `other` is later).
    public func distance(to other: Day, calendar: Calendar = .tally) -> Int {
        calendar.dateComponents([.day], from: date(calendar: calendar), to: other.date(calendar: calendar)).day ?? 0
    }

    /// 1 = Sunday … 7 = Saturday, as in `Calendar.component(.weekday)`.
    public func weekday(calendar: Calendar = .tally) -> Int {
        calendar.component(.weekday, from: date(calendar: calendar))
    }

    public var year: Int { Day.parse(key)?.0 ?? 2000 }
    public var month: Int { Day.parse(key)?.1 ?? 1 }
    public var dayOfMonth: Int { Day.parse(key)?.2 ?? 1 }

    public var description: String { key }

    public static func < (lhs: Day, rhs: Day) -> Bool { lhs.key < rhs.key }

    static func parse(_ key: String) -> (Int, Int, Int)? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        return (parts[0], parts[1], parts[2])
    }

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        guard let day = Day(key: value) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad day \(value)"))
        }
        self = day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }
}

public extension Calendar {
    /// Gregorian calendar in the current time zone; the week start is applied by `DayClock`.
    static var tally: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}

/// What the habit measures.
public enum HabitKind: String, Codable, CaseIterable, Sendable {
    /// Done or not done (value 0/1).
    case check
    /// A number with a unit, e.g. 2000 ml of water.
    case count
    /// Time in seconds, logged by hand or with the timer.
    case duration
}

/// Whether the habit is something to build or something to quit.
public enum HabitGoal: String, Codable, CaseIterable, Sendable {
    /// Success when the day's value reaches the target.
    case build
    /// Success when the day's value stays at or under the limit (target).
    case quit
}

/// When the habit is expected.
public enum Frequency: Codable, Hashable, Sendable {
    case daily
    /// Calendar weekdays, 1 = Sunday … 7 = Saturday.
    case weekdays(Set<Int>)
    /// Any days, `n` successful days per week.
    case timesPerWeek(Int)
    /// Any days, `n` successful days per calendar month.
    case timesPerMonth(Int)
    /// Every `n` days counted from the start date.
    case everyNDays(Int)

    /// Frequencies measured in periods (weeks or months) rather than days.
    public var isPeriodic: Bool {
        switch self {
        case .timesPerWeek, .timesPerMonth: true
        default: false
        }
    }

    private enum CodingKeys: String, CodingKey { case type, days, count }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .type) {
        case "weekdays": self = .weekdays(Set(try c.decode([Int].self, forKey: .days)))
        case "timesPerWeek": self = .timesPerWeek(try c.decode(Int.self, forKey: .count))
        case "timesPerMonth": self = .timesPerMonth(try c.decode(Int.self, forKey: .count))
        case "everyNDays": self = .everyNDays(try c.decode(Int.self, forKey: .count))
        default: self = .daily
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .daily: try c.encode("daily", forKey: .type)
        case .weekdays(let days):
            try c.encode("weekdays", forKey: .type)
            try c.encode(days.sorted(), forKey: .days)
        case .timesPerWeek(let n):
            try c.encode("timesPerWeek", forKey: .type)
            try c.encode(n, forKey: .count)
        case .timesPerMonth(let n):
            try c.encode("timesPerMonth", forKey: .type)
            try c.encode(n, forKey: .count)
        case .everyNDays(let n):
            try c.encode("everyNDays", forKey: .type)
            try c.encode(n, forKey: .count)
        }
    }
}

/// Part of the day the habit belongs to; orders the Today list.
public enum TimeOfDay: String, Codable, CaseIterable, Sendable {
    case anytime, morning, afternoon, evening

    public var order: Int {
        switch self {
        case .morning: 0
        case .afternoon: 1
        case .evening: 2
        case .anytime: 3
        }
    }
}

/// A local notification for a habit at a time of day.
public struct Reminder: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var hour: Int
    public var minute: Int
    /// Weekdays (1 = Sunday … 7 = Saturday) on which to remind; empty means every scheduled day.
    public var weekdays: Set<Int>

    public init(id: UUID = UUID(), hour: Int, minute: Int, weekdays: Set<Int> = []) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
    }

    public var minutesOfDay: Int { hour * 60 + minute }
}

/// One habit with all its settings. Stored as JSON in the database, so adding
/// fields only needs a default in `init(from:)`.
public struct Habit: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var notes: String
    /// An emoji.
    public var icon: String
    /// `#RRGGBB`, one of `Palette.colors` or any custom color.
    public var color: String
    public var groupID: UUID?
    public var kind: HabitKind
    public var goal: HabitGoal
    /// Daily target (build) or limit (quit): count in `unit`, seconds for duration, 1 for check.
    public var target: Double
    /// Unit shown after count values ("ml", "pages").
    public var unit: String
    /// Quick-add increment for count and duration habits.
    public var step: Double
    public var frequency: Frequency
    public var timeOfDay: TimeOfDay
    public var reminders: [Reminder]
    /// Optional custom reminder text.
    public var reminderMessage: String
    public var startDay: Day
    public var endDay: Day?
    public var archived: Bool
    public var sortOrder: Int
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        notes: String = "",
        icon: String = "✅",
        color: String = Palette.colors[0],
        groupID: UUID? = nil,
        kind: HabitKind = .check,
        goal: HabitGoal = .build,
        target: Double = 1,
        unit: String = "",
        step: Double = 1,
        frequency: Frequency = .daily,
        timeOfDay: TimeOfDay = .anytime,
        reminders: [Reminder] = [],
        reminderMessage: String = "",
        startDay: Day,
        endDay: Day? = nil,
        archived: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.notes = notes
        self.icon = icon
        self.color = color
        self.groupID = groupID
        self.kind = kind
        self.goal = goal
        self.target = target
        self.unit = unit
        self.step = step
        self.frequency = frequency
        self.timeOfDay = timeOfDay
        self.reminders = reminders
        self.reminderMessage = reminderMessage
        self.startDay = startDay
        self.endDay = endDay
        self.archived = archived
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, notes, icon, color, groupID, kind, goal, target, unit, step, frequency, timeOfDay
        case reminders, reminderMessage, startDay, endDay, archived, sortOrder, createdAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "✅"
        color = try c.decodeIfPresent(String.self, forKey: .color) ?? Palette.colors[0]
        groupID = try c.decodeIfPresent(UUID.self, forKey: .groupID)
        kind = try c.decodeIfPresent(HabitKind.self, forKey: .kind) ?? .check
        goal = try c.decodeIfPresent(HabitGoal.self, forKey: .goal) ?? .build
        target = try c.decodeIfPresent(Double.self, forKey: .target) ?? 1
        unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? ""
        step = try c.decodeIfPresent(Double.self, forKey: .step) ?? 1
        frequency = try c.decodeIfPresent(Frequency.self, forKey: .frequency) ?? .daily
        timeOfDay = try c.decodeIfPresent(TimeOfDay.self, forKey: .timeOfDay) ?? .anytime
        reminders = try c.decodeIfPresent([Reminder].self, forKey: .reminders) ?? []
        reminderMessage = try c.decodeIfPresent(String.self, forKey: .reminderMessage) ?? ""
        startDay = try c.decode(Day.self, forKey: .startDay)
        endDay = try c.decodeIfPresent(Day.self, forKey: .endDay)
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    /// Daily target (build) or limit (quit) as used by the rules: a check habit is
    /// done at 1, and a quit check habit allows 0.
    public var effectiveTarget: Double {
        switch (kind, goal) {
        case (.check, .build): 1
        case (.check, .quit): 0
        case (_, .build): max(target, 1)
        case (_, .quit): max(target, 0)
        }
    }

    /// Whether the habit exists on `day` (started, not ended).
    public func isActive(on day: Day) -> Bool {
        day >= startDay && (endDay.map { day <= $0 } ?? true)
    }
}

/// A user-defined group ("Health", "Study") used to filter the Today screen.
public struct HabitGroup: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var sortOrder: Int

    public init(id: UUID = UUID(), name: String, sortOrder: Int = 0) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
    }
}

/// What happened with a habit on one day.
public struct Entry: Codable, Hashable, Sendable {
    public var habitID: UUID
    public var day: Day
    /// Count, seconds, or 1 for a done check habit.
    public var value: Double
    /// The day is skipped on purpose: it neither breaks nor extends a streak.
    public var skipped: Bool
    public var note: String
    public var updatedAt: Date

    public init(habitID: UUID, day: Day, value: Double = 0, skipped: Bool = false, note: String = "", updatedAt: Date = Date()) {
        self.habitID = habitID
        self.day = day
        self.value = value
        self.skipped = skipped
        self.note = note
        self.updatedAt = updatedAt
    }

    /// Nothing worth keeping: no value, not skipped, no note.
    public var isEmpty: Bool { value == 0 && !skipped && note.isEmpty }
}

/// Habit colors tuned for a dark background.
public enum Palette {
    public static let colors: [String] = [
        "#FF5C74", "#FF8A5B", "#FFB547", "#F5D547", "#A6E05A", "#4CD08A",
        "#2EC4B6", "#38B6FF", "#4D7CFE", "#7B6CF6", "#B266F0", "#F062C0",
        "#C98B6B", "#8E9AAF", "#5C6B8A", "#1E3A8A",
    ]

    /// Accent of the app (also the icon ring).
    public static let accent = "#FF5C74"
}
