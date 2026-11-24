import SwiftUI
import TallyCore

/// Creates or edits a habit: name and notes, icon and color, group, type (build/quit;
/// yes-no, amount, time), goal, frequency, time of day, reminders, start and end dates.
struct HabitEditorView: View {
    @Environment(TallyModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var habit: Habit
    @State private var isNew: Bool
    @State private var targetText: String
    @State private var stepText: String
    @State private var hasEndDate: Bool
    @State private var confirmDelete = false
    @State private var newGroupName = ""
    @State private var showsNewGroup = false

    init(habit: Habit?) {
        let base = habit ?? Habit(name: "", icon: HabitTemplates.icons[0], color: Palette.colors[0], startDay: DayClock().today())
        _habit = State(initialValue: base)
        _isNew = State(initialValue: habit == nil)
        _targetText = State(initialValue: HabitEditorView.text(for: base.target, kind: base.kind))
        _stepText = State(initialValue: HabitEditorView.text(for: base.step, kind: base.kind))
        _hasEndDate = State(initialValue: base.endDay != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && habit.name.isEmpty {
                    templatesSection
                }
                identitySection
                typeSection
                scheduleSection
                RemindersSection(habit: $habit)
                datesSection
                if !isNew {
                    Section {
                        Button(habit.archived ? L("tally.action.unarchive") : L("tally.action.archive")) {
                            model.setArchived(habit, !habit.archived)
                            dismiss()
                        }
                        Button(L("tally.action.delete"), role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text(L("tally.editor.deleteFooter"))
                    }
                }
            }
            .navigationTitle(isNew ? L("tally.habit.new") : L("tally.habit.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("tally.common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("tally.common.save")) { save() }
                        .bold()
                        .disabled(habit.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog(L("tally.editor.deleteConfirm"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("tally.action.delete"), role: .destructive) {
                    model.delete(habit)
                    dismiss()
                }
            }
            .alert(L("tally.group.new"), isPresented: $showsNewGroup) {
                TextField(L("tally.group.name"), text: $newGroupName)
                Button(L("tally.common.cancel"), role: .cancel) { newGroupName = "" }
                Button(L("tally.common.save")) {
                    let name = newGroupName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    let group = HabitGroup(name: name)
                    model.save(group)
                    habit.groupID = group.id
                    newGroupName = ""
                }
            }
        }
    }

    // MARK: - Sections

    private var templatesSection: some View {
        Section(L("tally.editor.templates")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(HabitTemplates.all, id: \.key) { template in
                        Button {
                            apply(template)
                        } label: {
                            HStack(spacing: 6) {
                                Text(template.icon)
                                Text(L("tally.template.\(template.key)")).font(.subheadline)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(hex: template.color).opacity(0.2), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
        }
    }

    private var identitySection: some View {
        Section {
            HStack(spacing: 14) {
                NavigationLink {
                    IconPicker(icon: $habit.icon, color: Color(hex: habit.color))
                } label: {
                    Text(habit.icon)
                        .font(.system(size: 34))
                        .frame(width: 58, height: 58)
                        .background(Color(hex: habit.color).opacity(0.22), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .fixedSize()
                VStack(spacing: 8) {
                    TextField(L("tally.editor.name"), text: $habit.name)
                        .font(.headline)
                    Divider()
                    TextField(L("tally.editor.notes"), text: $habit.notes)
                        .font(.subheadline)
                }
            }
            ColorRow(color: $habit.color)
            Picker(L("tally.editor.group"), selection: $habit.groupID) {
                Text(L("tally.editor.noGroup")).tag(UUID?.none)
                ForEach(model.groups) { group in
                    Text(group.name).tag(UUID?.some(group.id))
                }
            }
            Button(L("tally.group.new")) { showsNewGroup = true }
        }
    }

    private var typeSection: some View {
        Section {
            Picker(L("tally.editor.goal"), selection: $habit.goal) {
                Text(L("tally.goal.build")).tag(HabitGoal.build)
                Text(L("tally.goal.quit")).tag(HabitGoal.quit)
            }
            .pickerStyle(.segmented)
            .onChange(of: habit.goal) { _, goal in
                if goal == .quit, habit.frequency.isPeriodic { habit.frequency = .daily }
                if goal == .quit, habit.kind == .check { habit.target = 0 }
                if goal == .build, habit.kind == .check { habit.target = 1 }
            }
            Picker(L("tally.editor.kind"), selection: $habit.kind) {
                ForEach(HabitKind.allCases, id: \.self) { kind in
                    Text(L("tally.kind.\(kind.rawValue)")).tag(kind)
                }
            }
            .onChange(of: habit.kind) { _, kind in
                switch kind {
                case .check: habit.target = habit.goal == .build ? 1 : 0; habit.step = 1
                case .count: habit.target = habit.goal == .build ? 1 : 0; habit.step = 1
                case .duration: habit.target = habit.goal == .build ? 1800 : 0; habit.step = 300
                }
                targetText = Self.text(for: habit.target, kind: kind)
                stepText = Self.text(for: habit.step, kind: kind)
            }
            if habit.kind != .check {
                HStack {
                    Text(habit.goal == .build ? L("tally.editor.target") : L("tally.editor.limit"))
                    Spacer()
                    TextField("0", text: $targetText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110)
                        .onChange(of: targetText) { _, text in habit.target = Self.value(text, kind: habit.kind) ?? habit.target }
                    Text(habit.kind == .duration ? L("tally.entry.minutes") : "")
                        .foregroundStyle(.secondary)
                }
                if habit.kind == .count {
                    HStack {
                        Text(L("tally.editor.unit"))
                        Spacer()
                        TextField(L("tally.editor.unitPlaceholder"), text: $habit.unit)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 160)
                    }
                }
                HStack {
                    Text(L("tally.editor.step"))
                    Spacer()
                    TextField("1", text: $stepText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110)
                        .onChange(of: stepText) { _, text in habit.step = max(Self.value(text, kind: habit.kind) ?? habit.step, 0.01) }
                    Text(habit.kind == .duration ? L("tally.entry.minutes") : habit.unit)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text(L("tally.editor.type"))
        } footer: {
            Text(goalFooter)
                .foregroundStyle(Color.tallyAccent)
        }
    }

    private var goalFooter: String {
        let target = Format.value(habit.effectiveTarget, of: habit)
        let frequency = Format.frequency(habit.frequency, clock: model.clock)
        switch (habit.goal, habit.kind) {
        case (.build, .check): return L("tally.editor.summaryCheck", frequency)
        case (.build, _): return L("tally.editor.summaryBuild", target, frequency)
        case (.quit, .check): return L("tally.editor.summaryQuitCheck", frequency)
        case (.quit, _): return L("tally.editor.summaryQuit", target, frequency)
        }
    }

    private var scheduleSection: some View {
        Section(L("tally.editor.schedule")) {
            FrequencyEditor(frequency: $habit.frequency, allowsPeriodic: habit.goal == .build)
            Picker(L("tally.editor.timeOfDay"), selection: $habit.timeOfDay) {
                ForEach(TimeOfDay.allCases, id: \.self) { time in
                    Text(L("tally.time.\(time.rawValue)")).tag(time)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var datesSection: some View {
        Section(L("tally.editor.dates")) {
            DatePicker(L("tally.editor.start"), selection: Binding(
                get: { habit.startDay.date(calendar: model.clock.calendar) },
                set: { habit.startDay = Day(date: $0, calendar: model.clock.calendar) }
            ), displayedComponents: .date)
            Toggle(L("tally.editor.hasEnd"), isOn: $hasEndDate)
            if hasEndDate {
                DatePicker(L("tally.editor.end"), selection: Binding(
                    get: { (habit.endDay ?? habit.startDay.adding(days: 30)).date(calendar: model.clock.calendar) },
                    set: { habit.endDay = Day(date: $0, calendar: model.clock.calendar) }
                ), in: habit.startDay.date(calendar: model.clock.calendar)..., displayedComponents: .date)
            }
        }
    }

    // MARK: - Actions

    private func apply(_ template: HabitTemplates.Template) {
        habit.name = L("tally.template.\(template.key)")
        habit.icon = template.icon
        habit.color = template.color
        habit.kind = template.kind
        habit.target = template.target
        habit.unit = template.unit.isEmpty ? "" : L("tally.unit.\(template.unit)")
        habit.step = template.step
        habit.goal = template.goal
        habit.timeOfDay = template.time
        targetText = Self.text(for: template.target, kind: template.kind)
        stepText = Self.text(for: template.step, kind: template.kind)
    }

    private func save() {
        var result = habit
        result.name = result.name.trimmingCharacters(in: .whitespaces)
        result.notes = result.notes.trimmingCharacters(in: .whitespaces)
        result.endDay = hasEndDate ? max(result.endDay ?? result.startDay.adding(days: 30), result.startDay) : nil
        if result.kind == .check { result.target = result.goal == .build ? 1 : 0 }
        model.save(result)
        dismiss()
    }

    /// Durations are edited in minutes, stored in seconds.
    static func text(for value: Double, kind: HabitKind) -> String {
        CSVExchange.plain(kind == .duration ? (value / 60).rounded() : value)
    }

    static func value(_ text: String, kind: HabitKind) -> Double? {
        guard let number = Double(text.replacingOccurrences(of: ",", with: ".")), number >= 0 else { return nil }
        return kind == .duration ? number * 60 : number
    }
}

/// Daily / weekdays / N per week / N per month / every N days.
struct FrequencyEditor: View {
    @Binding var frequency: Frequency
    var allowsPeriodic: Bool
    @Environment(TallyModel.self) private var model

    private enum Mode: String, CaseIterable { case daily, weekdays, perWeek, perMonth, everyN }

    private var mode: Mode {
        switch frequency {
        case .daily: .daily
        case .weekdays: .weekdays
        case .timesPerWeek: .perWeek
        case .timesPerMonth: .perMonth
        case .everyNDays: .everyN
        }
    }

    var body: some View {
        Picker(L("tally.editor.frequency"), selection: Binding(get: { mode }, set: { setMode($0) })) {
            ForEach(Mode.allCases.filter { allowsPeriodic || ($0 != .perWeek && $0 != .perMonth) }, id: \.self) { mode in
                Text(L("tally.freqMode.\(mode.rawValue)")).tag(mode)
            }
        }
        switch frequency {
        case .weekdays(let days):
            HStack(spacing: 6) {
                ForEach(model.clock.orderedWeekdays, id: \.self) { weekday in
                    let on = days.contains(weekday)
                    Button {
                        var updated = days
                        if on { updated.remove(weekday) } else { updated.insert(weekday) }
                        if !updated.isEmpty { frequency = .weekdays(updated) }
                    } label: {
                        Text(Format.veryShortWeekday(weekday))
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(on ? Color.tallyAccent : Color(.tertiarySystemFill), in: Circle())
                            .foregroundStyle(on ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        case .timesPerWeek(let n):
            Stepper(LPlural("tally.plural.timesPerWeek", n), value: Binding(get: { n }, set: { frequency = .timesPerWeek($0) }), in: 1...7)
        case .timesPerMonth(let n):
            Stepper(LPlural("tally.plural.timesPerMonth", n), value: Binding(get: { n }, set: { frequency = .timesPerMonth($0) }), in: 1...31)
        case .everyNDays(let n):
            Stepper(LPlural("tally.plural.everyNDays", n), value: Binding(get: { n }, set: { frequency = .everyNDays($0) }), in: 2...90)
        case .daily:
            EmptyView()
        }
    }

    private func setMode(_ mode: Mode) {
        switch mode {
        case .daily: frequency = .daily
        case .weekdays: frequency = .weekdays([2, 3, 4, 5, 6])
        case .perWeek: frequency = .timesPerWeek(3)
        case .perMonth: frequency = .timesPerMonth(10)
        case .everyN: frequency = .everyNDays(2)
        }
    }
}

/// Reminder times of a habit, each with its own weekdays, and an optional message.
struct RemindersSection: View {
    @Binding var habit: Habit
    @Environment(TallyModel.self) private var model

    var body: some View {
        Section {
            ForEach($habit.reminders) { $reminder in
                VStack(alignment: .leading, spacing: 8) {
                    DatePicker(L("tally.reminder.time"), selection: Binding(
                        get: { Calendar.tally.date(from: DateComponents(hour: reminder.hour, minute: reminder.minute)) ?? Date() },
                        set: {
                            let parts = Calendar.tally.dateComponents([.hour, .minute], from: $0)
                            reminder.hour = parts.hour ?? 9
                            reminder.minute = parts.minute ?? 0
                        }
                    ), displayedComponents: .hourAndMinute)
                    HStack(spacing: 4) {
                        ForEach(model.clock.orderedWeekdays, id: \.self) { weekday in
                            let on = reminder.weekdays.isEmpty || reminder.weekdays.contains(weekday)
                            Button {
                                var days = reminder.weekdays.isEmpty ? Set(1...7) : reminder.weekdays
                                if on { days.remove(weekday) } else { days.insert(weekday) }
                                reminder.weekdays = days.count == 7 ? [] : days
                            } label: {
                                Text(Format.veryShortWeekday(weekday))
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 26)
                                    .background(on ? Color.tallyAccent.opacity(0.85) : Color(.tertiarySystemFill), in: Capsule())
                                    .foregroundStyle(on ? .white : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .onDelete { habit.reminders.remove(atOffsets: $0) }
            Button {
                let last = habit.reminders.last
                let hour = last.map { min($0.hour + 3, 22) } ?? defaultHour
                habit.reminders.append(Reminder(hour: hour, minute: 0))
            } label: {
                Label(L("tally.reminder.add"), systemImage: "bell.badge")
            }
            if !habit.reminders.isEmpty {
                TextField(L("tally.reminder.message"), text: $habit.reminderMessage)
            }
        } header: {
            Text(L("tally.reminder.title"))
        } footer: {
            if !model.remindersEnabled && !habit.reminders.isEmpty {
                Text(L("tally.reminder.disabledFooter"))
            }
        }
    }

    private var defaultHour: Int {
        switch habit.timeOfDay {
        case .morning: 8
        case .afternoon: 13
        case .evening: 20
        case .anytime: 9
        }
    }
}

/// The palette as a row of swatches, plus a system color picker for anything else.
struct ColorRow: View {
    @Binding var color: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("tally.editor.color"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                ForEach(Palette.colors, id: \.self) { hex in
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(height: 30)
                        .overlay {
                            if hex.lowercased() == color.lowercased() {
                                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.white)
                            }
                        }
                        .onTapGesture { color = hex }
                        .accessibilityAddTraits(.isButton)
                }
            }
            ColorPicker(L("tally.editor.customColor"), selection: Binding(
                get: { Color(hex: color) },
                set: { color = $0.hexString ?? color }
            ), supportsOpacity: false)
            .font(.subheadline)
        }
        .padding(.vertical, 4)
    }
}

extension Color {
    var hexString: String? {
        let resolved = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard resolved.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        let clamp = { (v: CGFloat) in Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", clamp(r), clamp(g), clamp(b))
    }
}
