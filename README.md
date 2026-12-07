<p align="center"><img src="branding/logo.png" width="560" alt="Tally"></p>

# Tally

iOS habit tracker with flexible schedules, statistics and interactive widgets. Runs on its own or as a module of the [Pocket](https://github.com/maksym-hrytsenko/pocket) hub. Data stays on the device.

[Українська версія](README.uk.md)

## Features

- **Habits:** yes/no, quantity or timed; build or quit; daily, on chosen weekdays, N times a week or month, or every N days.
- **Today:** progress rings for the week and cards that fill as a habit progresses. Tap to log, long-press for notes, skips and exact values.
- **Statistics:** streaks, completion rate, month calendar, charts, and weekly, monthly and yearly reports.
- **Widgets:** three Home Screen sizes with check-off buttons, plus Lock Screen widgets.
- **Reminders** with "Done" and "In 10 min" buttons.
- **Data:** SQLite, JSON and CSV export and import, automatic daily backups.

## Tech stack

Swift, SwiftUI, WidgetKit, SQLite, XcodeGen. Interface in English, Ukrainian and Russian.

## Run it

Requires Xcode 26+, `xcodegen` and [`pocket-kit`](https://github.com/maksym-hrytsenko/pocket-kit) in `../pocket-kit`.

```bash
make test      # rules, formats, storage, localization
make app       # standalone app with widgets in the simulator
make device    # standalone app on an iPhone
```

Documentation (in Ukrainian): [architecture](docs/ARCHITECTURE.md), [data model](docs/DATA_MODEL.md), [features](docs/FEATURES.md), [widgets](docs/WIDGETS.md).
