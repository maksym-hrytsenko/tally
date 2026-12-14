import Foundation

/// Keys of Tally's own settings in the module defaults (`context.defaults`).
/// The ones the widgets need are also mirrored into the database (`HabitStore.meta`).
public enum SettingKey {
    public static let theme = "tally.theme"
    public static let language = "tally.language"
    public static let weekStart = "tally.weekStart"
    public static let dayEndHour = "tally.dayEndHour"
    public static let remindersEnabled = "tally.remindersEnabled"
    public static let showNotDue = "tally.showNotDue"
    public static let groupFilter = "tally.groupFilter"
    public static let lastBackupDay = "tally.lastBackupDay"
    /// Evening notification asking to check that the day is filled in.
    public static let eveningCheck = "tally.eveningCheck"
    public static let eveningCheckHour = "tally.eveningCheckHour"
}

/// Interface theme of Tally. Dark is the default for this app.
public enum AppTheme: String, CaseIterable, Sendable {
    case system, dark, light
}

/// One habit as shown for one day (Today list, widgets).
public struct DayItem: Identifiable, Hashable, Sendable {
    public var habit: Habit
    public var entry: Entry?
    public var state: DayState
    public var isDue: Bool
    public var progress: Double
    public var streak: Int
    /// Done days in the current week/month for flexible habits.
    public var periodDone: Int?
    public var periodRequired: Int?

    public init(habit: Habit, entry: Entry?, state: DayState, isDue: Bool, progress: Double, streak: Int,
                periodDone: Int? = nil, periodRequired: Int? = nil) {
        self.habit = habit
        self.entry = entry
        self.state = state
        self.isDue = isDue
        self.progress = progress
        self.streak = streak
        self.periodDone = periodDone
        self.periodRequired = periodRequired
    }

    public var id: UUID { habit.id }
    public var value: Double { entry?.value ?? 0 }
    public var isSuccess: Bool { state == .success }
    public var isSkipped: Bool { state == .skipped }
    public var isPaused: Bool { state == .paused }
}

extension DayState: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(String(describing: self))
    }
}

public enum DayPlanner {
    /// Items for `day`: active habits sorted by time of day and manual order.
    /// `includeNotDue` adds habits that are active but not expected that day.
    public static func items(habits: [Habit], entries: [UUID: EntryMap], day: Day, today: Day, clock: DayClock, includeNotDue: Bool = false) -> [DayItem] {
        habits
            .filter { !$0.archived && $0.isActive(on: day) }
            .sorted { ($0.timeOfDay.order, $0.sortOrder, $0.name) < ($1.timeOfDay.order, $1.sortOrder, $1.name) }
            .compactMap { habit in
                let map = entries[habit.id] ?? [:]
                let due = HabitRules.isDue(habit, entries: map, on: day, clock: clock)
                let skipped = map[day]?.skipped == true
                let scheduled = habit.frequency.isPeriodic || HabitRules.isScheduled(habit, on: day, clock: clock)
                guard includeNotDue || due || skipped || scheduled || (map[day]?.value ?? 0) > 0 else { return nil }
                let period = HabitRules.period(of: habit, containing: day, clock: clock)
                return DayItem(
                    habit: habit,
                    entry: map[day],
                    state: HabitRules.state(habit, entries: map, on: day, today: today, clock: clock),
                    isDue: due,
                    progress: HabitRules.progress(habit, value: map[day]?.value ?? 0),
                    streak: HabitRules.currentStreak(habit, entries: map, today: min(day, today), clock: clock),
                    periodDone: period.map { _ in HabitRules.periodSuccesses(habit, entries: map, containing: day, clock: clock) },
                    periodRequired: period?.required
                )
            }
    }

    /// Done / due habits of a day, for the week strip rings and widgets.
    public static func completion(habits: [Habit], entries: [UUID: EntryMap], day: Day, clock: DayClock) -> (done: Int, total: Int) {
        var done = 0, total = 0
        for habit in habits where !habit.archived && habit.isActive(on: day) {
            let map = entries[habit.id] ?? [:]
            guard HabitRules.isDue(habit, entries: map, on: day, clock: clock) else { continue }
            total += 1
            if HabitRules.isSuccess(habit, entry: map[day]) { done += 1 }
        }
        return (done, total)
    }
}

/// The quick action of a tap (card, widget, notification button).
public enum QuickLog {
    /// Check: toggles done. Count and duration: adds one step; once the target is
    /// reached a build check habit goes back to zero, counts keep adding.
    public static func apply(to habit: Habit, entry: Entry?, day: Day, now: Date = Date()) -> Entry {
        var entry = entry ?? Entry(habitID: habit.id, day: day)
        entry.skipped = false
        switch habit.kind {
        case .check:
            entry.value = entry.value > 0 ? 0 : 1
        case .count, .duration:
            entry.value += max(habit.step, habit.kind == .duration ? 60 : 0.0001)
        }
        entry.updatedAt = now
        return entry
    }

    /// Marks the habit done for the day (notification "Done" button): reaches the target.
    public static func complete(_ habit: Habit, entry: Entry?, day: Day, now: Date = Date()) -> Entry {
        var entry = entry ?? Entry(habitID: habit.id, day: day)
        entry.skipped = false
        if habit.goal == .build {
            entry.value = max(entry.value, habit.effectiveTarget)
        }
        entry.updatedAt = now
        return entry
    }
}
