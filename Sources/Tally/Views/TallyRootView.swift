import SwiftUI
import PocketKit
import TallyCore

/// The whole app: tabs Today, Habits, Statistics, Settings. Used by the hub module and
/// by the standalone app (`showsHubButton: false`).
public struct TallyRootView: View {
    private let context: ModuleContext
    private let showsHubButton: Bool
    @State private var model: TallyModel
    @Environment(\.scenePhase) private var scenePhase

    public init(context: ModuleContext, showsHubButton: Bool = true) {
        self.context = context
        self.showsHubButton = showsHubButton
        _model = State(initialValue: TallyRuntime.model(for: context))
    }

    public var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            TodayView(exitToHub: showsHubButton ? { context.exitToHub() } : nil)
                .tabItem { Label(L("tally.tab.today"), systemImage: "checkmark.circle") }
                .tag(TallyTab.today)
            HabitsView()
                .tabItem { Label(L("tally.tab.habits"), systemImage: "list.bullet") }
                .tag(TallyTab.habits)
            StatsView()
                .tabItem { Label(L("tally.tab.stats"), systemImage: "chart.bar.xaxis") }
                .tag(TallyTab.stats)
            SettingsView()
                .tabItem { Label(L("tally.tab.settings"), systemImage: "gearshape") }
                .tag(TallyTab.settings)
        }
        .tint(.tallyAccent)
        .environment(model)
        .environment(\.locale, Localization.locale)
        .id(model.language)
        .preferredColorScheme(model.theme.colorScheme)
        .sheet(item: $model.editorRequest) { request in
            HabitEditorView(habit: request.habit)
                .environment(model)
                .preferredColorScheme(model.theme.colorScheme)
        }
        .sheet(item: $model.timerHabit) { habit in
            TimerSheet(habit: habit)
                .environment(model)
                .presentationDetents([.medium, .large])
                .preferredColorScheme(model.theme.colorScheme)
        }
        .toast($model.toast)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
        .task { await model.refresh() }
    }
}
