// swift-tools-version:6.0
import PackageDescription

// Tally as a Pocket module and as a standalone app. Inside the hub this package sits next
// to pocket-kit (../pocket-kit); for standalone work keep pocket-kit cloned next to it.
// The standalone app (Standalone/) wraps the same products.
let package = Package(
    name: "tally",
    defaultLocalization: "uk",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "Tally", targets: ["Tally"]),
        // Widgets for the host's widget extension (Pocket generates one from pocket-module.json).
        .library(name: "TallyWidgets", targets: ["TallyWidgets"]),
    ],
    dependencies: [
        .package(name: "pocket-kit", path: "../pocket-kit"),
    ],
    targets: [
        // Model, schedule/streak/stat rules, formats, localized strings. No UI, no storage.
        .target(name: "TallyCore", resources: [.process("Resources")]),
        // SQLite store in the shared App Group container, backups.
        .target(name: "TallyStorage", dependencies: ["TallyCore"]),
        // Screens, reminders and the hub entry point.
        .target(
            name: "Tally",
            dependencies: [
                "TallyCore",
                "TallyStorage",
                .product(name: "PocketKit", package: "pocket-kit"),
            ],
            resources: [.process("Resources")]
        ),
        // Home and Lock Screen widgets with interactive buttons (App Intents).
        .target(name: "TallyWidgets", dependencies: ["TallyCore", "TallyStorage"]),
        .testTarget(name: "TallyCoreTests", dependencies: ["TallyCore"]),
        .testTarget(name: "TallyStorageTests", dependencies: ["TallyStorage"]),
    ],
    swiftLanguageModes: [.v5]
)
