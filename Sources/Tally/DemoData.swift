#if DEBUG
import Foundation
import TallyCore

/// Sample habits with six weeks of history, loaded with the `-tallySeedDemo YES` launch
/// argument (DEBUG only) when there are no habits yet. For simulator checks and screenshots.
@MainActor
enum DemoData {
    static func seed(into model: TallyModel) {
        let clock = model.clock
        let today = model.today
        let start = today.adding(days: -42, calendar: clock.calendar)
        let health = HabitGroup(name: L("tally.demo.health"), sortOrder: 0)
        let mind = HabitGroup(name: L("tally.demo.mind"), sortOrder: 1)
        let habits = [
            Habit(name: L("tally.demo.measure"), notes: L("tally.demo.measureNotes"), icon: "⚖️", color: "#FF5C74", groupID: health.id,
                  timeOfDay: .morning, reminders: [Reminder(hour: 6, minute: 45)], startDay: start, sortOrder: 0),
            Habit(name: L("tally.demo.face"), icon: "🫧", color: "#4D7CFE", groupID: health.id, kind: .count, target: 2,
                  frequency: .daily, timeOfDay: .morning, startDay: start, sortOrder: 1),
            Habit(name: L("tally.demo.supplements"), notes: L("tally.demo.supplementsNotes"), icon: "💊", color: "#8E9AAF",
                  groupID: health.id, startDay: start, sortOrder: 2),
            Habit(name: L("tally.demo.water"), notes: L("tally.demo.waterNotes"), icon: "💧", color: "#38B6FF", groupID: health.id,
                  kind: .count, target: 2000, unit: L("tally.unit.ml"), step: 250, startDay: start, sortOrder: 3),
            Habit(name: L("tally.demo.core"), icon: "🧘", color: "#FF8A5B", groupID: health.id, kind: .duration, target: 600, step: 300,
                  frequency: .timesPerWeek(4), startDay: start,
                  pauses: [HabitPause(start: today.adding(days: -3, calendar: clock.calendar), reason: .injury, note: L("tally.demo.pauseNote"))],
                  sortOrder: 4),
            Habit(name: L("tally.demo.learn"), notes: L("tally.demo.learnNotes"), icon: "📚", color: "#F5D547", groupID: mind.id,
                  timeOfDay: .evening, startDay: start, sortOrder: 5),
            Habit(name: L("tally.demo.noSweets"), icon: "🍬", color: "#F062C0", goal: .quit, target: 0, startDay: start, sortOrder: 6),
        ]
        var entries: [Entry] = []
        var seed: UInt64 = 42
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 33) / Double(1 << 31)
        }
        for day in clock.days(from: start, to: today.adding(days: -1, calendar: clock.calendar)) {
            for (index, habit) in habits.enumerated() {
                let chance = [0.85, 0.7, 0.9, 0.75, 0.55, 0.8, 0.12][index]
                let roll = random()
                if habit.goal == .quit {
                    if roll < chance { entries.append(Entry(habitID: habit.id, day: day, value: 1)) }
                    continue
                }
                if roll > 0.97 {
                    entries.append(Entry(habitID: habit.id, day: day, skipped: true))
                } else if roll < chance {
                    entries.append(Entry(habitID: habit.id, day: day, value: habit.kind == .check ? 1 : habit.target))
                } else if habit.kind != .check, roll < chance + 0.15 {
                    entries.append(Entry(habitID: habit.id, day: day, value: habit.step * 2))
                }
            }
        }
        entries.append(Entry(habitID: habits[1].id, day: today, value: 1))
        entries.append(Entry(habitID: habits[3].id, day: today, value: 750))
        entries.append(Entry(habitID: habits[5].id, day: today, value: 1, note: L("tally.demo.note")))
        model.seed(habits: habits, groups: [health, mind], entries: entries)
    }
}
#endif
