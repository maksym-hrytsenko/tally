import SwiftUI
import TallyCore

/// Edits one day of one habit: exact value, skip, note. Opened from the card menu and
/// from the calendar of the detail screen, so past days can be corrected.
struct EntrySheet: View {
    let habit: Habit
    let day: Day
    @Environment(TallyModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var value: Double = 0
    @State private var text = ""
    @State private var skipped = false
    @State private var note = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(habit.icon).font(.largeTitle)
                        VStack(alignment: .leading) {
                            Text(habit.name).font(.headline)
                            Text(Format.dayTitle(day, clock: model.clock, style: "EEEE, d MMMM"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section(L("tally.entry.value")) {
                    valueEditor
                }
                .disabled(skipped)
                Section {
                    Toggle(L("tally.entry.skip"), isOn: $skipped)
                } footer: {
                    Text(L("tally.entry.skipFooter"))
                }
                Section(L("tally.entry.note")) {
                    TextField(L("tally.entry.notePlaceholder"), text: $note, axis: .vertical)
                        .lineLimit(2...6)
                }
            }
            .navigationTitle(L("tally.entry.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("tally.common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("tally.common.save")) { save() }.bold()
                }
            }
            .onAppear(perform: load)
        }
    }

    @ViewBuilder
    private var valueEditor: some View {
        switch habit.kind {
        case .check:
            Toggle(habit.goal == .build ? L("tally.entry.done") : L("tally.entry.slipped"), isOn: Binding(
                get: { value > 0 },
                set: { value = $0 ? 1 : 0 }
            ))
        case .count:
            HStack {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.title2.monospacedDigit())
                    .onChange(of: text) { _, new in
                        value = Double(new.replacingOccurrences(of: ",", with: ".")) ?? value
                    }
                Text(habit.unit).foregroundStyle(.secondary)
                Stepper("", value: Binding(get: { value }, set: { setValue($0) }), in: 0...1_000_000, step: habit.step)
                    .labelsHidden()
            }
            quickButtons([habit.step, habit.step * 5, habit.effectiveTarget].filter { $0 > 0 })
            Text(L("tally.entry.target", Format.value(habit.effectiveTarget, of: habit)))
                .font(.footnote)
                .foregroundStyle(.secondary)
        case .duration:
            HStack {
                TextField("0", text: $text)
                    .keyboardType(.numberPad)
                    .font(.title2.monospacedDigit())
                    .onChange(of: text) { _, new in
                        value = (Double(new) ?? value / 60) * 60
                    }
                Text(L("tally.entry.minutes")).foregroundStyle(.secondary)
                Stepper("", value: Binding(get: { value }, set: { setValue($0) }), in: 0...86_400, step: 300)
                    .labelsHidden()
            }
            quickButtons([300, 900, habit.effectiveTarget])
            if day == model.today {
                Button {
                    dismiss()
                    model.timerHabit = habit
                } label: {
                    Label(L("tally.action.timer"), systemImage: "timer")
                }
            }
        }
    }

    private func quickButtons(_ steps: [Double]) -> some View {
        HStack {
            ForEach(Array(Set(steps)).sorted(), id: \.self) { step in
                Button("+\(Format.value(step, of: habit))") { setValue(value + step) }
                    .buttonStyle(.bordered)
                    .font(.footnote)
            }
            Spacer()
        }
    }

    private func setValue(_ new: Double) {
        value = max(new, 0)
        text = habit.kind == .duration ? String(Int((value / 60).rounded())) : CSVExchange.plain(value)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let entry = model.entry(habit, on: day)
        skipped = entry?.skipped ?? false
        note = entry?.note ?? ""
        setValue(entry?.value ?? 0)
    }

    private func save() {
        var entry = model.entry(habit, on: day) ?? Entry(habitID: habit.id, day: day)
        if skipped {
            entry.skipped = true
            entry.value = 0
        } else {
            entry.skipped = false
            entry.value = value
        }
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        model.setEntry(entry)
        dismiss()
    }
}
