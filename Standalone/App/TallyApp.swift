import SwiftUI
import UserNotifications
import PocketKit
import Tally

/// Tally outside the Pocket hub: creates the module context the hub would provide (own
/// defaults suite and storage folder), routes notification taps and `tally://` links the
/// way the hub routes `pockethub://`, and shows the same root view.
@main
struct TallyApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            TallyRootView(context: StandaloneHost.context, showsHubButton: false)
                .onOpenURL { url in StandaloneHost.open(url) }
        }
    }
}

@MainActor
enum StandaloneHost {
    static let context: ModuleContext = {
        let id = "tally"
        let defaults = UserDefaults(suiteName: ModuleContext.defaultsSuiteName(for: id)) ?? .standard
        TallyModule.manifest.settings.registerDefaults(in: defaults)
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let context = ModuleContext(moduleID: id, defaults: defaults,
                                    storageDirectory: support.appendingPathComponent("Modules/\(id)", isDirectory: true),
                                    moduleName: "Tally")
        TallyModule.didLaunch(context: context)
        #if DEBUG
        if let route = UserDefaults.standard.string(forKey: "tallyRoute") {
            context.deliverRoute(route)
        }
        #endif
        return context
    }()

    /// `tally://tally/<route>` from the widgets.
    static func open(_ url: URL) {
        guard url.scheme == "tally" else { return }
        context.deliverRoute(url.path(percentEncoded: false).trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    }
}

/// Shows banners in the foreground and routes notification taps and buttons, as the hub does.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        MainActor.assumeIsolated { _ = StandaloneHost.context }
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        var payload = ModuleNotifier.stringPayload(response.notification.request.content.userInfo)
        let action = response.actionIdentifier
        guard action != UNNotificationDismissActionIdentifier else { return }
        let isTap = action == UNNotificationDefaultActionIdentifier
        let link = payload[ModuleNotifier.linkKey].flatMap(ModuleLink.init(string:))
        payload[ModuleNotifier.moduleKey] = nil
        payload[ModuleNotifier.linkKey] = nil
        await MainActor.run { [payload] in
            var payload = payload
            let context = StandaloneHost.context
            if !isTap {
                // Category actions arrive qualified ("tally.done"); the module expects its local id.
                guard let local = context.notifier.localID(from: action) else { return }
                payload[ModuleNotifier.actionKey] = local
            }
            context.deliverNotificationTap(payload)
            if isTap, let link {
                context.deliverRoute(link.route)
            }
        }
    }
}
