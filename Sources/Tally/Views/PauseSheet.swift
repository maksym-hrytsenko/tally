import SwiftUI
import TallyCore

/// Puts a habit on hold for an objective reason (illness, injury, travel): from a day,
/// until a day or until resumed by hand. Paused days do not count against the habit.
struct PauseSheet: View {
    let habit: Habit
    var startDay: Day
    @Environment(TallyModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var reason: PauseReason = .illness
    @State private var start = Date()
    @State private var hasEnd = false
    @State private var end = Date()
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(habit.icon).font(.title)
                        Text(habit.name).font(.headline)
                    }
                }
                Section(L("tally.pause.reason")) {
                    Picker(L("tally.pause.reason"), selection: $reason) {
                        ForEach(PauseReason.allCases, id: \.self) { reason in
                            Label(L("tally.pause.reason.\(reason.rawValue)"), systemImage: reason.symbol).tag(reason)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    TextField(L("tally.pause.notePlaceholder"), text: $note, axis: .vertical)
                        .lineLimit(1...3)
                }
                Section {
                    DatePicker(L("tally.pause.from"), selection: $start, displayedComponents: .date)
                    Toggle(L("tally.pause.hasEnd"), isOn: $hasEnd.animation())
                    if hasEnd {
                        DatePicker(L("tally.pause.to"), selection: $end, in: start..., displayedComponents: .date)
                    }
                } footer: {
                    Text(L("tally.pause.footer"))
                }
            }
            .navigationTitle(L("tally.pause.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("tally.common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("tally.pause.confirm")) { save() }.bold()
                }
            }
            .onAppear {
                start = startDay.date(calendar: model.clock.calendar)
                end = start.addingTimeInterval(6 * 86_400)
            }
        }
    }

    private func save() {
        let calendar = model.clock.calendar
        let from = Day(date: start, calendar: calendar)
        let to = hasEnd ? max(Day(date: end, calendar: calendar), from) : nil
        model.pause(habit, from: from, to: to, reason: reason, note: note)
        dismiss()
    }
}
