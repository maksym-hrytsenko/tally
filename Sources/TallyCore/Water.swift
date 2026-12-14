import Foundation

/// Water shared with other apps of the Pocket hub (NutriPlan's drinks). One count habit is the
/// water habit: what the other apps logged is added to its day value, and Tally publishes only
/// its own part (the value without that), so nothing is counted twice.
public enum WaterLink {
    /// Millilitres in one unit of the habit; nil when the unit is not a volume Tally knows.
    public static func mlPerUnit(_ habit: Habit) -> Double? {
        guard habit.kind == .count else { return nil }
        let unit = habit.unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch unit {
        case "ml", "мл": return 1
        case "l", "л", "litre", "liter", "литр", "літр": return 1000
        case "": return habit.target >= 100 ? 1 : nil
        default:
            if ["склян", "стакан", "glass", "cup", "чаш"].contains(where: unit.hasPrefix) { return 250 }
            return nil
        }
    }

    /// A habit that looks like "drink water", picked when the user has not chosen one.
    public static func isCandidate(_ habit: Habit) -> Bool {
        guard !habit.archived, habit.goal == .build, mlPerUnit(habit) != nil else { return false }
        let name = habit.name.lowercased()
        return habit.icon == "💧" || ["вод", "water", "пити", "пить"].contains(where: name.contains)
    }

    /// The day value after the other apps' amount changed from `oldML` to `newML`.
    public static func merged(value: Double, oldML: Double, newML: Double, mlPerUnit: Double) -> Double {
        max(0, value + (newML - oldML) / mlPerUnit)
    }

    /// Tally's own part of the day value, in millilitres.
    public static func ownML(value: Double, syncedML: Double, mlPerUnit: Double) -> Double {
        max(0, value * mlPerUnit - syncedML)
    }
}

/// Which habit is the water habit and how much of each day's value came from other apps.
/// Kept in the database (`meta`), next to the entries it describes.
public struct WaterSyncState: Codable, Equatable, Sendable {
    public static let metaKey = "water.sync"
    /// Value of `habit` when the user turned the link off.
    public static let none = "none"

    /// "" (pick automatically), `none`, or the habit id.
    public var habit: String
    /// Day key → millilitres from other apps already added to that day's entry.
    public var synced: [String: Double]
    /// First day that is shared (the day the link started). Earlier days stay as they were:
    /// water logged in both apps before then would otherwise count twice.
    public var since: String

    public init(habit: String = "", synced: [String: Double] = [:], since: String = "") {
        self.habit = habit
        self.synced = synced
        self.since = since
    }

    public static func decode(_ text: String?) -> WaterSyncState {
        guard let data = text?.data(using: .utf8), let state = try? JSONDecoder().decode(Self.self, from: data) else { return .init() }
        return state
    }

    public func encoded() -> String {
        String(decoding: (try? JSONEncoder().encode(self)) ?? Data("{}".utf8), as: UTF8.self)
    }
}
