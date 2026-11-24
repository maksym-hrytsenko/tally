import AppIntents
import SwiftUI
import WidgetKit
import TallyWidgets

/// The standalone app's widget extension: exactly the widgets Pocket embeds.
@main
struct TallyStandaloneWidgets: WidgetBundle {
    var body: some Widget {
        TallyWidgetsEntry.widgets
    }
}

/// Registers the App Intents of the widget buttons, which live in the Swift package.
struct TallyStandaloneIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [TallyWidgetsEntry.self] }
}
