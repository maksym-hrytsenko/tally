import SwiftUI
import TallyCore

/// Ready-made habits for a quick start in the editor.
enum HabitTemplates {
    struct Template {
        var key: String
        var icon: String
        var color: String
        var kind: HabitKind = .check
        var target: Double = 1
        var unit = ""
        var step: Double = 1
        var goal: HabitGoal = .build
        var time: TimeOfDay = .anytime
    }

    static let all: [Template] = [
        Template(key: "water", icon: "💧", color: "#38B6FF", kind: .count, target: 2000, unit: "ml", step: 250),
        Template(key: "read", icon: "📚", color: "#FFB547", kind: .count, target: 20, unit: "pages", step: 5, time: .evening),
        Template(key: "meditate", icon: "🧘", color: "#7B6CF6", kind: .duration, target: 600, step: 300, time: .morning),
        Template(key: "walk", icon: "🚶", color: "#4CD08A", kind: .count, target: 8000, unit: "steps", step: 1000),
        Template(key: "workout", icon: "🏋️", color: "#FF5C74"),
        Template(key: "vitamins", icon: "💊", color: "#F5D547", time: .morning),
        Template(key: "stretch", icon: "🤸", color: "#2EC4B6", kind: .duration, target: 900, step: 300),
        Template(key: "journal", icon: "✍️", color: "#C98B6B", time: .evening),
        Template(key: "sleep", icon: "😴", color: "#4D7CFE", time: .evening),
        Template(key: "noSugar", icon: "🍬", color: "#F062C0", target: 0, goal: .quit),
        Template(key: "noSmoking", icon: "🚭", color: "#8E9AAF", kind: .count, target: 0, unit: "pcs", goal: .quit),
    ]

    static let icons: [String] = [
        "✅", "💧", "📚", "🧘", "🏃", "🚶", "🏋️", "🤸", "🚴", "🏊", "⚽️", "🎾",
        "💊", "🥗", "🍎", "🥦", "☕️", "🍵", "🚭", "🍬", "🍷", "📵", "😴", "🛏️",
        "🧴", "🫧", "🪥", "🚿", "💆", "⚖️", "❤️", "🧠", "✍️", "📝", "📖", "🎓",
        "💻", "🧑‍💻", "🎸", "🎹", "🎨", "📷", "🗣️", "🇬🇧", "🌱", "🌞", "🌙", "🧹",
        "🧺", "🍳", "🛒", "💰", "📈", "🙏", "👨‍👩‍👧", "🐶", "🌿", "🚰", "🦷", "👀",
        "⏰", "📅", "🎯", "🔥", "⭐️", "🏆", "🧩", "♟️", "🎧", "🙂", "📞", "✉️",
    ]
}

/// Emoji grid for the habit icon, plus a field for any other emoji.
struct IconPicker: View {
    @Binding var icon: String
    var color: Color
    @Environment(\.dismiss) private var dismiss
    @State private var custom = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(icon)
                        .font(.system(size: 44))
                        .frame(width: 72, height: 72)
                        .background(color.opacity(0.22), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    TextField(L("tally.icon.custom"), text: $custom)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: custom) { _, value in
                            if let emoji = value.last(where: { $0.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.properties.isEmoji && $0.value > 0x238C } }) {
                                icon = String(emoji)
                            }
                        }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
                    ForEach(HabitTemplates.icons, id: \.self) { emoji in
                        Button {
                            icon = emoji
                            dismiss()
                        } label: {
                            Text(emoji)
                                .font(.system(size: 30))
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(emoji == icon ? color.opacity(0.3) : Color(.secondarySystemGroupedBackground),
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("tally.icon.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
