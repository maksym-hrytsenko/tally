import Foundation

/// Turns moments into logical days using the user's settings: the first day of the
/// week and the hour at which a day ends (with 3, anything logged before 03:00
/// still belongs to the previous day).
public struct DayClock: Hashable, Sendable {
    /// 1 = Sunday … 7 = Saturday.
    public var weekStart: Int
    /// 0…6: hours after midnight that still belong to the previous day.
    public var dayEndHour: Int

    public init(weekStart: Int = 2, dayEndHour: Int = 0) {
        self.weekStart = (1...7).contains(weekStart) ? weekStart : 2
        self.dayEndHour = min(max(dayEndHour, 0), 6)
    }

    public var calendar: Calendar {
        var calendar = Calendar.tally
        calendar.firstWeekday = weekStart
        return calendar
    }

    public func day(for date: Date) -> Day {
        Day(date: date.addingTimeInterval(-Double(dayEndHour) * 3600), calendar: calendar)
    }

    public func today(now: Date = Date()) -> Day {
        day(for: now)
    }

    /// The first day of the week that contains `day`.
    public func startOfWeek(_ day: Day) -> Day {
        let offset = (day.weekday(calendar: calendar) - weekStart + 7) % 7
        return day.adding(days: -offset, calendar: calendar)
    }

    public func week(containing day: Day) -> [Day] {
        let start = startOfWeek(day)
        return (0..<7).map { start.adding(days: $0, calendar: calendar) }
    }

    public func startOfMonth(_ day: Day) -> Day {
        Day(year: day.year, month: day.month, day: 1)
    }

    public func month(containing day: Day) -> [Day] {
        let first = startOfMonth(day)
        let count = calendar.range(of: .day, in: .month, for: first.date(calendar: calendar))?.count ?? 30
        return (0..<count).map { first.adding(days: $0, calendar: calendar) }
    }

    /// Weekday numbers (1 = Sunday … 7 = Saturday) in display order.
    public var orderedWeekdays: [Int] {
        (0..<7).map { (weekStart - 1 + $0) % 7 + 1 }
    }

    /// The moment the logical day after `date`'s day begins.
    public func nextDayBoundary(after date: Date) -> Date {
        let next = day(for: date).adding(days: 1, calendar: calendar)
        return moment(on: next, hour: dayEndHour, minute: 0)
    }

    /// The moment of `hour:minute` on a logical day. Times before the day end hour
    /// belong to the next calendar date (a 01:00 reminder with a 03:00 day end).
    public func moment(on day: Day, hour: Int, minute: Int) -> Date {
        var date = day.date(calendar: calendar)
        if hour < dayEndHour {
            date = calendar.date(byAdding: .day, value: 1, to: date) ?? date
        }
        let calendarDay = Day(date: date, calendar: calendar)
        return calendar.date(from: DateComponents(year: calendarDay.year, month: calendarDay.month,
                                                  day: calendarDay.dayOfMonth, hour: hour, minute: minute)) ?? date
    }

    /// Days from `from` to `to` inclusive (empty when `from` is later).
    public func days(from: Day, to: Day) -> [Day] {
        guard from <= to else { return [] }
        var result: [Day] = []
        var current = from
        while current <= to {
            result.append(current)
            current = current.adding(days: 1, calendar: calendar)
        }
        return result
    }
}
