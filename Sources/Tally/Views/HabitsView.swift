import SwiftUI
import TallyCore

/// All habits: order, groups, archive. Tapping a habit opens its statistics.
struct HabitsView: View {
    @Environment(TallyModel.self) private var model
    @State private var groupEditor: HabitGroup?
    @State private var groupName = ""
    @State private var showsGroupEditor = false

    var body: some View {
        NavigationStack {
            List {
                let active = model.filtered(model.activeHabits)
                Section {
                    if active.isEmpty {
                        Text(L("tally.habits.none")).foregroundStyle(.secondary)
                    }
                    ForEach(active) { habit in
                        NavigationLink(value: habit) {
                            HabitRow(habit: habit)
                        }
                        .swipeActions(edge: .trailing) {
                            Button { model.setArchived(habit, true) } label: {
                                Label(L("tally.action.archive"), systemImage: "archivebox")
                            }
                            .tint(.indigo)
                        }
                        .swipeActions(edge: .leading) {
                            Button { model.editorRequest = .init(habit: habit) } label: {
                                Label(L("tally.action.edit"), systemImage: "pencil")
                            }
                            .tint(.orange)
                        }
                    }
                    .onMove { model.move(from: $0, to: $1, in: active) }
                } header: {
                    Text(L("tally.habits.active", active.count))
                } footer: {
                    Text(L("tally.habits.footer"))
                }

                Section(L("tally.group.title")) {
                    ForEach(model.groups) { group in
                        Button {
                            groupEditor = group
                            groupName = group.name
                            showsGroupEditor = true
                        } label: {
                            HStack {
                                Label(group.name, systemImage: "folder")
                                Spacer()
                                Text("\(model.activeHabits.filter { $0.groupID == group.id }.count)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
                        .swipeActions {
                            Button(role: .destructive) { model.delete(group) } label: {
                                Label(L("tally.action.delete"), systemImage: "trash")
                            }
                        }
                    }
                    Button {
                        groupEditor = nil
                        groupName = ""
                        showsGroupEditor = true
                    } label: {
                        Label(L("tally.group.new"), systemImage: "folder.badge.plus")
                    }
                }

                Section {
                    NavigationLink {
                        ArchiveView()
                    } label: {
                        HStack {
                            Label(L("tally.archive.title"), systemImage: "archivebox")
                            Spacer()
                            Text("\(model.archivedHabits.count)").foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle(L("tally.tab.habits"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habitID: habit.id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { GroupFilterMenu() }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.editorRequest = .init(habit: nil)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(L("tally.habit.new"))
                }
            }
            .alert(groupEditor == nil ? L("tally.group.new") : L("tally.group.rename"), isPresented: $showsGroupEditor) {
                TextField(L("tally.group.name"), text: $groupName)
                Button(L("tally.common.cancel"), role: .cancel) {}
                Button(L("tally.common.save")) {
                    let name = groupName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    var group = groupEditor ?? HabitGroup(name: name)
                    group.name = name
                    model.save(group)
                }
            }
        }
    }
}

/// Icon, name, frequency and current streak of a habit in lists.
struct HabitRow: View {
    let habit: Habit
    @Environment(TallyModel.self) private var model

    var body: some View {
        let streak = HabitRules.currentStreak(habit, entries: model.entryMap(habit), today: model.today, clock: model.clock)
        HStack(spacing: 12) {
            Text(habit.icon)
                .font(.title3)
                .frame(width: 34, height: 34)
                .background(Color(hex: habit.color).opacity(0.22), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if habit.isPaused(on: model.today) {
                Image(systemName: "pause.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(L("tally.state.paused"))
            }
            if streak > 0 {
                Label(Format.streak(streak, of: habit), systemImage: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .labelStyle(TintedIconLabelStyle(tint: .orange))
            }
        }
    }

    private var details: String {
        var parts = [Format.frequency(habit.frequency, clock: model.clock)]
        if habit.kind != .check { parts.append(Format.value(habit.effectiveTarget, of: habit)) }
        if habit.goal == .quit { parts.append(L("tally.goal.quit")) }
        if let group = model.group(habit.groupID) { parts.append(group.name) }
        if !habit.reminders.isEmpty { parts.append("🔔 " + habit.reminders.map { Format.time(hour: $0.hour, minute: $0.minute) }.joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }
}

/// Archived habits keep their history; they can be restored or deleted for good.
struct ArchiveView: View {
    @Environment(TallyModel.self) private var model
    @State private var toDelete: Habit?

    var body: some View {
        List {
            if model.archivedHabits.isEmpty {
                Text(L("tally.archive.empty")).foregroundStyle(.secondary)
            }
            ForEach(model.archivedHabits) { habit in
                NavigationLink(value: habit) {
                    HabitRow(habit: habit)
                }
                .swipeActions(edge: .leading) {
                    Button { model.setArchived(habit, false) } label: {
                        Label(L("tally.action.unarchive"), systemImage: "tray.and.arrow.up")
                    }
                    .tint(.green)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { toDelete = habit } label: {
                        Label(L("tally.action.delete"), systemImage: "trash")
                    }
                }
            }
        }
        .navigationTitle(L("tally.archive.title"))
        .confirmationDialog(L("tally.editor.deleteConfirm"), isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                            titleVisibility: .visible) {
            Button(L("tally.action.delete"), role: .destructive) {
                if let toDelete { model.delete(toDelete) }
                toDelete = nil
            }
        }
    }
}
