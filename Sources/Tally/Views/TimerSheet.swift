import SwiftUI
import TallyCore

/// Timer for duration habits. The start moment is stored, so the timer keeps running
/// while the app is closed; "Finish" adds the elapsed time to the day.
struct TimerSheet: View {
    let habit: Habit
    @Environment(TallyModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let timer = model.timers[habit.id]
        let day = timer?.day ?? model.today
        let logged = model.entry(habit, on: day)?.value ?? 0
        let color = Color(hex: habit.color)
        NavigationStack {
            VStack(spacing: 28) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let running = timer.map { context.date.timeIntervalSince($0.startedAt) } ?? 0
                    let total = logged + running
                    ZStack {
                        ProgressRing(progress: total / habit.effectiveTarget, color: color, lineWidth: 14)
                        VStack(spacing: 6) {
                            Text(habit.icon).font(.system(size: 40))
                            Text(Format.clock(timer == nil ? logged : running))
                                .font(.system(size: 48, weight: .semibold, design: .rounded).monospacedDigit())
                            Text(L("tally.timer.total", Format.duration(total), Format.duration(habit.effectiveTarget)))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 260, height: 260)
                }
                HStack(spacing: 16) {
                    if timer == nil {
                        Button {
                            model.startTimer(habit, day: model.today)
                        } label: {
                            Label(L("tally.timer.start"), systemImage: "play.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(color)
                    } else {
                        Button(role: .destructive) {
                            model.cancelTimer(habit)
                        } label: {
                            Label(L("tally.timer.discard"), systemImage: "xmark").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        Button {
                            model.stopTimer(habit)
                            dismiss()
                        } label: {
                            Label(L("tally.timer.finish"), systemImage: "stop.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(color)
                    }
                }
                .controlSize(.large)
                .padding(.horizontal, 24)
                Text(L("tally.timer.hint"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .padding(.top, 12)
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("tally.common.close")) { dismiss() }
                }
            }
        }
    }
}
