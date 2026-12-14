import Foundation
import Testing
@testable import TallyCore

@Suite struct WaterLinkTests {
    private let start = Day(key: "2026-11-02")!

    private func habit(_ name: String, icon: String = "✅", unit: String, target: Double = 2000, kind: HabitKind = .count) -> Habit {
        Habit(name: name, icon: icon, kind: kind, target: target, unit: unit, startDay: start)
    }

    @Test func unitsInMillilitres() {
        #expect(WaterLink.mlPerUnit(habit("Water", unit: "ml")) == 1)
        #expect(WaterLink.mlPerUnit(habit("Вода", unit: "л", target: 2)) == 1000)
        #expect(WaterLink.mlPerUnit(habit("Вода", unit: "склянки", target: 8)) == 250)
        #expect(WaterLink.mlPerUnit(habit("Read", unit: "pages", target: 20)) == nil)
        #expect(WaterLink.mlPerUnit(habit("Water", unit: "", target: 8)) == nil)
        #expect(WaterLink.mlPerUnit(habit("Water", unit: "ml", kind: .check)) == nil)
    }

    @Test func candidatesLookLikeWater() {
        #expect(WaterLink.isCandidate(habit("Пити воду", unit: "мл")))
        #expect(WaterLink.isCandidate(habit("Hydrate", icon: "💧", unit: "ml")))
        #expect(!WaterLink.isCandidate(habit("Juice", unit: "ml")))
        var quit = habit("Вода", unit: "ml")
        quit.goal = .quit
        #expect(!WaterLink.isCandidate(quit))
    }

    @Test func mergeAddsOnlyTheChangeAndOwnPartExcludesIt() {
        // Tally has 500 ml, NutriPlan logs 750 ml, then edits it down to 250 ml.
        var value = WaterLink.merged(value: 500, oldML: 0, newML: 750, mlPerUnit: 1)
        #expect(value == 1250)
        #expect(WaterLink.ownML(value: value, syncedML: 750, mlPerUnit: 1) == 500)
        value = WaterLink.merged(value: value, oldML: 750, newML: 250, mlPerUnit: 1)
        #expect(value == 750)
        #expect(WaterLink.ownML(value: value, syncedML: 250, mlPerUnit: 1) == 500)
        // Litres: 1.5 l in Tally + 500 ml elsewhere.
        #expect(WaterLink.merged(value: 1.5, oldML: 0, newML: 500, mlPerUnit: 1000) == 2)
        #expect(WaterLink.ownML(value: 2, syncedML: 500, mlPerUnit: 1000) == 1500)
        // Never below zero.
        #expect(WaterLink.merged(value: 100, oldML: 750, newML: 0, mlPerUnit: 1) == 0)
    }

    @Test func syncStateRoundTripsAndToleratesGarbage() {
        let state = WaterSyncState(habit: "abc", synced: ["2026-12-14": 500], since: "2026-12-14")
        #expect(WaterSyncState.decode(state.encoded()) == state)
        #expect(WaterSyncState.decode(nil) == WaterSyncState())
        #expect(WaterSyncState.decode("not json") == WaterSyncState())
    }
}
