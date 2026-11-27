# CLAUDE.md

Правила розробки **Tally**: трекера звичок, що працює окремим застосунком і модулем хабу Pocket.

## Межі

- Окремий застосунок в окремому репозиторії. У хаб він потрапляє **лише** через контракт `HubModule` з `pocket-kit` і `pocket-module.json` (`id: tally`, його не змінювати: від нього залежать сховища, App Group-тека `Modules/tally` і маршрути).
- Залежності: тільки `pocket-kit` (`../pocket-kit`, лише таргет `Tally`) і системні фреймворки. Без сторонніх пакетів.
- Таргети: `TallyCore` (без UI й сховища), `TallyStorage`, `Tally` (екрани, точка входу), `TallyWidgets` (віджети). Нові таргети починаються з `Tally`.
- Дані: база в `StorageLocation.dataDirectory` (App Group хазяїна або `context.storageDirectory`), налаштування в `context.defaults`. Те, що потрібно віджетам, дзеркалиться в `meta` бази.
- Модуль показується `.fullScreen` (власні вкладки) з кнопкою повернення в хаб. `Standalone/` використовує той самий `TallyRootView` і той самий `TallyWidgetsEntry`.

## Правила обчислень

- Розклад, успіх, серії, відсотки, «що на сьогодні» — тільки в `HabitRules` і `DayPlanner`. Не дублювати їх в екранах, віджетах чи нагадуваннях.
- Змінюючи правило, онови `docs/DATA_MODEL.md` і тести в `Tests/TallyCoreTests`.
- Нові поля `Habit` додаються з типовим значенням у `init(from:)`; несумісна зміна формату копії — +1 у `Backup.currentVersion`, старі файли мають читатися.

## Мови

- Код, імена, коментарі, коміти — англійською. Документація — українською.
- Тексти інтерфейсу: тільки `L("tally.…")` / `LPlural`. Джерело — `tools/strings.py` (одна таблиця на три мови), файли `Localizable.strings` генерує `make strings`; вручну їх не редагувати. Тест `localizationIsComplete` перевіряє однаковий набір ключів.

## Сповіщення й віджети

- Сповіщення тільки через `context.notifier` з `route` (`habit/<id>`); не викликати `UNUserNotificationCenter` у модулі. Бюджет — `ReminderScheduler.budget` (40 із 64 спільних).
- Віджети: kind з префіксом `tally.`; кнопки — App Intents у `TallyWidgets`, вони пишуть лише через `HabitStore` і `QuickLog`. Схема посилань — з `SharedSettings.linkScheme`, не жорстко.
- Зміни віджетів перевіряй і в окремому застосунку (`make app`), і в хабі (`make build` / `make local` у Pocket).

## Перевірка

- Перед комітом: `make test` зелений і без попереджень; `make app` без попереджень.
- Змінювався інтерфейс: перевірка в симуляторі (`make app ARGS="-tallySeedDemo YES"`, маршрути `-tallyRoute`; `-tallyMergeHabits <файл>` додає звички з копії в `Library/Caches` App Group, куди її кладе `devicectl`, без заміни наявних), за можливості `make local` у хабі й перевірка на телефоні. Інтерфейс компактний (як в оригіналі): не збільшувати шрифти й висоту карток без потреби.
- Під час розробки не вводити справжніх даних у демо й тести.

## Процес

- Коміти невеликі й логічні, наказовий спосіб англійською.
- Змінюючи архітектуру, онови `docs/ARCHITECTURE.md`; дані й правила — `docs/DATA_MODEL.md`; віджети — `docs/WIDGETS.md`; плани — `docs/ROADMAP.md`.
