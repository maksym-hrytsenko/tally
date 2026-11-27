import SwiftUI
import TallyCore

/// A habit row of the Today screen: the habit color fills the card as the day's
/// progress grows; the streak sits in the top corner.
struct HabitCard: View {
    var item: DayItem
    var isRunning: Bool
    var onTap: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(TallyModel.self) private var model

    private var color: Color { Color(hex: item.habit.color) }

    private var fillProgress: Double {
        if item.isSkipped || item.isPaused { return 0 }
        if item.habit.goal == .quit { return item.value > item.habit.effectiveTarget ? 1 : 0 }
        return item.progress
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Text(item.habit.icon)
                    .font(.system(size: 22))
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.habit.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                trailing
            }
            .padding(.horizontal, 12)
            .frame(minHeight: TallyStyle.cardHeight)
            .background { background }
            .overlay(alignment: .topTrailing) { streakBadge }
            .clipShape(RoundedRectangle(cornerRadius: TallyStyle.cardRadius, style: .continuous))
            .overlay {
                if item.isSkipped {
                    RoundedRectangle(cornerRadius: TallyStyle.cardRadius, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: TallyStyle.cardRadius, style: .continuous))
            .opacity(item.isPaused ? 0.6 : 1)
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(L("tally.card.hint"))
    }

    private var subtitle: String? {
        var parts: [String] = []
        if let done = item.periodDone, let required = item.periodRequired {
            let key = item.habit.frequency == .timesPerMonth(required) ? "tally.card.periodMonth" : "tally.card.periodWeek"
            parts.append(L(key, done, required))
        }
        if item.isPaused, let pause = item.habit.pause(on: model.selectedDay) {
            return Format.pause(pause, clock: model.clock)
        }
        if !item.habit.notes.isEmpty { parts.append(item.habit.notes) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var trailing: some View {
        if item.isPaused {
            Image(systemName: "pause.circle")
                .font(.title3)
                .foregroundStyle(.secondary)
                .accessibilityLabel(L("tally.state.paused"))
        } else if item.isSkipped {
            Text(L("tally.state.skipped"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        } else if isRunning, let timer = model.timers[item.habit.id] {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Label(Format.clock(item.value + context.date.timeIntervalSince(timer.startedAt)), systemImage: "timer")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            }
        } else if item.isSuccess && item.habit.kind == .check && item.habit.goal == .build {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .symbolRenderingMode(.hierarchical)
        } else {
            Text(Format.progress(item.value, of: item.habit))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private var background: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                TallyStyle.cardBackground(color, scheme: scheme)
                Rectangle()
                    .fill(item.habit.goal == .quit ? Color.red.opacity(0.55) : TallyStyle.fill(color, scheme: scheme))
                    .frame(width: proxy.size.width * fillProgress)
                    .animation(.spring(duration: 0.35), value: fillProgress)
            }
        }
    }

    @ViewBuilder
    private var streakBadge: some View {
        if item.streak > 0 {
            HStack(spacing: 2) {
                Image(systemName: "flame.fill").foregroundStyle(.orange)
                Text(Format.streak(item.streak, of: item.habit))
            }
            .font(.system(size: 10, weight: .semibold))
            .padding(.top, 5)
            .padding(.trailing, 10)
        }
    }
}

struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
