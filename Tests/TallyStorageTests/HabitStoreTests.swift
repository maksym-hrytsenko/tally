import Foundation
import Testing
import TallyCore
@testable import TallyStorage

@Suite struct HabitStoreTests {
    private func makeStore() throws -> HabitStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tally-tests-\(UUID().uuidString)")
        return try HabitStore(directory: directory)
    }

    private let day = Day(key: "2026-11-02")!

    @Test func savesHabitsEntriesAndGroups() throws {
        let store = try makeStore()
        let group = HabitGroup(name: "Health")
        try store.save(group)
        var habit = Habit(name: "Water", groupID: group.id, kind: .count, target: 2000, startDay: day)
        try store.save(habit)
        try store.save(Entry(habitID: habit.id, day: day, value: 750))
        habit.name = "Drink water"
        try store.save(habit)
        #expect(try store.habits().map(\.name) == ["Drink water"])
        #expect(try store.entry(habitID: habit.id, day: day)?.value == 750)
        #expect(try store.entryMaps()[habit.id]?[day]?.value == 750)
        try store.deleteGroup(group.id)
        #expect(try store.habit(habit.id)?.groupID == nil)
    }

    @Test func emptyEntryRemovesRow() throws {
        let store = try makeStore()
        let habit = Habit(name: "Gym", startDay: day)
        try store.save(habit)
        try store.save(Entry(habitID: habit.id, day: day, value: 1))
        try store.save(Entry(habitID: habit.id, day: day))
        #expect(try store.entries().isEmpty)
    }

    @Test func revisionGrowsOnChanges() throws {
        let store = try makeStore()
        let before = store.revision
        try store.save(Habit(name: "A", startDay: day))
        #expect(store.revision > before)
    }

    @Test func secondConnectionSeesChanges() throws {
        let store = try makeStore()
        let other = try HabitStore(directory: store.url.deletingLastPathComponent())
        let habit = Habit(name: "Shared", startDay: day)
        try store.save(habit)
        try other.save(QuickLog.apply(to: habit, entry: nil, day: day))
        #expect(try store.entry(habitID: habit.id, day: day)?.value == 1)
    }

    @Test func restoreReplacesEverything() throws {
        let store = try makeStore()
        try store.save(Habit(name: "Old", startDay: day))
        let fresh = Habit(name: "New", startDay: day)
        try store.restore(Backup(habits: [fresh], groups: [], entries: [Entry(habitID: fresh.id, day: day, value: 1)]))
        #expect(try store.habits().map(\.name) == ["New"])
        #expect(try store.entries().count == 1)
    }

    @Test func csvImportMatchesAndCreatesHabits() throws {
        let store = try makeStore()
        let existing = Habit(name: "Read", kind: .count, startDay: day)
        try store.save(existing)
        let rows = [
            CSVRow(day: day, habit: "read", kind: .count, value: 10),
            CSVRow(day: day, habit: "Water", kind: .check, value: 1500, unit: "ml"),
        ]
        let result = try store.importCSV(rows)
        #expect(result.habits == 1)
        let water = try #require(try store.habits().first { $0.name == "Water" })
        #expect(water.kind == .count && water.unit == "ml")
        #expect(try store.entry(habitID: existing.id, day: day)?.value == 10)
    }

    @Test func reorderKeepsOrder() throws {
        let store = try makeStore()
        let a = Habit(name: "A", startDay: day, sortOrder: 0)
        let b = Habit(name: "B", startDay: day, sortOrder: 1)
        try store.save(a)
        try store.save(b)
        try store.reorder([b.id, a.id])
        #expect(try store.habits().map(\.name) == ["B", "A"])
    }

    @Test func sharedSettingsRoundTrip() throws {
        let store = try makeStore()
        let settings = SharedSettings(clock: DayClock(weekStart: 1, dayEndHour: 3), language: .ru, linkScheme: "tally")
        settings.save(to: store)
        #expect(SharedSettings.load(from: store) == settings)
        #expect(settings.link("habit/x").absoluteString == "tally://tally/habit/x")
    }

    @Test func backupManagerKeepsRecentFiles() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tally-backups-\(UUID().uuidString)")
        let manager = BackupManager(storageDirectory: directory)
        for index in 0..<(BackupManager.keep + 3) {
            try manager.write(Backup(habits: [], groups: [], entries: []), name: "b\(index).json", day: day)
        }
        #expect(manager.list().count == BackupManager.keep)
    }
}
