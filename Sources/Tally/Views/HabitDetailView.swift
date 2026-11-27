import Charts
import SwiftUI
import TallyCore

/// Statistics of one habit: streaks and rates, a month calendar (tap a day to correct
/// it), charts by day, week and month, and the notes left on days.
struct HabitDetailView: View {
    let habitID: UUID
    @Environment(TallyModel.self) private var model
    @State private var month: Day = DayClock().today()
    @State private var chartRange: ChartRange = .month
    @State private var entryDay: Day?
    @State private var showsPause = false

    enum ChartRange: String, CaseIterable { case month, weeks, year }

    var body: some View {
        if let habit = model.habits.first(where: { $0.id == habitID }) {
            content(habit)
        } else {
            ContentUnavailableView(L("tally.detail.missing"), systemImage: "questionmark.circle")
        }
    }

    private func content(_ habit: Habit) -> some View {
        let map = model.entryMap(habit)
        let clock = model.clock
        let today = model.today
        let color = Color(hex: habit.color)
        return ScrollView {
            VStack(spacing: 12) {
                header(habit, color: color)
                pauseBanner(habit, today: today)
                stats(habit, map: map, clock: clock, today: today, color: color)
                CalendarMonth(habit: habit, entries: map, month: $month, onSelect: { day in entryDay = day })
                chart(habit, map: map, clock: clock, today: today, color: color)
                notes(habit, map: map)
                pauses(habit)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { model.editorRequest = .init(habit: habit) } label: {
                        Label(L("tally.action.edit"), systemImage: "pencil")
                    }
                    if habit.isPaused(on: today) {
                        Button { model.resume(habit) } label: {
                            Label(L("tally.pause.resume"), systemImage: "play.circle")
                        }
                    } else {
                        Button { showsPause = true } label: {
                            Label(L("tally.pause.action"), systemImage: "pause.circle")
                        }
                    }
                    Button { model.setArchived(habit, !habit.archived) } label: {
                        Label(habit.archived ? L("tally.action.unarchive") : L("tally.action.archive"), systemImage: "archivebox")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(item: Binding(get: { entryDay.map { DayBox(day: $0) } }, set: { entryDay = $0?.day })) { box in
            EntrySheet(habit: habit, day: box.day)
                .environment(model)
                .presentationDetents([.medium, .large])
                .preferredColorScheme(model.theme.colorScheme)
        }
        .sheet(isPresented: $showsPause) {
            PauseSheet(habit: habit, startDay: today)
                .environment(model)
                .preferredColorScheme(model.theme.colorScheme)
        }
        .onAppear {
            month = today
            if habit.kind == .check { chartRange = .weeks }
        }
    }

    struct DayBox: Identifiable {
        var day: Day
        var id: String { day.key }
    }

    private func header(_ habit: Habit, color: Color) -> some View {
        HStack(spacing: 14) {
            Text(habit.icon)
                .font(.system(size: 26))
                .frame(width: 48, height: 48)
                .background(color.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name).font(.headline)
                if !habit.notes.isEmpty {
                    Text(habit.notes).font(.subheadline).foregroundStyle(.secondary)
                }
                Text(summary(habit))
                    .font(.caption)
                    .foregroundStyle(color)
            }
            Spacer()
        }
    }

    private func summary(_ habit: Habit) -> String {
        var parts = [Format.frequency(habit.frequency, clock: model.clock)]
        if habit.kind != .check {
            parts.append((habit.goal == .quit ? "≤ " : "") + Format.value(habit.effectiveTarget, of: habit))
        } else if habit.goal == .quit {
            parts.append(L("tally.goal.quit"))
        }
        if habit.archived { parts.append(L("tally.archive.badge")) }
        return parts.joined(separator: " · ")
    }

    private func stats(_ habit: Habit, map: EntryMap, clock: DayClock, today: Day, color: Color) -> some View {
        let current = HabitRules.currentStreak(habit, entries: map, today: today, clock: clock)
        let best = HabitRules.bestStreak(habit, entries: map, today: today, clock: clock)
        let rate = HabitRules.completionRate(habit, entries: map, from: habit.startDay, to: today, today: today, clock: clock)
        let rate30 = HabitRules.completionRate(habit, entries: map, from: today.adding(days: -29), to: today, today: today, clock: clock)
        let total = HabitRules.totalSuccesses(habit, entries: map, today: today, clock: clock)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            StatTile(title: L("tally.stat.current"), value: Format.streak(current, of: habit), symbol: "flame.fill", tint: .orange)
            StatTile(title: L("tally.stat.best"), value: Format.streak(best, of: habit), symbol: "trophy.fill", tint: .yellow)
            StatTile(title: L("tally.stat.rate"), value: Format.percent(rate), symbol: "percent", tint: color)
            StatTile(title: L("tally.stat.rate30"), value: Format.percent(rate30), symbol: "calendar", tint: color)
            StatTile(title: habit.goal == .quit ? L("tally.stat.cleanDays") : L("tally.stat.doneDays"), value: "\(total)",
                     symbol: "checkmark.circle.fill", tint: .green)
            if habit.kind != .check {
                StatTile(title: L("tally.stat.total"), value: Format.value(HabitRules.totalValue(entries: map), of: habit),
                         symbol: "sum", tint: .teal)
            } else {
                StatTile(title: L("tally.stat.since"), value: Format.dayTitle(habit.startDay, clock: clock, style: "d MMM yyyy"),
                         symbol: "flag.fill", tint: .teal)
            }
        }
    }

    // MARK: - Chart

    struct Bar: Identifiable {
        var label: String
        var value: Double
        var success: Bool
        var id: String { label }
    }

    private func bars(_ habit: Habit, map: EntryMap, clock: DayClock, today: Day) -> [Bar] {
        switch chartRange {
        case .month:
            return clock.month(containing: month).map { day in
                let value = map[day]?.value ?? 0
                return Bar(label: "\(day.dayOfMonth)", value: habit.kind == .duration ? value / 60 : value,
                           success: HabitRules.isSuccess(habit, entry: map[day]) && map[day] != nil)
            }
        case .weeks:
            let start = clock.startOfWeek(today)
            return (0..<12).reversed().map { back in
                let weekStart = start.adding(days: -7 * back, calendar: clock.calendar)
                let days = clock.days(from: weekStart, to: weekStart.adding(days: 6, calendar: clock.calendar))
                let value: Double = habit.kind == .check
                    ? Double(days.filter { HabitRules.isSuccess(habit, entry: map[$0]) && map[$0] != nil }.count)
                    : days.reduce(0) { $0 + (map[$1]?.value ?? 0) } / (habit.kind == .duration ? 60 : 1)
                return Bar(label: Format.dayTitle(weekStart, clock: clock, style: "d.MM"), value: value, success: true)
            }
        case .year:
            return (0..<12).reversed().map { back in
                let monthDay = clock.calendar.date(byAdding: .month, value: -back, to: today.date(calendar: clock.calendar)).map { Day(date: $0, calendar: clock.calendar) } ?? today
                let days = clock.month(containing: monthDay)
                let rate = HabitRules.completionRate(habit, entries: map, from: days[0], to: days[days.count - 1], today: today, clock: clock) ?? 0
                return Bar(label: Format.dayTitle(monthDay, clock: clock, style: "LLL"), value: (rate * 100).rounded(), success: true)
            }
        }
    }

    private func chart(_ habit: Habit, map: EntryMap, clock: DayClock, today: Day, color: Color) -> some View {
        let data = bars(habit, map: map, clock: clock, today: today)
        return VStack(alignment: .leading, spacing: 12) {
            Picker("", selection: $chartRange) {
                Text(L("tally.chart.month")).tag(ChartRange.month)
                Text(L("tally.chart.weeks")).tag(ChartRange.weeks)
                Text(L("tally.chart.year")).tag(ChartRange.year)
            }
            .pickerStyle(.segmented)
            Text(chartCaption(habit))
                .font(.caption)
                .foregroundStyle(.secondary)
            Chart(data) { bar in
                BarMark(x: .value("x", bar.label), y: .value("y", bar.value))
                    .foregroundStyle(bar.success ? color : color.opacity(0.45))
                    .cornerRadius(3)
                if chartRange == .month, habit.kind != .check, habit.goal == .build {
                    RuleMark(y: .value("target", habit.kind == .duration ? habit.effectiveTarget / 60 : habit.effectiveTarget))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: chartRange == .month ? 6 : 6)) { _ in
                    AxisValueLabel()
                }
            }
            .frame(height: 140)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func chartCaption(_ habit: Habit) -> String {
        switch chartRange {
        case .month:
            let unit = habit.kind == .duration ? L("tally.entry.minutes") : (habit.kind == .count ? habit.unit : "")
            return L("tally.chart.monthCaption", Format.monthTitle(month, clock: model.clock)) + (unit.isEmpty ? "" : ", \(unit)")
        case .weeks:
            return habit.kind == .check ? L("tally.chart.weeksCheck") : L("tally.chart.weeksValue")
        case .year:
            return L("tally.chart.yearCaption")
        }
    }

    // MARK: - Pauses

    @ViewBuilder
    private func pauseBanner(_ habit: Habit, today: Day) -> some View {
        if let pause = habit.pause(on: today) {
            HStack(spacing: 10) {
                Image(systemName: pause.reason.symbol)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("tally.state.paused")).font(.subheadline.weight(.semibold))
                    Text(Format.pause(pause, clock: model.clock))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(L("tally.pause.resume")) { model.resume(habit) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    /// Every pause of the habit, newest first; touch and hold to delete one entered by mistake.
    @ViewBuilder
    private func pauses(_ habit: Habit) -> some View {
        if !habit.pauses.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("tally.pause.history")).font(.headline)
                ForEach(habit.pauses.reversed()) { pause in
                    HStack(spacing: 10) {
                        Image(systemName: pause.reason.symbol)
                            .foregroundStyle(.secondary)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Format.dayTitle(pause.start, clock: model.clock, style: "d MMM yyyy")
                                 + " – " + (pause.end.map { Format.dayTitle($0, clock: model.clock, style: "d MMM yyyy") } ?? "…"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(Format.pause(pause, clock: model.clock)).font(.subheadline)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .contextMenu {
                        Button(role: .destructive) { model.removePause(pause, from: habit) } label: {
                            Label(L("tally.action.delete"), systemImage: "trash")
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: - Notes

    @ViewBuilder
    private func notes(_ habit: Habit, map: EntryMap) -> some View {
        let noted = map.values.filter { !$0.note.isEmpty }.sorted { $0.day > $1.day }.prefix(30)
        if !noted.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("tally.detail.notes")).font(.headline)
                ForEach(Array(noted), id: \.day) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Format.dayTitle(entry.day, clock: model.clock, style: "EEE, d MMM yyyy"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(entry.note).font(.subheadline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onTapGesture { entryDay = entry.day }
                }
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

/// Month grid with a ring per day, as in the habit statistics of the reference app.
struct CalendarMonth: View {
    let habit: Habit
    let entries: EntryMap
    @Binding var month: Day
    var onSelect: (Day) -> Void
    @Environment(TallyModel.self) private var model

    var body: some View {
        let clock = model.clock
        let days = clock.month(containing: month)
        let leading = (days[0].weekday(calendar: clock.calendar) - clock.weekStart + 7) % 7
        let color = Color(hex: habit.color)
        VStack(spacing: 10) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(Format.monthTitle(month, clock: clock)).font(.subheadline.weight(.semibold))
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
                    .disabled(clock.startOfMonth(month) >= clock.startOfMonth(model.today))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 5) {
                ForEach(clock.orderedWeekdays, id: \.self) { weekday in
                    Text(Format.veryShortWeekday(weekday))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 28) }
                ForEach(days, id: \.self) { day in
                    cell(day, color: color, clock: clock)
                }
            }
            legend(color: color)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func shift(_ months: Int) {
        let calendar = model.clock.calendar
        if let date = calendar.date(byAdding: .month, value: months, to: month.date(calendar: calendar)) {
            withAnimation(.snappy) { month = Day(date: date, calendar: calendar) }
        }
    }

    private func cell(_ day: Day, color: Color, clock: DayClock) -> some View {
        let state = HabitRules.state(habit, entries: entries, on: day, today: model.today, clock: clock)
        let isToday = day == model.today
        return Button {
            onSelect(day)
        } label: {
            ZStack {
                switch state {
                case .success:
                    Circle().fill(color)
                case .open(let progress), .missed(let progress), .notDue(let progress):
                    ProgressRing(progress: progress, color: color, lineWidth: 3)
                    if case .missed = state, habit.goal == .quit {
                        Circle().fill(Color.red.opacity(0.5))
                    }
                case .skipped:
                    Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).foregroundStyle(.secondary)
                case .paused:
                    Circle().fill(Color.secondary.opacity(0.18))
                case .future, .inactive:
                    Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                }
                Text("\(day.dayOfMonth)")
                    .font(.caption2.weight(isToday ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(foreground(state))
            }
            .frame(width: 28, height: 28)
            .opacity(isNotDue(state) ? 0.45 : 1)
            .overlay(alignment: .bottom) {
                if isToday {
                    Circle().fill(Color.tallyAccent).frame(width: 4, height: 4).offset(y: 6)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(state == .future || state == .inactive || (state == .paused && day > model.today))
    }

    private func isNotDue(_ state: DayState) -> Bool {
        if case .notDue = state { return true }
        return false
    }

    private func foreground(_ state: DayState) -> Color {
        switch state {
        case .success: .white
        case .future, .inactive: .secondary.opacity(0.6)
        default: .primary
        }
    }

    private func legend(color: Color) -> some View {
        HStack(spacing: 14) {
            legendItem(Circle().fill(color), L("tally.legend.done"))
            legendItem(ProgressRing(progress: 0.5, color: color, lineWidth: 2), L("tally.legend.partial"))
            legendItem(Circle().strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [2, 2])).foregroundStyle(.secondary), L("tally.legend.skipped"))
            if !habit.pauses.isEmpty {
                legendItem(Circle().fill(Color.secondary.opacity(0.18)), L("tally.legend.paused"))
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    private func legendItem(_ shape: some View, _ title: String) -> some View {
        HStack(spacing: 4) {
            shape.frame(width: 10, height: 10)
            Text(title)
        }
    }
}
