import Foundation
import Testing
@testable import TallyCore

/// Monday-first week, midnight day end. 2026-11-02 is a Monday.
private let clock = DayClock(weekStart: 2, dayEndHour: 0)
private func d(_ key: String) -> Day { Day(key: key)! }

private func entries(_ habit: Habit, _ values: [String: Double], skipped: [String] = []) -> EntryMap {
    var map: EntryMap = [:]
    for (key, value) in values { map[d(key)] = Entry(habitID: habit.id, day: d(key), value: value) }
    for key in skipped { map[d(key)] = Entry(habitID: habit.id, day: d(key), skipped: true) }
    return map
}

@Suite struct DayClockTests {
    @Test func dayEndHourMovesEarlyMorningToPreviousDay() {
        let late = DayClock(weekStart: 2, dayEndHour: 3)
        var calendar = Calendar.tally
        calendar.timeZone = .current
        let twoAM = calendar.date(from: DateComponents(year: 2026, month: 11, day: 10, hour: 2, minute: 30))!
        let fourAM = calendar.date(from: DateComponents(year: 2026, month: 11, day: 10, hour: 4))!
        #expect(late.day(for: twoAM) == d("2026-11-09"))
        #expect(late.day(for: fourAM) == d("2026-11-10"))
        #expect(clock.day(for: twoAM) == d("2026-11-10"))
    }

    @Test func weekStartsOnConfiguredDay() {
        #expect(clock.startOfWeek(d("2026-11-05")) == d("2026-11-02"))
        #expect(DayClock(weekStart: 1).startOfWeek(d("2026-11-05")) == d("2026-11-01"))
        #expect(clock.week(containing: d("2026-11-08")).last == d("2026-11-08"))
        #expect(clock.orderedWeekdays == [2, 3, 4, 5, 6, 7, 1])
    }

    @Test func monthHasRightLength() {
        #expect(clock.month(containing: d("2026-02-14")).count == 28)
        #expect(clock.month(containing: d("2028-02-01")).count == 29)
        #expect(clock.month(containing: d("2026-12-31")).last == d("2026-12-31"))
    }

    @Test func reminderBeforeDayEndFallsOnNextCalendarDate() {
        let late = DayClock(weekStart: 2, dayEndHour: 3)
        let moment = late.moment(on: d("2026-11-09"), hour: 1, minute: 0)
        #expect(Day(date: moment) == d("2026-11-10"))
        #expect(Day(date: late.moment(on: d("2026-11-09"), hour: 21, minute: 0)) == d("2026-11-09"))
    }

    @Test func dayKeysRoundTrip() {
        #expect(Day(key: "2026-13-01") == nil)
        #expect(d("2026-12-31").adding(days: 1) == d("2027-01-01"))
        #expect(d("2026-11-01").distance(to: d("2026-11-11")) == 10)
    }
}

@Suite struct ScheduleTests {
    @Test func weekdaysAndEveryNDays() {
        let weekdays = Habit(name: "Gym", frequency: .weekdays([2, 4, 6]), startDay: d("2026-11-01"))
        #expect(HabitRules.isScheduled(weekdays, on: d("2026-11-02"), clock: clock)) // Monday
        #expect(!HabitRules.isScheduled(weekdays, on: d("2026-11-03"), clock: clock)) // Tuesday
        let everyThird = Habit(name: "Plants", frequency: .everyNDays(3), startDay: d("2026-11-01"))
        #expect(HabitRules.isScheduled(everyThird, on: d("2026-11-04"), clock: clock))
        #expect(!HabitRules.isScheduled(everyThird, on: d("2026-11-05"), clock: clock))
    }

    @Test func periodicHabitIsDueUntilPeriodGoalIsMet() {
        let habit = Habit(name: "Run", frequency: .timesPerWeek(2), startDay: d("2026-11-01"))
        let map = entries(habit, ["2026-11-02": 1, "2026-11-03": 1])
        #expect(HabitRules.isDue(habit, entries: map, on: d("2026-11-03"), clock: clock)) // done that day
        #expect(!HabitRules.isDue(habit, entries: map, on: d("2026-11-04"), clock: clock)) // goal already met
        #expect(HabitRules.isDue(habit, entries: map, on: d("2026-11-09"), clock: clock)) // new week
    }

    @Test func startAndEndDatesLimitTheHabit() {
        let habit = Habit(name: "Course", startDay: d("2026-11-05"), endDay: d("2026-11-07"))
        #expect(!HabitRules.isDue(habit, entries: [:], on: d("2026-11-04"), clock: clock))
        #expect(HabitRules.isDue(habit, entries: [:], on: d("2026-11-06"), clock: clock))
        #expect(HabitRules.state(habit, entries: [:], on: d("2026-11-08"), today: d("2026-11-10"), clock: clock) == .inactive)
    }
}

@Suite struct StreakTests {
    @Test func dailyStreakCountsBackFromToday() {
        let habit = Habit(name: "Read", startDay: d("2026-11-01"))
        let map = entries(habit, ["2026-11-07": 1, "2026-11-08": 1, "2026-11-09": 1])
        // Today (10th) is not done yet: the streak is kept, not broken.
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-10"), clock: clock) == 3)
        // Yesterday missed: the streak is gone.
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-11"), clock: clock) == 0)
    }

    @Test func skippedAndUnscheduledDaysAreNeutral() {
        let habit = Habit(name: "Gym", frequency: .weekdays([2, 4, 6]), startDay: d("2026-11-01"))
        // Mon 2, Wed 4 skipped, Fri 6, Mon 9.
        let map = entries(habit, ["2026-11-02": 1, "2026-11-06": 1, "2026-11-09": 1], skipped: ["2026-11-04"])
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-10"), clock: clock) == 3)
        #expect(HabitRules.bestStreak(habit, entries: map, today: d("2026-11-10"), clock: clock) == 3)
    }

    @Test func countHabitNeedsTarget() {
        let habit = Habit(name: "Water", kind: .count, target: 2000, unit: "ml", step: 250, startDay: d("2026-11-01"))
        let map = entries(habit, ["2026-11-08": 2000, "2026-11-09": 1500])
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-10"), clock: clock) == 0)
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-09"), clock: clock) == 1)
        #expect(HabitRules.progress(habit, value: 500) == 0.25)
    }

    @Test func bestStreakFindsLongestRun() {
        let habit = Habit(name: "Read", startDay: d("2026-11-01"))
        let map = entries(habit, ["2026-11-01": 1, "2026-11-02": 1, "2026-11-03": 1, "2026-11-04": 1, "2026-11-06": 1])
        #expect(HabitRules.bestStreak(habit, entries: map, today: d("2026-11-06"), clock: clock) == 4)
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-06"), clock: clock) == 1)
    }

    @Test func weeklyStreakCountsWeeks() {
        let habit = Habit(name: "Run", frequency: .timesPerWeek(2), startDay: d("2026-10-26"))
        let map = entries(habit, ["2026-10-27": 1, "2026-10-29": 1, "2026-11-03": 1, "2026-11-05": 1, "2026-11-10": 1])
        // Week of Nov 9 has one run so far: in progress, does not break.
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-11"), clock: clock) == 2)
        #expect(HabitRules.bestStreak(habit, entries: map, today: d("2026-11-11"), clock: clock) == 2)
        // Once that week ends unmet, the streak is broken.
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-17"), clock: clock) == 0)
    }

    @Test func quitHabitCountsCleanDays() {
        let habit = Habit(name: "No sweets", kind: .check, goal: .quit, target: 0, startDay: d("2026-11-01"))
        let map = entries(habit, ["2026-11-05": 1])
        // The 5th slipped; the 6th, 7th and today (8th, clean so far) follow it.
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-08"), clock: clock) == 3)
        #expect(HabitRules.bestStreak(habit, entries: map, today: d("2026-11-08"), clock: clock) == 4)
        #expect(HabitRules.totalSuccesses(habit, entries: map, today: d("2026-11-08"), clock: clock) == 7)
    }
}

@Suite struct RateTests {
    @Test func dailyRateIgnoresSkipsAndUnfinishedToday() {
        let habit = Habit(name: "Read", startDay: d("2026-11-01"))
        let map = entries(habit, ["2026-11-01": 1, "2026-11-02": 1, "2026-11-04": 1], skipped: ["2026-11-03"])
        // Days 1–4 expected minus the skip = 3, all done; today (5th) not done is excluded.
        #expect(HabitRules.completionRate(habit, entries: map, from: d("2026-11-01"), to: d("2026-11-05"), today: d("2026-11-05"), clock: clock) == 1)
        // On the 6th, the 5th counts as missed: 3 of 4.
        #expect(HabitRules.completionRate(habit, entries: map, from: d("2026-11-01"), to: d("2026-11-06"), today: d("2026-11-06"), clock: clock) == 0.75)
    }

    @Test func weeklyRateGivesPartialCredit() {
        let habit = Habit(name: "Run", frequency: .timesPerWeek(2), startDay: d("2026-11-02"))
        let map = entries(habit, ["2026-11-03": 1, "2026-11-10": 1, "2026-11-12": 1])
        // Week 1: 1 of 2, week 2: 2 of 2, week 3 (current, unmet) excluded.
        let rate = HabitRules.completionRate(habit, entries: map, from: d("2026-11-02"), to: d("2026-11-18"), today: d("2026-11-18"), clock: clock)
        #expect(rate == 0.75)
    }

    @Test func nothingExpectedGivesNil() {
        let habit = Habit(name: "Later", startDay: d("2026-12-01"))
        #expect(HabitRules.completionRate(habit, entries: [:], from: d("2026-11-01"), to: d("2026-11-10"), today: d("2026-11-10"), clock: clock) == nil)
    }
}

@Suite struct PlannerTests {
    @Test func quickLogTogglesChecksAndAddsSteps() {
        let check = Habit(name: "Gym", startDay: d("2026-11-01"))
        let done = QuickLog.apply(to: check, entry: nil, day: d("2026-11-02"))
        #expect(done.value == 1)
        #expect(QuickLog.apply(to: check, entry: done, day: d("2026-11-02")).value == 0)
        let water = Habit(name: "Water", kind: .count, target: 2000, step: 250, startDay: d("2026-11-01"))
        let once = QuickLog.apply(to: water, entry: nil, day: d("2026-11-02"))
        #expect(QuickLog.apply(to: water, entry: once, day: d("2026-11-02")).value == 500)
        #expect(QuickLog.complete(water, entry: once, day: d("2026-11-02")).value == 2000)
    }

    @Test func dayCompletionCountsDueHabits() {
        let a = Habit(name: "A", startDay: d("2026-11-01"))
        let b = Habit(name: "B", frequency: .weekdays([3]), startDay: d("2026-11-01")) // Tuesdays
        let c = Habit(name: "C", startDay: d("2026-11-01"), archived: true)
        let maps: [UUID: EntryMap] = [a.id: entries(a, ["2026-11-02": 1])]
        let monday = DayPlanner.completion(habits: [a, b, c], entries: maps, day: d("2026-11-02"), clock: clock)
        #expect(monday.done == 1 && monday.total == 1)
        let items = DayPlanner.items(habits: [a, b, c], entries: maps, day: d("2026-11-02"), today: d("2026-11-02"), clock: clock)
        #expect(items.map(\.habit.name) == ["A"])
        let all = DayPlanner.items(habits: [a, b, c], entries: maps, day: d("2026-11-02"), today: d("2026-11-02"), clock: clock, includeNotDue: true)
        #expect(all.map(\.habit.name).sorted() == ["A", "B"])
    }
}

@Suite struct PauseTests {
    private func daily(pauses: [HabitPause] = []) -> Habit {
        Habit(name: "Run", startDay: d("2026-11-01"), pauses: pauses)
    }

    @Test func pausedDaysAreNeutralForStreaksAndRates() {
        // Done 1–5, ill 6–9, done again 10.
        let habit = daily(pauses: [HabitPause(start: d("2026-11-06"), end: d("2026-11-09"), reason: .illness)])
        let done = Dictionary(uniqueKeysWithValues: ["01", "02", "03", "04", "05", "10"].map { ("2026-11-\($0)", 1.0) })
        let map = entries(habit, done)
        let today = d("2026-11-10")
        #expect(HabitRules.currentStreak(habit, entries: map, today: today, clock: clock) == 6)
        #expect(HabitRules.bestStreak(habit, entries: map, today: today, clock: clock) == 6)
        #expect(HabitRules.completionRate(habit, entries: map, from: habit.startDay, to: today, today: today, clock: clock) == 1)
        #expect(HabitRules.state(habit, entries: map, on: d("2026-11-07"), today: today, clock: clock) == .paused)
        #expect(!HabitRules.isDue(habit, entries: map, on: d("2026-11-07"), clock: clock))
        #expect(HabitRules.isDue(habit, entries: map, on: today, clock: clock))
    }

    @Test func openPauseCoversFutureDaysUntilResumed() {
        var habit = daily()
        habit.pause(from: d("2026-11-05"), to: nil, reason: .travel, note: "Trip")
        #expect(habit.isPaused(on: d("2026-11-30")))
        #expect(HabitRules.state(habit, entries: [:], on: d("2026-11-20"), today: d("2026-11-10"), clock: clock) == .paused)
        habit.resume(on: d("2026-11-10"))
        #expect(habit.pauses.count == 1)
        #expect(habit.pauses[0].end == d("2026-11-09"))
        #expect(!habit.isPaused(on: d("2026-11-10")))
    }

    @Test func resumingOnTheFirstPausedDayRemovesThePause() {
        var habit = daily()
        habit.pause(from: d("2026-11-10"), to: nil, reason: .injury, note: "")
        habit.resume(on: d("2026-11-10"))
        #expect(habit.pauses.isEmpty)
    }

    @Test func newPauseReplacesTheOpenOne() {
        var habit = daily()
        habit.pause(from: d("2026-11-03"), to: d("2026-11-04"), reason: .illness, note: "")
        habit.pause(from: d("2026-11-10"), to: nil, reason: .travel, note: "")
        habit.pause(from: d("2026-11-12"), to: d("2026-11-15"), reason: .injury, note: "")
        #expect(habit.pauses.map(\.reason) == [.illness, .injury])
    }

    @Test func pausedQuitDaysAreNotCleanDays() {
        let habit = Habit(name: "Sweets", goal: .quit, target: 0, startDay: d("2026-11-01"),
                          pauses: [HabitPause(start: d("2026-11-03"), end: d("2026-11-04"))])
        #expect(HabitRules.totalSuccesses(habit, entries: [:], today: d("2026-11-05"), clock: clock) == 3)
    }

    @Test func pausedWeekDoesNotBreakWeeklyStreak() {
        // 2 per week; week of 9 Nov paused, other weeks met.
        let habit = Habit(name: "Gym", frequency: .timesPerWeek(2), startDay: d("2026-11-02"),
                          pauses: [HabitPause(start: d("2026-11-09"), end: d("2026-11-15"))])
        let map = entries(habit, ["2026-11-02": 1, "2026-11-04": 1, "2026-11-16": 1, "2026-11-18": 1])
        #expect(HabitRules.currentStreak(habit, entries: map, today: d("2026-11-20"), clock: clock) == 2)
        #expect(HabitRules.completionRate(habit, entries: map, from: habit.startDay, to: d("2026-11-20"), today: d("2026-11-20"), clock: clock) == 1)
    }

    @Test func habitsWithoutPausesStillDecode() throws {
        let json = #"{"id":"6F1C2E2A-0000-4000-8000-000000000001","name":"Old","startDay":"2026-11-01"}"#
        let habit = try JSONDecoder().decode(Habit.self, from: Data(json.utf8))
        #expect(habit.pauses.isEmpty)
    }
}
