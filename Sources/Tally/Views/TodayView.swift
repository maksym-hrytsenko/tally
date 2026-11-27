import SwiftUI
import TallyCore

/// The daily screen: week strip with completion rings, the habits of the selected day,
/// tap to log, long press for everything else. Past days can be corrected.
struct TodayView: View {
    var exitToHub: (() -> Void)?
    @Environment(TallyModel.self) private var model
    @State private var entryTarget: EntryTarget?
    @State private var pauseTarget: EntryTarget?

    struct EntryTarget: Identifiable {
        var habit: Habit
        var day: Day
        var id: String { habit.id.uuidString + day.key }
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    WeekStrip()
                    content
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(item: $model.openedHabit) { habit in
                HabitDetailView(habitID: habit.id)
            }
            .sheet(item: $entryTarget) { target in
                EntrySheet(habit: target.habit, day: target.day)
                    .presentationDetents([.medium, .large])
                    .preferredColorScheme(model.theme.colorScheme)
            }
            .sheet(item: $pauseTarget) { target in
                PauseSheet(habit: target.habit, startDay: target.day)
                    .presentationDetents([.large])
                    .preferredColorScheme(model.theme.colorScheme)
            }
        }
    }

    private var title: String {
        let today = model.today
        if model.selectedDay == today { return L("tally.today.title") }
        if model.selectedDay == today.adding(days: -1) { return L("tally.today.yesterday") }
        if model.selectedDay == today.adding(days: 1) { return L("tally.today.tomorrow") }
        return Format.dayTitle(model.selectedDay, clock: model.clock)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            if let exitToHub {
                Button(action: exitToHub) {
                    Image(systemName: "square.grid.2x2")
                }
                .accessibilityLabel(L("tally.hub.back"))
            }
            GroupFilterMenu()
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if model.selectedDay != model.today {
                Button(L("tally.today.jump")) {
                    withAnimation { model.selectedDay = model.today }
                }
                .font(.subheadline.weight(.medium))
            }
            Button {
                model.editorRequest = .init(habit: nil)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.tallyAccent)
                    .font(.title2)
            }
            .accessibilityLabel(L("tally.habit.new"))
        }
    }

    @ViewBuilder
    private var content: some View {
        let day = model.selectedDay
        let items = model.items(on: day)
        let paused = items.filter(\.isPaused)
        let due = items.filter { !$0.isPaused && ($0.isDue || $0.isSkipped || $0.isSuccess || $0.habit.frequency.isPeriodic) }
        let others = items.filter { !$0.isPaused && !due.contains($0) }
        if model.storageError != nil {
            ContentUnavailableView(L("tally.error.storage"), systemImage: "externaldrive.badge.exclamationmark",
                                   description: Text(model.storageError ?? ""))
        } else if model.activeHabits.isEmpty {
            emptyState
        } else {
            if day > model.today {
                Label(L("tally.today.futureHint"), systemImage: "clock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if due.isEmpty && paused.isEmpty {
                Text(L("tally.today.nothingDue"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            }
            let sections = Dictionary(grouping: due, by: \.habit.timeOfDay)
            let ordered = TimeOfDay.allCases.sorted { $0.order < $1.order }.filter { sections[$0] != nil }
            ForEach(ordered, id: \.self) { time in
                VStack(alignment: .leading, spacing: 7) {
                    if ordered.count > 1 || time != .anytime {
                        Text(L("tally.time.\(time.rawValue)"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .padding(.leading, 4)
                    }
                    ForEach(sections[time] ?? []) { item in
                        card(item, day: day)
                    }
                }
            }
            if !paused.isEmpty {
                pausedSection(paused, day: day)
            }
            if !others.isEmpty {
                notDueSection(others, day: day)
            }
        }
    }

    private func card(_ item: DayItem, day: Day) -> some View {
        HabitCard(item: item, isRunning: model.timers[item.habit.id] != nil, onTap: {
            // A paused habit is not logged by a tap: its card opens the statistics instead.
            if item.isPaused { model.openedHabit = item.habit } else { model.quickLog(item.habit, on: day) }
        })
        .contextMenu { menu(item, day: day) }
        .disabled(day > model.today)
        .opacity(day > model.today ? 0.55 : 1)
    }

    @ViewBuilder
    private func menu(_ item: DayItem, day: Day) -> some View {
        let habit = item.habit
        if item.isPaused {
            Button { model.resume(habit) } label: {
                Label(L("tally.pause.resume"), systemImage: "play.circle")
            }
            Button { model.openedHabit = habit } label: {
                Label(L("tally.action.stats"), systemImage: "chart.bar")
            }
        } else {
            logMenu(item, day: day)
        }
    }

    @ViewBuilder
    private func logMenu(_ item: DayItem, day: Day) -> some View {
        let habit = item.habit
        Button { entryTarget = .init(habit: habit, day: day) } label: {
            Label(L("tally.action.enterValue"), systemImage: "square.and.pencil")
        }
        if habit.kind == .count {
            Button { model.add(-habit.step, to: habit, on: day) } label: {
                Label(L("tally.action.minus", Format.value(habit.step, of: habit)), systemImage: "minus.circle")
            }
            .disabled(item.value <= 0)
        }
        if habit.kind == .duration, day == model.today {
            Button { model.timerHabit = habit } label: {
                Label(L("tally.action.timer"), systemImage: "timer")
            }
        }
        if habit.goal == .build, !item.isSuccess {
            Button { model.complete(habit, on: day) } label: {
                Label(L("tally.action.complete"), systemImage: "checkmark.circle")
            }
        }
        Button { model.setSkipped(habit, on: day, !item.isSkipped) } label: {
            Label(item.isSkipped ? L("tally.action.unskip") : L("tally.action.skip"),
                  systemImage: item.isSkipped ? "arrow.uturn.backward" : "forward.end")
        }
        if item.entry != nil {
            Button(role: .destructive) { model.reset(habit, on: day) } label: {
                Label(L("tally.action.reset"), systemImage: "arrow.counterclockwise")
            }
        }
        Button { pauseTarget = .init(habit: habit, day: min(day, model.today)) } label: {
            Label(L("tally.pause.action"), systemImage: "pause.circle")
        }
        Divider()
        Button { model.openedHabit = habit } label: {
            Label(L("tally.action.stats"), systemImage: "chart.bar")
        }
        Button { model.editorRequest = .init(habit: habit) } label: {
            Label(L("tally.action.edit"), systemImage: "pencil")
        }
        Button { model.setArchived(habit, true) } label: {
            Label(L("tally.action.archive"), systemImage: "archivebox")
        }
    }

    private func pausedSection(_ items: [DayItem], day: Day) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(L("tally.today.paused", items.count), systemImage: "pause.circle")
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
                .padding(.top, 6)
            ForEach(items) { item in
                card(item, day: day)
            }
        }
    }

    private func notDueSection(_ items: [DayItem], day: Day) -> some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation { model.showNotDue.toggle() }
            } label: {
                HStack {
                    Text(L("tally.today.notDue", items.count))
                        .font(.footnote.weight(.semibold))
                        .textCase(.uppercase)
                    Spacer()
                    Image(systemName: model.showNotDue ? "chevron.up" : "chevron.down")
                        .font(.footnote)
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.top, 8)
            }
            .buttonStyle(.plain)
            if model.showNotDue {
                ForEach(items) { item in
                    card(item, day: day).opacity(0.7)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checklist")
                .font(.system(size: 44))
                .foregroundStyle(Color.tallyAccent)
            Text(L("tally.empty.title"))
                .font(.title3.weight(.semibold))
            Text(L("tally.empty.body"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                model.editorRequest = .init(habit: nil)
            } label: {
                Label(L("tally.habit.new"), systemImage: "plus")
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.top, 60)
        .padding(.horizontal, 24)
    }
}

/// "All ▾" pill that filters the Today screen by group.
struct GroupFilterMenu: View {
    @Environment(TallyModel.self) private var model

    var body: some View {
        @Bindable var model = model
        if !model.groups.isEmpty {
            Menu {
                Picker(L("tally.group.filter"), selection: $model.groupFilter) {
                    Text(L("tally.group.all")).tag(UUID?.none)
                    ForEach(model.groups) { group in
                        Text(group.name).tag(UUID?.some(group.id))
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(model.group(model.groupFilter)?.name ?? L("tally.group.all"))
                        .lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.tallyAccent, in: Capsule())
            }
        }
    }
}

/// Seven days with completion rings; swipe or use the arrows for other weeks.
struct WeekStrip: View {
    @Environment(TallyModel.self) private var model

    var body: some View {
        let clock = model.clock
        let week = clock.week(containing: model.selectedDay)
        HStack(spacing: 2) {
            Button { shift(-7) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .frame(width: 18)
            ForEach(week, id: \.self) { day in
                dayCell(day)
            }
            Button { shift(7) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .frame(width: 18)
        }
        .padding(.vertical, 2)
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if value.translation.width < -40 { shift(7) } else if value.translation.width > 40 { shift(-7) }
        })
    }

    private func shift(_ days: Int) {
        withAnimation(.snappy) {
            model.selectedDay = model.selectedDay.adding(days: days, calendar: model.clock.calendar)
        }
    }

    private func dayCell(_ day: Day) -> some View {
        let selected = day == model.selectedDay
        let isToday = day == model.today
        let completion = model.completion(on: day)
        let progress = completion.total == 0 ? 0 : Double(completion.done) / Double(completion.total)
        return Button {
            withAnimation(.snappy) { model.selectedDay = day }
        } label: {
            VStack(spacing: 6) {
                Text(Format.weekdaySymbol(day.weekday()))
                    .font(.system(size: 10, weight: isToday ? .bold : .regular))
                    .foregroundStyle(isToday ? Color.tallyAccent : .secondary)
                ZStack {
                    ProgressRing(progress: day > model.today ? 0 : progress, color: .tallyAccent, lineWidth: 2.5)
                    Text("\(day.dayOfMonth)")
                        .font(.footnote.weight(selected ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(day > model.today ? .secondary : .primary)
                }
                .frame(width: 28, height: 28)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.tallyAccent.opacity(0.5), lineWidth: 1)
                        .background(Color.tallyAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Format.dayTitle(day, clock: model.clock) + ", \(completion.done)/\(completion.total)")
    }
}
