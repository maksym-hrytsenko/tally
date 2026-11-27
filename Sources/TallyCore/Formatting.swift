import Foundation

/// Text for values, targets, frequencies and streaks, shared by the app and the widgets.
public enum Format {
    /// "1 500", "2,5": no trailing zeros, grouping by the interface locale.
    public static func number(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Localization.locale
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// "25:00" or "1:05:00" for a timer.
    public static func clock(_ seconds: Double) -> String {
        let total = max(Int(seconds.rounded(.down)), 0)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    /// "1 h 5 min", "30 min", "45 s".
    public static func duration(_ seconds: Double) -> String {
        let total = max(Int(seconds.rounded()), 0)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        var parts: [String] = []
        if h > 0 { parts.append(L("tally.unit.hours", h)) }
        if m > 0 { parts.append(L("tally.unit.minutes", m)) }
        if h == 0 && m == 0 { parts.append(L("tally.unit.seconds", s)) }
        return parts.joined(separator: " ")
    }

    /// A value of the habit with its unit ("1 500 ml", "20 min", "1").
    public static func value(_ value: Double, of habit: Habit) -> String {
        switch habit.kind {
        case .check: return number(value)
        case .count: return habit.unit.isEmpty ? number(value) : "\(number(value)) \(habit.unit)"
        case .duration: return duration(value)
        }
    }

    /// "1/2", "500/2000 ml", "10 min/30 min" as on the Today cards.
    public static func progress(_ value: Double, of habit: Habit) -> String {
        switch habit.kind {
        case .check:
            return habit.goal == .build ? "\(number(min(value, 1)))/1" : (value > 0 ? L("tally.quit.slipped") : L("tally.quit.clean"))
        case .count:
            let unit = habit.unit.isEmpty ? "" : " \(habit.unit)"
            return "\(number(value))/\(number(habit.effectiveTarget))\(unit)"
        case .duration:
            return "\(value > 0 ? duration(value) : "0")/\(duration(habit.effectiveTarget))"
        }
    }

    /// Streak with its unit: "5 days", "3 weeks", "2 months".
    public static func streak(_ count: Int, of habit: Habit) -> String {
        switch habit.frequency {
        case .timesPerWeek: return LPlural("tally.plural.weeks", count)
        case .timesPerMonth: return LPlural("tally.plural.months", count)
        default: return LPlural("tally.plural.days", count)
        }
    }

    /// Short weekday symbol (Mo, Tu) for 1 = Sunday … 7 = Saturday.
    public static func weekdaySymbol(_ weekday: Int) -> String {
        var calendar = Calendar.tally
        calendar.locale = Localization.locale
        let symbols = calendar.shortWeekdaySymbols
        return symbols[(weekday - 1 + 7) % 7].capitalized(with: Localization.locale)
    }

    public static func veryShortWeekday(_ weekday: Int) -> String {
        var calendar = Calendar.tally
        calendar.locale = Localization.locale
        return calendar.veryShortWeekdaySymbols[(weekday - 1 + 7) % 7].capitalized(with: Localization.locale)
    }

    /// Human description of a frequency: "Every day", "Mo, We, Fr", "3 times a week".
    public static func frequency(_ frequency: Frequency, clock: DayClock) -> String {
        switch frequency {
        case .daily: return L("tally.freq.daily")
        case .weekdays(let days):
            if days.count == 7 { return L("tally.freq.daily") }
            return clock.orderedWeekdays.filter(days.contains).map(weekdaySymbol).joined(separator: ", ")
        case .timesPerWeek(let n): return LPlural("tally.plural.timesPerWeek", n)
        case .timesPerMonth(let n): return LPlural("tally.plural.timesPerMonth", n)
        case .everyNDays(let n): return LPlural("tally.plural.everyNDays", n)
        }
    }

    /// "Mon, 24 Nov" in the interface language.
    public static func dayTitle(_ day: Day, clock: DayClock, style: String = "EEE, d MMM") -> String {
        let formatter = DateFormatter()
        formatter.locale = Localization.locale
        formatter.calendar = clock.calendar
        formatter.setLocalizedDateFormatFromTemplate(style)
        return formatter.string(from: day.date(calendar: clock.calendar))
    }

    public static func monthTitle(_ day: Day, clock: DayClock) -> String {
        let formatter = DateFormatter()
        formatter.locale = Localization.locale
        formatter.calendar = clock.calendar
        formatter.setLocalizedDateFormatFromTemplate("LLLL yyyy")
        return formatter.string(from: day.date(calendar: clock.calendar)).capitalized(with: Localization.locale)
    }

    public static func time(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", hour, minute)
    }

    /// "Illness · until 3 Dec" or "Illness · until resumed", plus the note.
    public static func pause(_ pause: HabitPause, clock: DayClock) -> String {
        var parts = [L("tally.pause.reason.\(pause.reason.rawValue)")]
        parts.append(pause.end.map { L("tally.pause.until", dayTitle($0, clock: clock, style: "d MMM")) } ?? L("tally.pause.untilResumed"))
        if !pause.note.isEmpty { parts.append(pause.note) }
        return parts.joined(separator: " · ")
    }

    public static func percent(_ rate: Double?) -> String {
        guard let rate else { return "—" }
        return "\(Int((rate * 100).rounded()))%"
    }
}
