import Charts
import SwiftUI
import TallyCore

/// Reports over all habits: a week, month or year at a glance (grid of habits × days),
/// daily completion chart, overall numbers and the leaderboard of streaks.
struct StatsView: View {
    @Environment(TallyModel.self) private var model
    @State private var range: Range = .week
    @State private var anchor: Day = DayClock().today()

    enum Range: String, CaseIterable { case week, month, year }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("", selection: $range) {
                        ForEach(Range.allCases, id: \.self) { range in
                            Text(L("tally.stats.\(range.rawValue)")).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    periodHeader
                    if model.activeHabits.isEmpty {
                        ContentUnavailableView(L("tally.stats.empty"), systemImage: "chart.bar")
                    } else {
                        overview
                        dailyChart
                        grid
                        streaks
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("tally.tab.stats"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habitID: habit.id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { GroupFilterMenu() }
            }
            .onAppear { anchor = min(anchor, model.today) }
        }
    }

    private var habits: [Habit] {
        model.filtered(model.activeHabits)
    }

    private var days: [Day] {
        let clock = model.clock
        switch range {
        case .week: return clock.week(containing: anchor)
        case .month: return clock.month(containing: anchor)
        case .year:
            return clock.days(from: Day(year: anchor.year, month: 1, day: 1), to: Day(year: anchor.year, month: 12, day: 31))
        }
    }

    private var periodHeader: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(periodTitle).font(.subheadline.weight(.semibold))
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right") }
                .disabled(days.last.map { $0 >= model.today } ?? true)
        }
    }

    private var periodTitle: String {
        let clock = model.clock
        switch range {
        case .week:
            let week = clock.week(containing: anchor)
            return Format.dayTitle(week[0], clock: clock, style: "d MMM") + " – " + Format.dayTitle(week[6], clock: clock, style: "d MMM")
        case .month: return Format.monthTitle(anchor, clock: clock)
        case .year: return String(anchor.year)
        }
    }

    private func shift(_ step: Int) {
        let calendar = model.clock.calendar
        let component: Calendar.Component = range == .week ? .weekOfYear : (range == .month ? .month : .year)
        if let date = calendar.date(byAdding: component, value: step, to: anchor.date(calendar: calendar)) {
            withAnimation(.snappy) { anchor = min(Day(date: date, calendar: calendar), model.today) }
        }
    }

    // MARK: - Overview

    private var overview: some View {
        let past = days.filter { $0 <= model.today }
        var done = 0, due = 0
        for day in past {
            let completion = DayPlanner.completion(habits: habits, entries: model.entries, day: day, clock: model.clock)
            done += completion.done
            due += completion.total
        }
        let perfect = past.filter {
            let c = DayPlanner.completion(habits: habits, entries: model.entries, day: $0, clock: model.clock)
            return c.total > 0 && c.done == c.total
        }.count
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            StatTile(title: L("tally.stats.rate"), value: Format.percent(due == 0 ? nil : Double(done) / Double(due)), symbol: "percent")
            StatTile(title: L("tally.stats.checkins"), value: "\(done)", symbol: "checkmark.circle.fill", tint: .green)
            StatTile(title: L("tally.stats.perfectDays"), value: "\(perfect)", symbol: "star.fill", tint: .yellow)
            StatTile(title: L("tally.stats.habits"), value: "\(habits.count)", symbol: "list.bullet", tint: .teal)
        }
    }

    // MARK: - Chart

    struct Point: Identifiable {
        var label: String
        var rate: Double
        var id: String { label }
    }

    private var points: [Point] {
        let clock = model.clock
        if range == .year {
            return (1...12).map { month in
                let monthDays = days.filter { $0.month == month && $0 <= model.today }
                var done = 0, due = 0
                for day in monthDays {
                    let c = DayPlanner.completion(habits: habits, entries: model.entries, day: day, clock: clock)
                    done += c.done
                    due += c.total
                }
                return Point(label: Format.dayTitle(Day(year: anchor.year, month: month, day: 1), clock: clock, style: "LLL"),
                             rate: due == 0 ? 0 : Double(done) / Double(due) * 100)
            }
        }
        return days.map { day in
            let c = day <= model.today ? DayPlanner.completion(habits: habits, entries: model.entries, day: day, clock: clock) : (0, 0)
            let label = range == .week ? Format.weekdaySymbol(day.weekday()) : "\(day.dayOfMonth)"
            return Point(label: label, rate: c.1 == 0 ? 0 : Double(c.0) / Double(c.1) * 100)
        }
    }

    private var dailyChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("tally.stats.chartTitle")).font(.subheadline.weight(.semibold))
            Chart(points) { point in
                BarMark(x: .value("x", point.label), y: .value("%", point.rate))
                    .foregroundStyle(Color.tallyAccent.gradient)
                    .cornerRadius(3)
            }
            .chartYScale(domain: 0...100)
            .chartYAxis {
                AxisMarks(values: [0, 50, 100]) { value in
                    AxisGridLine()
                    AxisValueLabel { Text("\(value.as(Int.self) ?? 0)%") }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: range == .month ? 8 : 12)) { _ in AxisValueLabel() }
            }
            .frame(height: 130)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Grid (habits × days)

    private var grid: some View {
        let clock = model.clock
        return VStack(alignment: .leading, spacing: 8) {
            Text(L("tally.stats.gridTitle")).font(.subheadline.weight(.semibold))
            if range == .week {
                HStack(spacing: 4) {
                    Spacer().frame(width: 110)
                    ForEach(days, id: \.self) { day in
                        Text(Format.veryShortWeekday(day.weekday()))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(day == model.today ? Color.tallyAccent : .secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            ForEach(habits) { habit in
                NavigationLink(value: habit) {
                    HStack(spacing: 4) {
                        HStack(spacing: 6) {
                            Text(habit.icon)
                            Text(habit.name).font(.caption).lineLimit(1)
                        }
                        .frame(width: 110, alignment: .leading)
                        gridCells(habit, clock: clock)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func gridCells(_ habit: Habit, clock: DayClock) -> some View {
        let map = model.entryMap(habit)
        let color = Color(hex: habit.color)
        if range == .year {
            HStack(spacing: 3) {
                ForEach(1...12, id: \.self) { month in
                    let first = Day(year: anchor.year, month: month, day: 1)
                    let monthDays = clock.month(containing: first)
                    let rate = HabitRules.completionRate(habit, entries: map, from: monthDays[0], to: monthDays[monthDays.count - 1],
                                                         today: model.today, clock: clock)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(rate.map { color.opacity(0.15 + 0.85 * $0) } ?? Color.secondary.opacity(0.08))
                        .frame(height: 18)
                }
            }
        } else {
            HStack(spacing: range == .week ? 4 : 1.5) {
                ForEach(days, id: \.self) { day in
                    cell(HabitRules.state(habit, entries: map, on: day, today: model.today, clock: clock), color: color)
                        .frame(height: range == .week ? 16 : 12)
                }
            }
        }
    }

    @ViewBuilder
    private func cell(_ state: DayState, color: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: range == .week ? 6 : 2, style: .continuous)
        switch state {
        case .success: shape.fill(color)
        case .open(let p), .notDue(let p): shape.fill(color.opacity(p > 0 ? 0.2 + 0.5 * p : 0.12))
        case .missed(let p): shape.fill(p > 0 ? color.opacity(0.2 + 0.5 * p) : Color.red.opacity(0.22))
        case .skipped: shape.strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
        case .paused: shape.fill(Color.secondary.opacity(0.18))
        case .future, .inactive: shape.fill(Color.secondary.opacity(0.06))
        }
    }

    // MARK: - Streaks

    private var streaks: some View {
        let clock = model.clock
        let rows = habits.map { habit -> (Habit, Int, Int) in
            let map = model.entryMap(habit)
            return (habit, HabitRules.currentStreak(habit, entries: map, today: model.today, clock: clock),
                    HabitRules.bestStreak(habit, entries: map, today: model.today, clock: clock))
        }.sorted { $0.1 > $1.1 }
        return VStack(alignment: .leading, spacing: 10) {
            Text(L("tally.stats.streaks")).font(.subheadline.weight(.semibold))
            ForEach(rows, id: \.0.id) { habit, current, best in
                HStack {
                    Text(habit.icon)
                    Text(habit.name).lineLimit(1)
                    Spacer()
                    Label(Format.streak(current, of: habit), systemImage: "flame.fill")
                        .labelStyle(TintedIconLabelStyle(tint: .orange))
                    Text(L("tally.stats.bestShort", Format.streak(best, of: habit)))
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
