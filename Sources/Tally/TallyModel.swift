import Foundation
import Observation
import SwiftUI
import UIKit
import WidgetKit
import PocketKit
import TallyCore
import TallyStorage

/// The tabs of the root view.
enum TallyTab: Hashable {
    case today, habits, stats, settings
}

/// State of the running module: data from `HabitStore`, settings from `context.defaults`,
/// navigation requested by routes, running timers. One instance per app run (`TallyRuntime`).
@MainActor
@Observable
final class TallyModel {
    let context: ModuleContext
    @ObservationIgnored private(set) var store: HabitStore?
    @ObservationIgnored let backups: BackupManager
    @ObservationIgnored private lazy var reminders = ReminderScheduler(model: self)
    @ObservationIgnored private var lastRevision = -1

    private(set) var habits: [Habit] = []
    private(set) var groups: [HabitGroup] = []
    private(set) var entries: [UUID: EntryMap] = [:]
    private(set) var storageError: String?
    /// Set by `syncWater`: the habit linked to the water of other apps.
    private(set) var waterHabitID: UUID?
    /// The data lives where the widgets can read it.
    private(set) var isShared = false

    // Settings (mirrored in context.defaults; the hub's settings screen writes there too).
    var theme: AppTheme = .dark { didSet { persist(SettingKey.theme, theme.rawValue) } }
    var language: AppLanguage = .system {
        didSet {
            Localization.setLanguage(language)
            persist(SettingKey.language, language.rawValue)
            syncSharedSettings()
        }
    }
    var weekStart = 2 { didSet { persist(SettingKey.weekStart, weekStart); syncSharedSettings() } }
    var dayEndHour = 0 { didSet { persist(SettingKey.dayEndHour, dayEndHour); syncSharedSettings() } }
    var remindersEnabled = true {
        didSet {
            persist(SettingKey.remindersEnabled, remindersEnabled)
            if !isLoadingSettings { scheduleReminders() }
        }
    }
    /// Daily notification at `eveningCheckHour` to check that everything is logged.
    var eveningCheck = true {
        didSet {
            persist(SettingKey.eveningCheck, eveningCheck)
            if !isLoadingSettings { scheduleReminders() }
        }
    }
    var eveningCheckHour = 22 {
        didSet {
            persist(SettingKey.eveningCheckHour, eveningCheckHour)
            if !isLoadingSettings { scheduleReminders() }
        }
    }
    var showNotDue = false { didSet { persist(SettingKey.showNotDue, showNotDue) } }
    var groupFilter: UUID? { didSet { persist(SettingKey.groupFilter, groupFilter?.uuidString ?? "") } }

    // Navigation.
    var tab: TallyTab = .today
    var selectedDay: Day
    var openedHabit: Habit?
    var timerHabit: Habit?
    var editorRequest: EditorRequest?
    /// Shown as a transient banner (errors, import results).
    var toast: String?

    /// Running timers: habit id → (day, start moment). Persisted so they survive closing the app.
    var timers: [UUID: RunningTimer] = [:] { didSet { saveTimers() } }

    @ObservationIgnored private var isLoadingSettings = false

    struct EditorRequest: Identifiable {
        let id = UUID()
        var habit: Habit?
    }

    struct RunningTimer: Codable, Equatable {
        var day: Day
        var startedAt: Date
    }

    init(context: ModuleContext) {
        self.context = context
        let fallback = context.storageDirectory
        let directory = StorageLocation.dataDirectory(fallback: fallback)
        backups = BackupManager(storageDirectory: directory)
        isShared = StorageLocation.sharedDirectory != nil
        selectedDay = DayClock().today()
        loadSettings()
        do {
            store = try HabitStore(directory: directory)
        } catch {
            storageError = error.localizedDescription
        }
        selectedDay = clock.today()
        syncSharedSettings()
        reload()
        context.measures.onOthersChange { [weak self] measure in
            if measure == .waterML { self?.syncWater() }
        }
        #if DEBUG
        if let theme = UserDefaults.standard.string(forKey: "tallyTheme").flatMap(AppTheme.init(rawValue:)) {
            self.theme = theme
        }
        if let language = UserDefaults.standard.string(forKey: "tallyLanguage").flatMap(AppLanguage.init(rawValue:)) {
            self.language = language
        }
        if UserDefaults.standard.bool(forKey: "tallySeedDemo"), habits.isEmpty {
            DemoData.seed(into: self)
        }
        if let name = UserDefaults.standard.string(forKey: "tallyMergeHabits") {
            mergeHabits(fileNamed: name)
        }
        #endif
    }

    #if DEBUG
    /// `-tallyMergeHabits <file>`: adds the habits of a backup file lying in the App Group's
    /// `Library/Caches` (where `devicectl` can copy it) that are not here yet, matched by name,
    /// with their entries. Nothing existing is replaced; the file is deleted afterwards.
    private func mergeHabits(fileNamed name: String) {
        guard let group = StorageLocation.appGroupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else { return }
        let url = container.appendingPathComponent("Library/Caches", isDirectory: true).appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url), let backup = try? Backup.decode(data) else { return }
        let known = Set(habits.map { $0.name.lowercased() })
        let added = backup.habits.filter { !known.contains($0.name.lowercased()) }
        let ids = Set(added.map(\.id))
        let base = (habits.map(\.sortOrder).max() ?? -1) + 1
        perform { store in
            for (index, habit) in added.enumerated() {
                var habit = habit
                habit.sortOrder = base + index
                try store.save(habit)
            }
            for entry in backup.entries where ids.contains(entry.habitID) { try store.save(entry) }
        }
        try? FileManager.default.removeItem(at: url)
        toast = L("tally.data.restored", added.count)
    }
    #endif

    #if DEBUG
    /// Writes straight to the store (demo data for simulator checks and screenshots).
    func seed(habits: [Habit], groups: [HabitGroup], entries: [Entry]) {
        perform { store in
            for group in groups { try store.save(group) }
            for habit in habits { try store.save(habit) }
            for entry in entries { try store.save(entry) }
        }
    }
    #endif

    var clock: DayClock { DayClock(weekStart: weekStart, dayEndHour: dayEndHour) }
    var today: Day { clock.today() }

    // MARK: - Settings

    private func loadSettings() {
        isLoadingSettings = true
        defer { isLoadingSettings = false }
        let defaults = context.defaults
        defaults.register(defaults: TallyModule.settingDefaults)
        theme = AppTheme(rawValue: defaults.string(forKey: SettingKey.theme) ?? "") ?? .dark
        language = AppLanguage(rawValue: defaults.string(forKey: SettingKey.language) ?? "") ?? .system
        weekStart = defaults.integer(forKey: SettingKey.weekStart)
        dayEndHour = defaults.integer(forKey: SettingKey.dayEndHour)
        remindersEnabled = defaults.bool(forKey: SettingKey.remindersEnabled)
        eveningCheck = defaults.bool(forKey: SettingKey.eveningCheck)
        eveningCheckHour = defaults.integer(forKey: SettingKey.eveningCheckHour)
        showNotDue = defaults.bool(forKey: SettingKey.showNotDue)
        groupFilter = defaults.string(forKey: SettingKey.groupFilter).flatMap(UUID.init(uuidString:))
        timers = (defaults.data(forKey: "tally.timers")).flatMap { try? JSONDecoder().decode([UUID: RunningTimer].self, from: $0) } ?? [:]
    }

    /// Picks up values changed in the hub's settings screen.
    func refreshSettingsFromDefaults() {
        let defaults = context.defaults
        let newTheme = AppTheme(rawValue: defaults.string(forKey: SettingKey.theme) ?? "") ?? .dark
        let newLanguage = AppLanguage(rawValue: defaults.string(forKey: SettingKey.language) ?? "") ?? .system
        if newTheme != theme { theme = newTheme }
        if newLanguage != language { language = newLanguage }
        if defaults.integer(forKey: SettingKey.weekStart) != weekStart { weekStart = defaults.integer(forKey: SettingKey.weekStart) }
        if defaults.integer(forKey: SettingKey.dayEndHour) != dayEndHour { dayEndHour = defaults.integer(forKey: SettingKey.dayEndHour) }
        if defaults.bool(forKey: SettingKey.remindersEnabled) != remindersEnabled { remindersEnabled = defaults.bool(forKey: SettingKey.remindersEnabled) }
        if defaults.bool(forKey: SettingKey.eveningCheck) != eveningCheck { eveningCheck = defaults.bool(forKey: SettingKey.eveningCheck) }
        if defaults.integer(forKey: SettingKey.eveningCheckHour) != eveningCheckHour { eveningCheckHour = defaults.integer(forKey: SettingKey.eveningCheckHour) }
    }

    private func persist(_ key: String, _ value: Any) {
        guard !isLoadingSettings else { return }
        context.defaults.set(value, forKey: key)
    }

    private func saveTimers() {
        guard !isLoadingSettings else { return }
        context.defaults.set(try? JSONEncoder().encode(timers), forKey: "tally.timers")
    }

    private func syncSharedSettings() {
        guard !isLoadingSettings, let store else { return }
        let scheme = (Bundle.main.object(forInfoDictionaryKey: "PocketLinkScheme") as? String) ?? ModuleLink.scheme
        let settings = SharedSettings(clock: clock, language: language, linkScheme: scheme)
        if SharedSettings.load(from: store) != settings {
            settings.save(to: store)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    // MARK: - Data

    /// Re-reads everything when another process (a widget button, a notification
    /// action) changed the database.
    func reload(force: Bool = false) {
        guard let store else { return }
        let revision = store.revision
        guard force || revision != lastRevision else { return }
        lastRevision = revision
        do {
            habits = try store.habits()
            groups = try store.groups()
            entries = try store.entryMaps()
        } catch {
            storageError = error.localizedDescription
        }
    }

    /// Called whenever the app becomes active (hub `onRefresh`, standalone scene phase).
    func refresh() async {
        refreshSettingsFromDefaults()
        let wasToday = selectedDay
        reload()
        syncWater()
        if wasToday < today, wasToday == clock.day(for: Date().addingTimeInterval(-86_400)) {
            selectedDay = today
        }
        backupIfNeeded()
        await reminders.reschedule()
    }

    private func changed() {
        if let store { lastRevision = store.revision }
        syncWater()
        WidgetCenter.shared.reloadAllTimelines()
        scheduleReminders()
    }

    // MARK: - Water shared with other apps

    /// The habit that takes the water logged in other apps of the hub (NutriPlan), if any.
    var waterHabit: Habit? {
        waterHabitID.flatMap { id in habits.first { $0.id == id } }
    }

    /// Habits that can take the shared water (amounts in ml, l or glasses).
    var waterHabitChoices: [Habit] {
        activeHabits.filter { $0.goal == .build && WaterLink.mlPerUnit($0) != nil }
    }

    private func resolveWaterHabit(_ saved: String) -> Habit? {
        if saved == WaterSyncState.none { return nil }
        if let id = UUID(uuidString: saved), let habit = habits.first(where: { $0.id == id }),
           !habit.archived, WaterLink.mlPerUnit(habit) != nil {
            return habit
        }
        return activeHabits.first(where: WaterLink.isCandidate)
    }

    /// Chooses the water habit (nil turns the link off).
    func setWaterHabit(_ habit: Habit?) {
        syncWater(choice: habit?.id.uuidString ?? WaterSyncState.none)
    }

    /// Adds the water the other apps logged to the water habit (only the change since the last
    /// sync) and publishes Tally's own part. Runs on launch, on activation, after every change
    /// and when another app logs water.
    /// `choice` is a new user choice (habit id or `WaterSyncState.none`); nil keeps the current one.
    func syncWater(choice: String? = nil) {
        guard let store else { return }
        let measures = context.measures
        var state = WaterSyncState.decode(store.meta(WaterSyncState.metaKey))
        let choice = choice ?? state.habit
        let habit = resolveWaterHabit(choice)
        var changedEntries = false

        // The link moved to another habit or was turned off: take the old shares back out.
        if !state.synced.isEmpty, state.habit != habit?.id.uuidString {
            if let old = UUID(uuidString: state.habit).flatMap({ id in habits.first { $0.id == id } }),
               let perUnit = WaterLink.mlPerUnit(old) {
                for (key, ml) in state.synced {
                    guard let day = Day(key: key), var entry = try? store.entry(habitID: old.id, day: day) else { continue }
                    entry.value = WaterLink.merged(value: entry.value, oldML: ml, newML: 0, mlPerUnit: perUnit)
                    entry.updatedAt = Date()
                    try? store.save(entry)
                    changedEntries = true
                }
            }
            state.synced = [:]
            state.since = ""
        }
        state.habit = choice == WaterSyncState.none ? WaterSyncState.none : (habit?.id.uuidString ?? "")

        guard let habit, let perUnit = WaterLink.mlPerUnit(habit) else {
            state.since = ""
            waterHabitID = nil
            try? store.setMeta(WaterSyncState.metaKey, state.encoded())
            for key in measures.ownDays(.waterML) { measures.setOwn(0, for: .waterML, day: key) }
            if changedEntries { afterWaterSync() }
            return
        }

        waterHabitID = habit.id
        if state.since.isEmpty { state.since = today.key }
        let since = max(state.since, habit.startDay.key)

        // Other apps → the habit's entries.
        for key in Set(measures.othersDays(.waterML)).union(state.synced.keys) {
            guard key >= since, let day = Day(key: key), day <= today else { continue }
            let newML = measures.others(.waterML, day: key)
            let oldML = state.synced[key] ?? 0
            guard abs(newML - oldML) >= 0.5 else { continue }
            var entry = (try? store.entry(habitID: habit.id, day: day)) ?? Entry(habitID: habit.id, day: day)
            entry.value = WaterLink.merged(value: entry.value, oldML: oldML, newML: newML, mlPerUnit: perUnit)
            entry.updatedAt = Date()
            guard (try? store.save(entry)) != nil else { continue }
            state.synced[key] = newML > 0 ? newML : nil
            changedEntries = true
        }
        let oldest = today.adding(days: -SharedMeasureStore.keptDays, calendar: clock.calendar).key
        state.synced = state.synced.filter { $0.key >= oldest }
        try? store.setMeta(WaterSyncState.metaKey, state.encoded())

        // Tally's own part → the other apps.
        let from = today.adding(days: -30, calendar: clock.calendar)
        let map = (try? store.entryMaps(from: from))?[habit.id] ?? [:]
        var published = Set<String>()
        for (day, entry) in map where day.key >= since {
            measures.setOwn(WaterLink.ownML(value: entry.value, syncedML: state.synced[day.key] ?? 0, mlPerUnit: perUnit),
                            for: .waterML, day: day.key)
            published.insert(day.key)
        }
        for key in measures.ownDays(.waterML) where !published.contains(key) {
            measures.setOwn(0, for: .waterML, day: key)
        }
        if changedEntries { afterWaterSync() }
    }

    private func afterWaterSync() {
        reload(force: true)
        WidgetCenter.shared.reloadAllTimelines()
        scheduleReminders()
    }

    @ObservationIgnored private var reminderTask: Task<Void, Never>?

    func scheduleReminders() {
        reminderTask?.cancel()
        reminderTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            await self?.reminders.reschedule()
        }
    }

    private func perform(_ action: (HabitStore) throws -> Void) {
        guard let store else { return }
        do {
            try action(store)
        } catch {
            toast = L("tally.error.save", error.localizedDescription)
        }
        reload(force: true)
        changed()
    }

    func entry(_ habit: Habit, on day: Day) -> Entry? {
        entries[habit.id]?[day]
    }

    func entryMap(_ habit: Habit) -> EntryMap {
        entries[habit.id] ?? [:]
    }

    var activeHabits: [Habit] { habits.filter { !$0.archived } }
    var archivedHabits: [Habit] { habits.filter(\.archived) }

    func filtered(_ list: [Habit]) -> [Habit] {
        guard let groupFilter else { return list }
        return list.filter { $0.groupID == groupFilter }
    }

    func items(on day: Day) -> [DayItem] {
        DayPlanner.items(habits: filtered(habits), entries: entries, day: day, today: today, clock: clock, includeNotDue: true)
    }

    func completion(on day: Day) -> (done: Int, total: Int) {
        DayPlanner.completion(habits: filtered(habits), entries: entries, day: day, clock: clock)
    }

    func group(_ id: UUID?) -> HabitGroup? {
        groups.first { $0.id == id }
    }

    // MARK: - Logging

    /// The tap on a card: toggles a check, adds a step, or opens the timer.
    func quickLog(_ habit: Habit, on day: Day) {
        guard day <= today else { return }
        if habit.kind == .duration, timers[habit.id] == nil, entry(habit, on: day)?.value ?? 0 == 0, day == today {
            timerHabit = habit
            return
        }
        let updated = QuickLog.apply(to: habit, entry: entry(habit, on: day), day: day)
        perform { try $0.save(updated) }
        if HabitRules.isSuccess(habit, entry: updated), habit.goal == .build {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } else {
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }

    func setValue(_ habit: Habit, on day: Day, value: Double, note: String? = nil) {
        var entry = entry(habit, on: day) ?? Entry(habitID: habit.id, day: day)
        entry.value = max(value, 0)
        entry.skipped = false
        if let note { entry.note = note }
        entry.updatedAt = Date()
        perform { try $0.save(entry) }
    }

    func add(_ delta: Double, to habit: Habit, on day: Day) {
        setValue(habit, on: day, value: (entry(habit, on: day)?.value ?? 0) + delta)
    }

    func complete(_ habit: Habit, on day: Day) {
        let updated = QuickLog.complete(habit, entry: entry(habit, on: day), day: day)
        perform { try $0.save(updated) }
    }

    func setSkipped(_ habit: Habit, on day: Day, _ skipped: Bool) {
        var entry = entry(habit, on: day) ?? Entry(habitID: habit.id, day: day)
        entry.skipped = skipped
        if skipped { entry.value = 0 }
        entry.updatedAt = Date()
        perform { try $0.save(entry) }
    }

    func setEntry(_ entry: Entry) {
        var entry = entry
        entry.updatedAt = Date()
        perform { try $0.save(entry) }
    }

    func setNote(_ habit: Habit, on day: Day, _ note: String) {
        var entry = entry(habit, on: day) ?? Entry(habitID: habit.id, day: day)
        entry.note = note
        entry.updatedAt = Date()
        perform { try $0.save(entry) }
    }

    func reset(_ habit: Habit, on day: Day) {
        let empty = Entry(habitID: habit.id, day: day, note: entry(habit, on: day)?.note ?? "")
        perform { try $0.save(empty) }
    }

    // MARK: - Timer

    func startTimer(_ habit: Habit, day: Day) {
        timers[habit.id] = RunningTimer(day: day, startedAt: Date())
    }

    /// Stops the timer and adds the elapsed time to the day it was started for.
    func stopTimer(_ habit: Habit) {
        guard let timer = timers.removeValue(forKey: habit.id) else { return }
        let elapsed = Date().timeIntervalSince(timer.startedAt).rounded()
        guard elapsed >= 1 else { return }
        add(elapsed, to: habit, on: timer.day)
    }

    func cancelTimer(_ habit: Habit) {
        timers.removeValue(forKey: habit.id)
    }

    // MARK: - Habits and groups

    func save(_ habit: Habit) {
        var habit = habit
        if !habits.contains(where: { $0.id == habit.id }) {
            habit.sortOrder = (habits.map(\.sortOrder).max() ?? -1) + 1
        }
        perform { try $0.save(habit) }
        if !habit.reminders.isEmpty {
            Task { _ = await context.notifier.requestAuthorization() }
        }
    }

    /// Puts the habit on hold for an objective reason; paused days are neutral (see `HabitRules`).
    func pause(_ habit: Habit, from start: Day, to end: Day?, reason: PauseReason, note: String) {
        var habit = habit
        habit.pause(from: start, to: end, reason: reason, note: note.trimmingCharacters(in: .whitespacesAndNewlines))
        perform { try $0.save(habit) }
    }

    /// Ends the current pause: from today the habit is expected again.
    func resume(_ habit: Habit) {
        var habit = habit
        habit.resume(on: today, calendar: clock.calendar)
        perform { try $0.save(habit) }
    }

    func removePause(_ pause: HabitPause, from habit: Habit) {
        var habit = habit
        habit.pauses.removeAll { $0.id == pause.id }
        perform { try $0.save(habit) }
    }

    func setArchived(_ habit: Habit, _ archived: Bool) {
        var habit = habit
        habit.archived = archived
        perform { try $0.save(habit) }
    }

    func delete(_ habit: Habit) {
        perform { try $0.deleteHabit(habit.id) }
        if openedHabit?.id == habit.id { openedHabit = nil }
    }

    func move(from source: IndexSet, to destination: Int, in list: [Habit]) {
        var ids = list.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        let rest = habits.map(\.id).filter { !ids.contains($0) }
        perform { try $0.reorder(ids + rest) }
    }

    func save(_ group: HabitGroup) {
        var group = group
        if !groups.contains(where: { $0.id == group.id }) {
            group.sortOrder = (groups.map(\.sortOrder).max() ?? -1) + 1
        }
        perform { try $0.save(group) }
    }

    func delete(_ group: HabitGroup) {
        if groupFilter == group.id { groupFilter = nil }
        perform { try $0.deleteGroup(group.id) }
    }

    // MARK: - Routes and notifications

    /// Deep links: "" or "today", "habit/<id>", "timer/<id>", "stats", "habits", "settings", "new".
    func open(route: String) {
        let parts = route.split(separator: "/").map(String.init)
        reload()
        switch parts.first ?? "" {
        case "habit":
            tab = .today
            openedHabit = parts.count > 1 ? habits.first { $0.id.uuidString == parts[1] } : nil
            #if DEBUG
            if parts.count > 1, parts[1] == "first" { openedHabit = activeHabits.first }
            #endif
        case "timer":
            tab = .today
            selectedDay = today
            timerHabit = parts.count > 1 ? habits.first { $0.id.uuidString == parts[1] } : nil
        case "stats": tab = .stats
        case "habits": tab = .habits
        case "settings": tab = .settings
        case "new":
            tab = .today
            editorRequest = EditorRequest(habit: nil)
        default:
            tab = .today
            selectedDay = today
        }
    }

    /// Notification buttons: "done" marks the habit done for that day, "snooze" reminds again in 10 minutes.
    func handleNotification(_ payload: [String: String]) async {
        reload(force: true)
        guard let action = payload[ModuleNotifier.actionKey],
              let id = payload["habit"].flatMap(UUID.init(uuidString:)),
              let habit = habits.first(where: { $0.id == id }) else { return }
        let day = payload["day"].flatMap(Day.init(key:)) ?? today
        switch action {
        case ReminderScheduler.doneAction:
            complete(habit, on: day)
        case ReminderScheduler.snoozeAction:
            await reminders.snooze(habit, day: day)
        default:
            break
        }
    }

    // MARK: - Export, import, backups

    var settingsSnapshot: [String: String] {
        [
            "theme": theme.rawValue, "language": language.rawValue, "weekStart": String(weekStart),
            "dayEndHour": String(dayEndHour), "remindersEnabled": remindersEnabled ? "1" : "0",
        ]
    }

    func makeBackup() -> Backup? {
        try? store?.backup(settings: settingsSnapshot)
    }

    func exportJSON() -> Data? {
        try? makeBackup()?.encoded()
    }

    func exportCSV() -> String {
        CSVExchange.export(habits: habits, entries: entries.values.flatMap(\.values))
    }

    /// Restores a backup; the current data is saved as a backup first.
    func restore(_ backup: Backup) {
        if let current = makeBackup() {
            _ = try? backups.write(current, name: "tally-before-restore-\(Int(Date().timeIntervalSince1970)).json", day: today)
        }
        perform { try $0.restore(backup) }
        isLoadingSettings = true
        if let value = backup.settings["theme"].flatMap(AppTheme.init(rawValue:)) { theme = value; context.defaults.set(value.rawValue, forKey: SettingKey.theme) }
        if let value = backup.settings["weekStart"].flatMap(Int.init) { weekStart = value; context.defaults.set(value, forKey: SettingKey.weekStart) }
        if let value = backup.settings["dayEndHour"].flatMap(Int.init) { dayEndHour = value; context.defaults.set(value, forKey: SettingKey.dayEndHour) }
        isLoadingSettings = false
        syncSharedSettings()
        toast = L("tally.data.restored", backup.habits.count)
    }

    func importFile(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            toast = L("tally.data.readFailed")
            return
        }
        if url.pathExtension.lowercased() == "csv" {
            do {
                let rows = try CSVExchange.parse(String(decoding: data, as: UTF8.self))
                var result = (entries: 0, habits: 0)
                perform { result = try $0.importCSV(rows) }
                toast = L("tally.data.csvImported", result.entries, result.habits)
            } catch CSVExchange.Failure.missingColumns(let columns) {
                toast = L("tally.data.csvColumns", columns.joined(separator: ", "))
            } catch CSVExchange.Failure.badLine(let line) {
                toast = L("tally.data.csvLine", line)
            } catch {
                toast = L("tally.data.readFailed")
            }
            return
        }
        do {
            restore(try Backup.decode(data))
        } catch Backup.Failure.newerVersion {
            toast = L("tally.data.newerVersion")
        } catch {
            toast = L("tally.data.notBackup")
        }
    }

    /// One automatic backup per day, made on the first refresh of the day.
    func backupIfNeeded() {
        guard context.defaults.string(forKey: SettingKey.lastBackupDay) != today.key, !habits.isEmpty,
              let backup = makeBackup() else { return }
        if (try? backups.write(backup, day: today)) != nil {
            context.defaults.set(today.key, forKey: SettingKey.lastBackupDay)
        }
    }

    func backupNow() {
        guard let backup = makeBackup() else { return }
        let stamp = Int(Date().timeIntervalSince1970)
        if (try? backups.write(backup, name: "tally-\(today.key)-\(stamp).json", day: today)) != nil {
            toast = L("tally.data.backupCreated")
        }
    }
}

/// Keeps the one model of the running module (created in `didLaunch` or by the first screen).
@MainActor
enum TallyRuntime {
    private static var models: [String: TallyModel] = [:]

    static func model(for context: ModuleContext) -> TallyModel {
        if let model = models[context.moduleID] { return model }
        let model = TallyModel(context: context)
        models[context.moduleID] = model
        return model
    }
}
