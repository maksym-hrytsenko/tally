import Foundation
import PocketKit
import TallyCore

/// Plans habit reminders as a rolling window of one-off notifications through the hub's
/// notifier (the 64-notification limit of iOS is shared by every module in Pocket).
///
/// One-off notifications instead of repeating ones because a repeating trigger cannot
/// skip days that are already done, not scheduled (every N days, N per week once met)
/// or past the end date. The window is re-planned on every change and every refresh.
@MainActor
struct ReminderScheduler {
    /// Tally's share of the 64 pending notifications iOS allows per app.
    static let budget = 40
    static let horizonDays = 7
    static let prefix = "r."
    /// Evening check ("is everything logged?"), one per day of the window.
    static let eveningPrefix = "e."
    static let category = "habit"
    static let doneAction = "done"
    static let snoozeAction = "snooze"

    unowned let model: TallyModel

    init(model: TallyModel) {
        self.model = model
    }

    struct Planned: Equatable {
        var id: String
        var habit: Habit
        var day: Day
        var date: Date
    }

    struct EveningCheck: Equatable {
        var id: String
        var day: Day
        var date: Date
        /// Today's habits still open when planned; nil for later days (not known yet).
        var open: [Habit]?
    }

    /// Evening checks at `hour` for today and the window ahead. Skips days with nothing due
    /// and today when everything due is already done.
    static func planEvening(habits: [Habit], entries: [UUID: EntryMap], clock: DayClock, now: Date, hour: Int) -> [EveningCheck] {
        let today = clock.today(now: now)
        var result: [EveningCheck] = []
        for offset in 0...horizonDays {
            let day = today.adding(days: offset, calendar: clock.calendar)
            let date = clock.moment(on: day, hour: hour, minute: 0)
            guard date > now else { continue }
            let due = DayPlanner.items(habits: habits, entries: entries, day: day, today: today, clock: clock).filter(\.isDue)
            guard !due.isEmpty else { continue }
            var open: [Habit]?
            if day == today {
                let left = due.filter { !$0.isSuccess && !$0.isSkipped && !$0.isPaused }.map(\.habit)
                guard !left.isEmpty else { continue }
                open = left
            }
            result.append(EveningCheck(id: "\(eveningPrefix)\(day.key)", day: day, date: date, open: open))
        }
        return result
    }

    /// Upcoming reminders, nearest first, at most `limit`.
    static func plan(habits: [Habit], entries: [UUID: EntryMap], clock: DayClock, now: Date, limit: Int? = nil) -> [Planned] {
        let today = clock.today(now: now)
        var result: [Planned] = []
        for habit in habits where !habit.archived && !habit.reminders.isEmpty {
            let map = entries[habit.id] ?? [:]
            for offset in 0...horizonDays {
                let day = today.adding(days: offset, calendar: clock.calendar)
                guard habit.isActive(on: day), HabitRules.isDue(habit, entries: map, on: day, clock: clock) else { continue }
                if day == today, HabitRules.isSuccess(habit, entry: map[day]), habit.goal == .build { continue }
                let weekday = day.weekday(calendar: clock.calendar)
                for reminder in habit.reminders where reminder.weekdays.isEmpty || reminder.weekdays.contains(weekday) {
                    let date = clock.moment(on: day, hour: reminder.hour, minute: reminder.minute)
                    guard date > now else { continue }
                    let id = "\(prefix)\(habit.id.uuidString).\(day.key).\(Format.time(hour: reminder.hour, minute: reminder.minute))"
                    result.append(Planned(id: id, habit: habit, day: day, date: date))
                }
            }
        }
        return Array(result.sorted { $0.date < $1.date }.prefix(max(limit ?? budget, 0)))
    }

    func reschedule() async {
        let notifier = model.context.notifier
        let pending = await notifier.pendingIDs().filter { $0.hasPrefix(Self.prefix) || $0.hasPrefix(Self.eveningPrefix) }
        notifier.cancel(ids: pending)
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "tallyNoReminders") { return }
        #endif
        guard model.remindersEnabled else { return }
        let now = Date()
        let evening = model.eveningCheck
            ? Self.planEvening(habits: model.habits, entries: model.entries, clock: model.clock, now: now, hour: model.eveningCheckHour)
            : []
        let habitReminders = Self.plan(habits: model.habits, entries: model.entries, clock: model.clock, now: now,
                                       limit: Self.budget - evening.count)
        guard !evening.isEmpty || !habitReminders.isEmpty else { return }
        var authorized = await notifier.authorizationStatus() == .authorized
        if !authorized { authorized = await notifier.requestAuthorization() }
        guard authorized else { return }
        await notifier.setCategories([
            NotificationCategory(id: Self.category, actions: [
                NotificationAction(id: Self.doneAction, title: L("tally.notification.done")),
                NotificationAction(id: Self.snoozeAction, title: L("tally.notification.snooze")),
            ]),
        ])
        let calendar = model.clock.calendar
        for check in evening {
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: check.date)
            try? await notifier.schedule(
                id: check.id,
                title: L("tally.evening.title"),
                body: eveningBody(check),
                trigger: .calendar(components, repeats: false),
                route: "today",
                userInfo: ["day": check.day.key]
            )
        }
        for item in habitReminders {
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            try? await notifier.schedule(
                id: item.id,
                title: "\(item.habit.icon) \(item.habit.name)",
                body: body(for: item.habit, day: item.day),
                trigger: .calendar(components, repeats: false),
                route: "habit/\(item.habit.id.uuidString)",
                userInfo: ["habit": item.habit.id.uuidString, "day": item.day.key],
                category: Self.category
            )
        }
    }

    /// One more reminder in 10 minutes (the "Later" button).
    func snooze(_ habit: Habit, day: Day) async {
        try? await model.context.notifier.schedule(
            id: "s.\(habit.id.uuidString)",
            title: "\(habit.icon) \(habit.name)",
            body: body(for: habit, day: day),
            trigger: .after(600),
            route: "habit/\(habit.id.uuidString)",
            userInfo: ["habit": habit.id.uuidString, "day": day.key],
            category: Self.category
        )
    }

    private func eveningBody(_ check: EveningCheck) -> String {
        guard let open = check.open, !open.isEmpty else { return L("tally.evening.body") }
        let names = open.prefix(3).map { "\($0.icon) \($0.name)" }.joined(separator: ", ")
        let more = open.count > 3 ? " " + L("tally.evening.more", open.count - 3) : ""
        return L("tally.evening.bodyOpen", open.count, names + more)
    }

    private func body(for habit: Habit, day: Day) -> String {
        if !habit.reminderMessage.trimmingCharacters(in: .whitespaces).isEmpty { return habit.reminderMessage }
        let value = model.entry(habit, on: day)?.value ?? 0
        if habit.kind != .check, value > 0 {
            return L("tally.notification.progress", Format.progress(value, of: habit))
        }
        return habit.goal == .quit ? L("tally.notification.quitBody") : L("tally.notification.body")
    }
}
