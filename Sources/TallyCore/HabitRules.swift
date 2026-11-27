import Foundation

/// How one habit looks on one day (calendar cells, report grids, widgets).
public enum DayState: Equatable, Sendable {
    /// Before the start day or after the end day.
    case inactive
    /// Not expected on this day (e.g. Tuesday for a Mon/Wed/Fri habit). May still hold a value.
    case notDue(progress: Double)
    case skipped
    /// On hold for an objective reason (`Habit.pauses`): neutral, like a skipped day.
    case paused
    case success
    /// Today or a flexible (N per week/month) day that is not done yet.
    case open(progress: Double)
    /// A past expected day that was not done (or a quit habit that went over its limit).
    case missed(progress: Double)
    case future
}

/// Entries of one habit, keyed by day.
public typealias EntryMap = [Day: Entry]

/// Every rule about schedules, success, streaks and rates lives here, so the app,
/// the widgets and the tests agree. See docs/DATA_MODEL.md for the reasoning.
public enum HabitRules {

    // MARK: - Schedule

    /// Whether the habit is expected on `day` by its frequency (ignoring start/end).
    /// Flexible frequencies (N per week/month) allow every day.
    public static func isScheduled(_ habit: Habit, on day: Day, clock: DayClock) -> Bool {
        switch habit.frequency {
        case .daily, .timesPerWeek, .timesPerMonth:
            return true
        case .weekdays(let days):
            return days.contains(day.weekday(calendar: clock.calendar))
        case .everyNDays(let n):
            let distance = habit.startDay.distance(to: day, calendar: clock.calendar)
            return distance >= 0 && distance % max(n, 1) == 0
        }
    }

    // MARK: - Success

    /// 0…1 towards the day's goal. Quit habits are 1 while under the limit.
    public static func progress(_ habit: Habit, value: Double) -> Double {
        switch habit.goal {
        case .build: return min(max(value / habit.effectiveTarget, 0), 1)
        case .quit: return value <= habit.effectiveTarget ? 1 : 0
        }
    }

    public static func isSuccess(_ habit: Habit, entry: Entry?) -> Bool {
        guard let entry, !entry.skipped else {
            // A quit habit with nothing logged is a clean day.
            return habit.goal == .quit && entry?.skipped != true
        }
        switch habit.goal {
        case .build: return entry.value >= habit.effectiveTarget
        case .quit: return entry.value <= habit.effectiveTarget
        }
    }

    // MARK: - Periods (N per week / month)

    /// The required number of successful days and the period containing `day`.
    public static func period(of habit: Habit, containing day: Day, clock: DayClock) -> (required: Int, days: [Day])? {
        switch habit.frequency {
        case .timesPerWeek(let n): return (max(n, 1), clock.week(containing: day))
        case .timesPerMonth(let n): return (max(n, 1), clock.month(containing: day))
        default: return nil
        }
    }

    /// Successful days in the period containing `day` (optionally only those before `day`).
    public static func periodSuccesses(_ habit: Habit, entries: EntryMap, containing day: Day, before: Bool = false, clock: DayClock) -> Int {
        guard let period = period(of: habit, containing: day, clock: clock) else { return 0 }
        return period.days.filter { (!before || $0 < day) && habit.isActive(on: $0) && isSuccess(habit, entry: entries[$0]) && entries[$0] != nil }.count
    }

    // MARK: - Day state

    public static func state(_ habit: Habit, entries: EntryMap, on day: Day, today: Day, clock: DayClock) -> DayState {
        guard habit.isActive(on: day) else { return .inactive }
        let entry = entries[day]
        if entry?.skipped == true { return .skipped }
        if habit.isPaused(on: day) {
            // Done anyway while paused still shows as done.
            return day <= today && habit.goal == .build && entry != nil && isSuccess(habit, entry: entry) ? .success : .paused
        }
        if day > today { return .future }
        let value = entry?.value ?? 0
        let progress = progress(habit, value: value)
        if habit.frequency.isPeriodic {
            if habit.goal == .build {
                return isSuccess(habit, entry: entry) ? .success : .open(progress: progress)
            }
        } else if !isScheduled(habit, on: day, clock: clock) {
            return isSuccess(habit, entry: entry) && entry != nil && habit.goal == .build ? .success : .notDue(progress: habit.goal == .build ? progress : 0)
        }
        if isSuccess(habit, entry: entry) { return .success }
        return day == today ? .open(progress: habit.goal == .build ? progress : 0) : .missed(progress: habit.goal == .build ? progress : 0)
    }

    /// Whether the habit counts towards the day's total (Today rings, overall rates).
    /// Flexible habits count only while their period goal is still open, or when done that day.
    public static func isDue(_ habit: Habit, entries: EntryMap, on day: Day, clock: DayClock) -> Bool {
        guard habit.isActive(on: day), entries[day]?.skipped != true, !habit.isPaused(on: day) else { return false }
        if habit.frequency.isPeriodic, let period = period(of: habit, containing: day, clock: clock) {
            if habit.goal == .build, isSuccess(habit, entry: entries[day]), entries[day] != nil { return true }
            return periodSuccesses(habit, entries: entries, containing: day, before: true, clock: clock) < period.required
        }
        return isScheduled(habit, on: day, clock: clock)
    }

    // MARK: - Streaks

    /// Current streak in days (or in weeks/months for flexible habits). Today, or the
    /// current period, extends the streak when done and does not break it otherwise.
    public static func currentStreak(_ habit: Habit, entries: EntryMap, today: Day, clock: DayClock) -> Int {
        let last = min(today, habit.endDay ?? today)
        guard habit.startDay <= last else { return 0 }
        if habit.frequency.isPeriodic {
            var streak = 0
            var cursor = last
            while cursor >= habit.startDay {
                guard let period = period(of: habit, containing: cursor, clock: clock) else { break }
                let met = periodMet(habit, entries: entries, period: period, today: today)
                let isCurrent = period.days.contains(today)
                if met { streak += 1 } else if !isCurrent && !hasPause(habit, in: period.days) { break }
                cursor = period.days[0].adding(days: -1, calendar: clock.calendar)
            }
            return streak
        }
        var streak = 0
        var cursor = last
        while cursor >= habit.startDay {
            let entry = entries[cursor]
            if entry?.skipped == true || habit.isPaused(on: cursor) || !isScheduled(habit, on: cursor, clock: clock) {
                // Neutral day.
            } else if isSuccess(habit, entry: entry) {
                streak += 1
            } else if cursor != today {
                break
            }
            cursor = cursor.adding(days: -1, calendar: clock.calendar)
        }
        return streak
    }

    /// Longest streak from the start day to today, in the same units as `currentStreak`.
    public static func bestStreak(_ habit: Habit, entries: EntryMap, today: Day, clock: DayClock) -> Int {
        let last = min(today, habit.endDay ?? today)
        guard habit.startDay <= last else { return 0 }
        var best = 0
        var run = 0
        if habit.frequency.isPeriodic {
            var cursor = habit.startDay
            while cursor <= last {
                guard let period = period(of: habit, containing: cursor, clock: clock) else { break }
                if periodMet(habit, entries: entries, period: period, today: today) {
                    run += 1
                    best = max(best, run)
                } else if !period.days.contains(today) && !hasPause(habit, in: period.days) {
                    run = 0
                }
                cursor = period.days[period.days.count - 1].adding(days: 1, calendar: clock.calendar)
            }
            return best
        }
        for day in clock.days(from: habit.startDay, to: last) {
            let entry = entries[day]
            if entry?.skipped == true || habit.isPaused(on: day) || !isScheduled(habit, on: day, clock: clock) { continue }
            if isSuccess(habit, entry: entry) {
                run += 1
                best = max(best, run)
            } else if day != today {
                run = 0
            }
        }
        return best
    }

    /// A period touched by a pause that was not met is neutral: it neither counts nor breaks.
    private static func hasPause(_ habit: Habit, in days: [Day]) -> Bool {
        days.contains { habit.isPaused(on: $0) }
    }

    private static func periodMet(_ habit: Habit, entries: EntryMap, period: (required: Int, days: [Day]), today: Day) -> Bool {
        let relevant = period.days.filter { habit.isActive(on: $0) && !habit.isPaused(on: $0) && $0 <= today }
        if habit.goal == .quit {
            // Quit habits with a flexible frequency: every logged day of the period stays under the limit.
            let past = relevant.filter { $0 < today || isSuccess(habit, entry: entries[$0]) }
            return !past.isEmpty && past.allSatisfy { isSuccess(habit, entry: entries[$0]) } && period.days.last.map { $0 <= today } == true
        }
        let done = relevant.filter { entries[$0].map { !$0.skipped } == true && isSuccess(habit, entry: entries[$0]) }.count
        return done >= period.required
    }

    // MARK: - Rates and totals

    /// Completion rate 0…1 between two days (clipped to the habit's life and today).
    /// Day habits: done / expected days (skipped days and today-not-yet-done excluded).
    /// Flexible habits: average of min(done, N) / N over periods, the current period
    /// only once it is met. Nil when nothing was expected yet.
    public static func completionRate(_ habit: Habit, entries: EntryMap, from: Day, to: Day, today: Day, clock: DayClock) -> Double? {
        let start = max(from, habit.startDay)
        let end = min(to, today, habit.endDay ?? to)
        guard start <= end else { return nil }
        if habit.frequency.isPeriodic {
            var total = 0.0
            var count = 0
            var cursor = start
            while cursor <= end {
                guard let period = period(of: habit, containing: cursor, clock: clock) else { break }
                let inRange = period.days.filter { $0 >= start && $0 <= end }
                let isCurrent = period.days.contains(today)
                let met = periodMet(habit, entries: entries, period: period, today: today)
                if (!isCurrent || met) && (met || !hasPause(habit, in: period.days)) {
                    let done = inRange.filter { entries[$0].map { !$0.skipped } == true && isSuccess(habit, entry: entries[$0]) }.count
                    // A partial first/last period asks proportionally fewer days.
                    let required = max(1, Int((Double(period.required) * Double(inRange.count) / Double(period.days.count)).rounded(.up)))
                    total += habit.goal == .quit ? (met ? 1 : 0) : min(Double(done) / Double(required), 1)
                    count += 1
                }
                cursor = period.days[period.days.count - 1].adding(days: 1, calendar: clock.calendar)
            }
            return count == 0 ? nil : total / Double(count)
        }
        var expected = 0
        var done = 0
        for day in clock.days(from: start, to: end) {
            let entry = entries[day]
            guard entry?.skipped != true, !habit.isPaused(on: day), isScheduled(habit, on: day, clock: clock) else { continue }
            let success = isSuccess(habit, entry: entry)
            if day == today && !success { continue }
            expected += 1
            if success { done += 1 }
        }
        return expected == 0 ? nil : Double(done) / Double(expected)
    }

    /// Days marked done (build) or clean (quit) since the start.
    public static func totalSuccesses(_ habit: Habit, entries: EntryMap, today: Day, clock: DayClock) -> Int {
        let last = min(today, habit.endDay ?? today)
        guard habit.startDay <= last else { return 0 }
        if habit.goal == .build {
            return entries.values.filter { $0.day >= habit.startDay && $0.day <= last && !$0.skipped && isSuccess(habit, entry: $0) }.count
        }
        return clock.days(from: habit.startDay, to: last).filter {
            entries[$0]?.skipped != true && !habit.isPaused(on: $0) && isSuccess(habit, entry: entries[$0])
        }.count
    }

    /// Sum of logged values (count units or seconds).
    public static func totalValue(entries: EntryMap) -> Double {
        entries.values.reduce(0) { $0 + ($1.skipped ? 0 : $1.value) }
    }
}
