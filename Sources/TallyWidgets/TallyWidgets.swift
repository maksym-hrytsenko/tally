import AppIntents
import SwiftUI
import WidgetKit
import TallyCore
import TallyStorage

/// What the host's widget extension embeds. Pocket generates its extension from
/// `widgets.entry` in pocket-module.json; the standalone app has its own small bundle.
/// Conforming to `AppIntentsPackage` lets the host register the intents of the buttons.
public enum TallyWidgetsEntry: AppIntentsPackage {
    @WidgetBundleBuilder
    public static var widgets: some Widget {
        TodayWidget()
        LockScreenWidget()
    }
}

// MARK: - Timeline

struct WeekDay: Hashable {
    var day: Day
    var done: Int
    var total: Int
}

struct TodayEntry: TimelineEntry {
    var date: Date
    var day: Day
    var items: [DayItem]
    var week: [WeekDay]
    var settings: SharedSettings
    /// The app has no shared storage (host without an App Group) or no data yet.
    var problem: Problem?

    enum Problem { case noStorage, noHabits }

    var done: Int { items.filter { $0.isDue && $0.isSuccess }.count }
    var total: Int { items.filter(\.isDue).count }
    var dueItems: [DayItem] { items.filter { $0.isDue || $0.isSuccess } }

    static func placeholder() -> TodayEntry {
        let today = DayClock().today()
        let samples: [(String, String, String, HabitKind, Double, Double)] = [
            ("💧", "Water", "#38B6FF", .count, 2000, 1250), ("🧘", "Meditate", "#7B6CF6", .duration, 600, 600),
            ("📚", "Read", "#FFB547", .count, 20, 5), ("🏋️", "Workout", "#FF5C74", .check, 1, 0),
        ]
        let items = samples.map { icon, name, color, kind, target, value -> DayItem in
            let habit = Habit(name: name, icon: icon, color: color, kind: kind, target: target, startDay: today)
            let entry = Entry(habitID: habit.id, day: today, value: value)
            let success = value >= target
            return DayItem(habit: habit, entry: entry, state: success ? .success : .open(progress: value / target), isDue: true,
                           progress: min(value / target, 1), streak: success ? 4 : 0)
        }
        return TodayEntry(date: Date(), day: today, items: items, week: [], settings: SharedSettings(), problem: nil)
    }
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { .placeholder() }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? .placeholder() : Self.load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let entry = Self.load()
        // Refresh at the start of the next logical day; the app and the buttons reload earlier.
        let next = entry.settings.clock.nextDayBoundary(after: Date())
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    static func load(now: Date = Date()) -> TodayEntry {
        guard let store = StorageLocation.openSharedStore() else {
            return TodayEntry(date: now, day: DayClock().today(now: now), items: [], week: [], settings: SharedSettings(), problem: .noStorage)
        }
        let settings = SharedSettings.load(from: store)
        Localization.setLanguage(settings.language)
        let clock = settings.clock
        let today = clock.today(now: now)
        let habits = (try? store.habits()) ?? []
        // Enough history for streaks of a few months; older days only lengthen long streaks.
        let entries = (try? store.entryMaps(from: today.adding(days: -400, calendar: clock.calendar))) ?? [:]
        let items = DayPlanner.items(habits: habits, entries: entries, day: today, today: today, clock: clock)
        let week = clock.week(containing: today).map { day -> WeekDay in
            let c = day <= today ? DayPlanner.completion(habits: habits, entries: entries, day: day, clock: clock) : (0, 0)
            return WeekDay(day: day, done: c.0, total: c.1)
        }
        return TodayEntry(date: now, day: today, items: items, week: week, settings: settings,
                          problem: habits.contains { !$0.archived } ? nil : .noHabits)
    }
}

// MARK: - Intents

/// The widget button: same action as tapping a card in the app (toggle a check,
/// add one step to an amount or time). Runs in the widget extension and writes to the
/// shared database; the app re-reads it when it becomes active.
public struct LogHabitIntent: AppIntent {
    public static let title: LocalizedStringResource = "Log habit"
    public static let isDiscoverable = false

    @Parameter(title: "Habit ID") public var habitID: String

    public init() {}

    public init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    public func perform() async throws -> some IntentResult {
        guard let store = StorageLocation.openSharedStore(), let id = UUID(uuidString: habitID),
              let habit = try store.habit(id) else { return .result() }
        let clock = SharedSettings.load(from: store).clock
        let today = clock.today()
        let updated = QuickLog.apply(to: habit, entry: try store.entry(habitID: id, day: today), day: today)
        try store.save(updated)
        return .result()
    }
}

// MARK: - Home Screen widget

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tally.today", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName(L("tally.widget.today"))
        .description(L("tally.widget.todayDescription"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct WidgetBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(colors: scheme == .dark ? [Color(white: 0.11), Color(white: 0.06)] : [Color(white: 0.98), Color(white: 0.93)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let problem = entry.problem {
            VStack(spacing: 6) {
                Image(systemName: problem == .noStorage ? "exclamationmark.triangle" : "plus.circle")
                    .font(.title2)
                    .foregroundStyle(accent)
                Text(problem == .noStorage ? L("tally.widget.noStorage") : L("tally.widget.noHabits"))
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }
            .widgetURL(entry.settings.link(problem == .noHabits ? "new" : ""))
        } else {
            // A tap outside the habit buttons opens Tally (in Pocket: Tally, not the hub's last module).
            Group {
                switch family {
                case .systemSmall: small
                case .systemLarge: large
                default: medium
                }
            }
            .widgetURL(entry.settings.link("today"))
        }
    }

    private var accent: Color { Color(hexString: Palette.accent) }

    private var header: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().stroke(accent.opacity(0.2), lineWidth: 3)
                Circle().trim(from: 0, to: entry.total == 0 ? 0 : Double(entry.done) / Double(entry.total))
                    .stroke(accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 18, height: 18)
            Text("\(entry.done)/\(entry.total)")
                .font(.caption.weight(.semibold).monospacedDigit())
            Spacer()
            Text(Format.dayTitle(entry.day, clock: entry.settings.clock, style: "EEE d"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // Small: header and a 2×2 grid of habit buttons.
    private var small: some View {
        VStack(spacing: 8) {
            header
            let items = Array(entry.dueItems.prefix(4))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(items) { item in
                    HabitButton(item: item, settings: entry.settings) {
                        IconRing(item: item, size: 48)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    // Medium: colored tiles (name, progress, streak) in two columns.
    private var medium: some View {
        VStack(spacing: 6) {
            header
            let items = Array(entry.dueItems.prefix(6))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                ForEach(items) { item in
                    HabitButton(item: item, settings: entry.settings) {
                        Tile(item: item, height: 34)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    // Large: week rings and rows with the week of each habit.
    private var large: some View {
        VStack(spacing: 8) {
            header
            HStack(spacing: 0) {
                ForEach(entry.week, id: \.day) { day in
                    VStack(spacing: 3) {
                        Text(Format.veryShortWeekday(day.day.weekday()))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(day.day == entry.day ? accent : .secondary)
                        ZStack {
                            Circle().stroke(accent.opacity(0.18), lineWidth: 2.5)
                            Circle().trim(from: 0, to: day.total == 0 ? 0 : Double(day.done) / Double(day.total))
                                .stroke(accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text("\(day.day.dayOfMonth)").font(.system(size: 10).monospacedDigit())
                        }
                        .frame(width: 24, height: 24)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Divider()
            ForEach(Array(entry.dueItems.prefix(7))) { item in
                HabitButton(item: item, settings: entry.settings) {
                    Tile(item: item, height: 30)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// A habit control: a button with the log intent, or a link into the app for timers.
struct HabitButton<Label: View>: View {
    let item: DayItem
    let settings: SharedSettings
    @ViewBuilder var label: () -> Label

    var body: some View {
        if item.habit.kind == .duration && !item.isSuccess {
            Link(destination: settings.link("timer/\(item.habit.id.uuidString)")) { label() }
        } else {
            Button(intent: LogHabitIntent(habitID: item.habit.id)) { label() }
                .buttonStyle(.plain)
        }
    }
}

/// Emoji in a progress ring of the habit color.
struct IconRing: View {
    let item: DayItem
    let size: CGFloat

    var body: some View {
        let color = Color(hexString: item.habit.color)
        ZStack {
            Circle().fill(color.opacity(item.isSuccess ? 0.9 : 0.16))
            Circle().trim(from: 0, to: item.isSuccess ? 0 : item.progress)
                .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(1.75)
            Text(item.habit.icon).font(.system(size: size * 0.45))
        }
        .frame(width: size, height: size)
        .frame(maxWidth: .infinity)
    }
}

/// A rounded tile filled with the habit color up to the day's progress.
struct Tile: View {
    let item: DayItem
    let height: CGFloat

    var body: some View {
        let color = Color(hexString: item.habit.color)
        HStack(spacing: 6) {
            Text(item.habit.icon).font(.system(size: 14))
            Text(item.habit.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 2)
            if item.isSuccess && item.habit.kind == .check {
                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
            } else {
                Text(Format.progress(item.value, of: item.habit))
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: height)
        .background {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    color.opacity(0.18)
                    color.opacity(0.85).frame(width: proxy.size.width * (item.habit.goal == .quit ? (item.isSuccess ? 0 : 1) : item.progress))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

// MARK: - Lock Screen widget

struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tally.lock", provider: TodayProvider()) { entry in
            LockScreenView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(L("tally.widget.lock"))
        .description(L("tally.widget.lockDescription"))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    private var progress: Double { entry.total == 0 ? 0 : Double(entry.done) / Double(entry.total) }
    private var next: DayItem? { entry.items.first { $0.isDue && !$0.isSuccess } }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                Gauge(value: progress) {
                    Image(systemName: "checkmark")
                } currentValueLabel: {
                    Text("\(entry.done)/\(entry.total)").monospacedDigit()
                }
                .gaugeStyle(.accessoryCircularCapacity)
            case .accessoryInline:
                Text(next.map { "\(entry.done)/\(entry.total) · \($0.habit.icon) \($0.habit.name)" } ?? L("tally.widget.allDone", entry.done))
            default:
                HStack(spacing: 10) {
                    Gauge(value: progress) { EmptyView() } currentValueLabel: { Text("\(entry.done)") }
                        .gaugeStyle(.accessoryCircularCapacity)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("tally.widget.doneOf", entry.done, entry.total))
                            .font(.headline)
                        if let next {
                            Text("\(next.habit.icon) \(next.habit.name)").lineLimit(1)
                            Text(Format.progress(next.value, of: next.habit)).font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text(entry.total == 0 ? L("tally.widget.nothingToday") : L("tally.widget.allDoneShort"))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .widgetURL(entry.settings.link(next.map { "habit/\($0.habit.id.uuidString)" } ?? ""))
    }
}

extension Color {
    /// `#RRGGBB` → color (the widget target has no access to the app's helpers).
    init(hexString hex: String) {
        let value = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x8E9AAF
        self.init(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
