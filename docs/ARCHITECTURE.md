# Архітектура Tally

## Дві форми одного застосунку

```
              ┌──────────────── Swift-пакет tally ────────────────┐
              │ TallyCore     моделі, правила, формати, тексти     │
              │ TallyStorage  SQLite, App Group, резервні копії     │
              │ Tally         екрани, модель стану, нагадування,    │
              │               TallyModule: HubModule               │
              │ TallyWidgets  віджети й App Intent кнопок           │
              └───────────────────────────────────────────────────┘
                 ▲                         ▲
   Pocket (хаб)  │ apps.json,              │ Standalone/ (xcodegen)
   ModuleRegistry│ pocket-module.json      │ TallyApp + TallyWidgetsExtension
   PocketWidgets │ (widgets → розширення)  │ (той самий TallyRootView)
```

- **У хабі** Pocket підтягує пакет, реєструє `TallyModule` (`entry`) і генерує розширення `PocketWidgets` з `TallyWidgetsEntry` (`widgets.entry`). Модуль показується `.fullScreen` з власними вкладками й кнопкою повернення в хаб.
- **Окремо** `Standalone/` створює `ModuleContext` сам (власний `UserDefaults`-suite і тека), маршрутизує тапи сповіщень і посилання `tally://`, як це робить хаб, і вбудовує власне розширення віджетів з тим самим `TallyWidgetsEntry`.

Залежності: лише `pocket-kit` (тільки таргет `Tally`) і системні фреймворки (SwiftUI, Charts, WidgetKit, AppIntents, SQLite3, UserNotifications).

## Таргети

| Таргет | Що містить | Залежить від |
| --- | --- | --- |
| `TallyCore` | `Habit`, `Entry`, `HabitGroup`, `Day`, `DayClock` (логічний день, початок тижня), `HabitRules` (розклад, успіх, серії, відсотки), `DayPlanner` (список дня), `QuickLog` (дія дотику), `Backup` і `CSVExchange`, `Format`, локалізація `L()` / `LPlural()` і `Localizable.strings` | — |
| `TallyStorage` | `HabitStore` (SQLite), `StorageLocation` (App Group), `SharedSettings` (налаштування для віджетів), `BackupManager` | `TallyCore` |
| `Tally` | `TallyModule`, `TallyModel` (стан, дії, імпорт/експорт), `ReminderScheduler`, екрани | `TallyCore`, `TallyStorage`, `PocketKit` |
| `TallyWidgets` | `TallyWidgetsEntry`, `TodayWidget`, `LockScreenWidget`, `LogHabitIntent` | `TallyCore`, `TallyStorage` |

Правила обчислень (серії, відсотки, «чи на сьогодні») живуть лише в `HabitRules` / `DayPlanner`: застосунок, віджети, нагадування й тести беруть їх звідти, тож не розходяться. Опис правил — [DATA_MODEL.md](DATA_MODEL.md).

## Модулі застосунку за функціями

| Функція | Де |
| --- | --- |
| Звички (створення, редагування, групи, архів, порядок) | `HabitEditorView`, `HabitsView`, `IconPicker`, `TallyModel` |
| Розклад | `Frequency`, `HabitRules.isScheduled/isDue/period`, `FrequencyEditor` |
| Виконання | `Entry`, `QuickLog`, `TodayView`, `HabitCard`, `EntrySheet`, `TimerSheet` |
| Статистика | `HabitRules` (серії, відсотки, підсумки), `HabitDetailView`, `CalendarMonth`, `StatsView` |
| Віджети | `TallyWidgets` |
| Нагадування | `ReminderScheduler` через `context.notifier` |
| Сховище | `HabitStore`, `StorageLocation`, `BackupManager`, `Backup`, `CSVExchange` |
| Налаштування | `SettingsView`, `TallyModule.settings` (ті самі ключі показує екран налаштувань хабу) |

## Стан і потоки даних

1. `TallyModel` — один на запуск (`TallyRuntime`), створюється в `TallyModule.didLaunch`. Читає налаштування з `context.defaults`, відкриває `HabitStore` і тримає в пам'яті звички, групи й усі відмітки (`[UUID: [Day: Entry]]`; для особистого обсягу даних це кілобайти).
2. Кожна зміна йде в базу, після чого модель перечитує дані, просить WidgetKit оновити віджети й (із затримкою 0,6 с) переплановує нагадування.
3. Віджет пише в ту саму базу (кнопка), тому модель при кожній активації (`onRefresh` хабу або `scenePhase` в окремому застосунку) порівнює лічильник змін `meta.revision` і перечитує дані, якщо їх змінив інший процес.
4. Налаштування, потрібні віджетам (початок тижня, кінець дня, мова, схема посилань), модель дзеркалить у таблицю `meta` бази: у розширення немає доступу до `context.defaults`.

## Сповіщення

Усі сповіщення йдуть через `context.notifier` (pocket-kit): заголовок — «Tally», підзаголовок — іконка й назва звички, група — модуль, тап відкриває маршрут `habit/<id>`. Кнопки категорії `habit`: `done` (відмітити виконаною на день нагадування) і `snooze` (ще раз через 10 хв). Обробка — `TallyModel.handleNotification`, вона працює й без відкритого екрана.

**Вечірня перевірка** (`tally.eveningCheck`, типово увімкнена, о 22:00; година — `tally.eveningCheckHour`, 18–23): щодня сповіщення «🌙 Підсумок дня» з маршрутом `today`. Сьогоднішнє перелічує ще не відмічені звички (з `DayPlanner`) і не надсилається, якщо все виконано; на наступні дні текст загальний. Ідентифікатори `e.<день>`; ці сповіщення беруться з того самого бюджету 40 першими, звичкам лишається решта. Головний вимикач нагадувань вимикає й їх.

Нагадування плануються ковзним вікном разових сповіщень на 7 днів уперед, не більше 40 найближчих (ліміт iOS 64 спільний для всіх модулів Pocket). Разові, а не повторювані, бо повторюваний тригер не вміє пропускати вже виконані дні, «кожні N днів», виконану тижневу норму й дату кінця. Вікно доплановується при кожній зміні й кожному `onRefresh` хабу.

## Вода зі спільного обліку хабу

Одна кількісна звичка в мл, л чи склянках — «звичка води» (вибір у налаштуваннях; якщо не вибрано, береться звичка з 💧 або «вод»/«water» у назві). Через `context.measures` (`.waterML`) Tally:

- додає до запису цієї звички за день те, що відмітили інші застосунки хабу (напої NutriPlan), лише різницю з минулою синхронізацією;
- публікує свою частку: значення запису мінус додане з інших застосунків.

Стан (`WaterSyncState`: звичка, скільки мл додано за кожен день, `since`) лежить у `meta` бази під ключем `water.sync`. Дні до `since` (дня ввімкнення) не синхронізуються, щоб уже записане в обох застосунках не подвоїлось. Під час зміни звички додане повертається зі старої. Синхронізація йде при запуску, активації, кожній зміні й сповіщенні `onOthersChange`. Правила перерахунку — `WaterLink` у TallyCore.

## Маршрути

`""`/`today`, `habit/<uuid>`, `timer/<uuid>`, `stats`, `habits`, `settings`, `new`. У хабі — `pockethub://tally/<маршрут>`, окремо — `tally://tally/<маршрут>`. Схему віджет бере з `PocketLinkScheme` в Info.plist розширення.

## Локалізація й тема

- Тексти — `L("tally.…")` з `TallyCore/Resources/{uk,ru,en}.lproj/Localizable.strings`. Файли генерує `tools/strings.py` з однієї таблиці, тож набір ключів однаковий (перевіряє тест `localizationIsComplete`). Множина — `LPlural` (форми one/few/many/other).
- Мову можна обрати в застосунку незалежно від хабу: `Localization.setLanguage` перемикає бандл без перезапуску, корінь перебудовується через `.id(language)`.
- Тема: `preferredColorScheme` на корені модуля (у хабі діє лише на повноекранну презентацію модуля). Типово темна — виняток із «системної теми» хабу на прохання користувача.
