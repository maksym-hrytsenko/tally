import SwiftUI
import PocketKit
import TallyCore

/// Entry point the Pocket hub uses (see `entry` in pocket-module.json).
public enum TallyModule: HubModule {
    public static var manifest: ModuleManifest {
        ModuleManifest(
            name: L("tally.name"),
            summary: L("tally.summary"),
            icon: ModuleIcon(image: "TallyIcon", bundle: .module, symbol: "checkmark.circle", tint: .pink),
            presentation: .fullScreen,
            settings: settings
        )
    }

    /// The same keys as Tally's own settings screen, so both stay in sync.
    static var settings: [ModuleSetting] {
        [
            .choice(SettingKey.theme, title: L("tally.settings.theme"),
                    options: AppTheme.allCases.map { .init(value: $0.rawValue, title: L("tally.theme.\($0.rawValue)")) },
                    default: AppTheme.dark.rawValue),
            .choice(SettingKey.language, title: L("tally.settings.language"),
                    options: AppLanguage.allCases.map { .init(value: $0.rawValue, title: L("tally.language.\($0.rawValue)")) },
                    default: AppLanguage.system.rawValue),
            .stepper(SettingKey.weekStart, title: L("tally.settings.weekStart"), range: 1...7, default: 2,
                     valueLabel: { Format.weekdaySymbol($0) }),
            .stepper(SettingKey.dayEndHour, title: L("tally.settings.dayEnd"), footer: L("tally.settings.dayEndFooter"),
                     range: 0...6, default: 0, valueLabel: { Format.time(hour: $0, minute: 0) }),
            .toggle(SettingKey.remindersEnabled, title: L("tally.settings.reminders"), default: true),
            .toggle(SettingKey.eveningCheck, title: L("tally.settings.eveningCheck"), default: true),
            .stepper(SettingKey.eveningCheckHour, title: L("tally.settings.eveningCheckHour"), range: 18...23, default: 22,
                     valueLabel: { Format.time(hour: $0, minute: 0) }),
        ]
    }

    static var settingDefaults: [String: Any] {
        var values = Dictionary(uniqueKeysWithValues: settings.map { ($0.key, $0.defaultValue) })
        values[SettingKey.showNotDue] = false
        return values
    }

    /// Reminders and widget changes must be picked up while the module is closed:
    /// plan on launch and on every hub refresh, answer notification buttons without the screen.
    public static func didLaunch(context: ModuleContext) {
        let model = TallyRuntime.model(for: context)
        context.onRefresh { await model.refresh() }
        context.onNotificationTap { payload in
            Task { await model.handleNotification(payload) }
        }
        context.onOpenRoute { route in model.open(route: route) }
        Task { await model.refresh() }
    }

    public static func makeRootView(context: ModuleContext) -> some View {
        TallyRootView(context: context)
    }
}
