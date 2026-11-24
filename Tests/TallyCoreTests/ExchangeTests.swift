import Foundation
import Testing
@testable import TallyCore

@Suite struct ExchangeTests {
    @Test func backupRoundTrips() throws {
        let day = Day(key: "2026-11-02")!
        let habit = Habit(name: "Water", icon: "💧", kind: .count, target: 2000, unit: "ml",
                          frequency: .weekdays([2, 4]), reminders: [Reminder(hour: 9, minute: 30, weekdays: [2])], startDay: day)
        let backup = Backup(habits: [habit], groups: [HabitGroup(name: "Health")],
                            entries: [Entry(habitID: habit.id, day: day, value: 1500, note: "ok")],
                            settings: ["weekStart": "2"], exportedAt: Date(timeIntervalSince1970: 1_800_000_000))
        let decoded = try Backup.decode(try backup.encoded())
        #expect(decoded.habits.first?.frequency == .weekdays([2, 4]))
        #expect(decoded.habits.first?.reminders.first?.minute == 30)
        #expect(decoded.entries.first?.value == 1500)
        #expect(decoded.groups.first?.name == "Health")
    }

    @Test func rejectsForeignJSON() {
        #expect(throws: Backup.Failure.notABackup) { try Backup.decode(Data(#"{"a":1}"#.utf8)) }
        #expect(throws: Backup.Failure.newerVersion(9)) {
            try Backup.decode(Data(#"{"format":"tally-backup","version":9}"#.utf8))
        }
    }

    @Test func oldHabitJSONGetsDefaults() throws {
        let json = #"{"id":"8C7E5B2A-1D3F-4A5B-9C8D-7E6F5A4B3C2D","name":"X","startDay":"2026-11-01"}"#
        let habit = try JSONDecoder().decode(Habit.self, from: Data(json.utf8))
        #expect(habit.kind == .check && habit.frequency == .daily && habit.reminders.isEmpty)
    }

    @Test func csvRoundTripsWithQuotes() throws {
        let day = Day(key: "2026-11-02")!
        let habit = Habit(name: "Read, slowly", kind: .count, unit: "pages", startDay: day)
        let csv = CSVExchange.export(habits: [habit], entries: [
            Entry(habitID: habit.id, day: day, value: 12.5, note: "a \"good\" one\nsecond line"),
            Entry(habitID: habit.id, day: day.adding(days: 1), skipped: true),
        ])
        let rows = try CSVExchange.parse(csv)
        #expect(rows.count == 2)
        #expect(rows[0].habit == "Read, slowly")
        #expect(rows[0].value == 12.5)
        #expect(rows[0].note == "a \"good\" one\nsecond line")
        #expect(rows[1].skipped)
    }

    @Test func csvReportsProblems() {
        #expect(throws: CSVExchange.Failure.missingColumns(["value"])) { try CSVExchange.parse("date,habit\n2026-11-01,A\n") }
        #expect(throws: CSVExchange.Failure.badLine(3)) { try CSVExchange.parse("date,habit,value\n2026-11-01,A,1\nnope,A,1\n") }
    }
}

@Suite struct LocalizationTests {
    private func keys(_ code: String) throws -> Set<String> {
        let url = try #require(Bundle.module.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: code))
        let dictionary = try #require(NSDictionary(contentsOf: url) as? [String: String])
        return Set(dictionary.keys)
    }

    @Test func localizationIsComplete() throws {
        let uk = try keys("uk")
        #expect(uk.count > 100)
        #expect(try keys("ru") == uk)
        #expect(try keys("en") == uk)
    }

    @Test func pluralCategories() {
        #expect(Localization.pluralCategory(1, code: "uk") == "one")
        #expect(Localization.pluralCategory(3, code: "uk") == "few")
        #expect(Localization.pluralCategory(11, code: "uk") == "many")
        #expect(Localization.pluralCategory(22, code: "ru") == "few")
        #expect(Localization.pluralCategory(2, code: "en") == "other")
    }

    @Test func languageSwitchesAtRuntime() {
        Localization.setLanguage(.en)
        #expect(L("tally.tab.today") == "Today")
        #expect(LPlural("tally.plural.days", 5) == "5 days")
        Localization.setLanguage(.uk)
        #expect(L("tally.tab.today") == "Сьогодні")
        #expect(LPlural("tally.plural.days", 2) == "2 дні")
        Localization.setLanguage(.system)
    }
}
