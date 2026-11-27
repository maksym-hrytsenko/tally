#!/usr/bin/env python3
"""Source of Tally's interface texts. Writes Sources/TallyCore/Resources/{uk,ru,en}.lproj/Localizable.strings.

Every key has all three languages, so the three files always share one key set
(checked by the `localizationIsComplete` test). Run after editing: `make strings`.
Standard library only.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Sources" / "TallyCore" / "Resources"

# key: (uk, ru, en)
S: dict[str, tuple[str, str, str]] = {
    "tally.name": ("Tally", "Tally", "Tally"),
    "tally.summary": ("Трекер звичок і серій", "Трекер привычек и серий", "Habits and streaks"),
    "tally.hub.back": ("До Pocket", "В Pocket", "Back to Pocket"),

    "tally.tab.today": ("Сьогодні", "Сегодня", "Today"),
    "tally.tab.habits": ("Звички", "Привычки", "Habits"),
    "tally.tab.stats": ("Статистика", "Статистика", "Statistics"),
    "tally.tab.settings": ("Налаштування", "Настройки", "Settings"),

    "tally.common.cancel": ("Скасувати", "Отмена", "Cancel"),
    "tally.common.save": ("Зберегти", "Сохранить", "Save"),
    "tally.common.close": ("Закрити", "Закрыть", "Close"),

    "tally.today.title": ("Сьогодні", "Сегодня", "Today"),
    "tally.today.yesterday": ("Вчора", "Вчера", "Yesterday"),
    "tally.today.tomorrow": ("Завтра", "Завтра", "Tomorrow"),
    "tally.today.jump": ("Сьогодні", "Сегодня", "Today"),
    "tally.today.futureHint": ("Майбутній день: відмітити ще не можна", "Будущий день: отметить пока нельзя", "A future day: nothing to log yet"),
    "tally.today.nothingDue": ("На цей день звичок немає", "На этот день привычек нет", "No habits for this day"),
    "tally.today.notDue": ("Не заплановано (%ld)", "Не запланировано (%ld)", "Not scheduled (%ld)"),
    "tally.today.paused": ("На паузі (%ld)", "На паузе (%ld)", "Paused (%ld)"),
    "tally.empty.title": ("Ще немає звичок", "Пока нет привычек", "No habits yet"),
    "tally.empty.body": ("Додай першу: щоденну, кількісну чи на час. Відмічай дотиком до картки.",
                         "Добавь первую: ежедневную, количественную или на время. Отмечай касанием карточки.",
                         "Add your first one: daily, an amount or a time. Tap a card to log it."),
    "tally.card.hint": ("Дотик відмічає, довгий дотик відкриває дії", "Касание отмечает, долгое нажатие открывает действия", "Tap to log, touch and hold for more"),
    "tally.card.periodWeek": ("%ld з %ld цього тижня", "%ld из %ld на этой неделе", "%ld of %ld this week"),
    "tally.card.periodMonth": ("%ld з %ld цього місяця", "%ld из %ld в этом месяце", "%ld of %ld this month"),
    "tally.state.skipped": ("Пропуск", "Пропуск", "Skipped"),
    "tally.state.paused": ("На паузі", "На паузе", "Paused"),

    "tally.pause.action": ("Призупинити…", "Приостановить…", "Pause…"),
    "tally.pause.title": ("Пауза", "Пауза", "Pause"),
    "tally.pause.confirm": ("Призупинити", "Приостановить", "Pause"),
    "tally.pause.resume": ("Відновити", "Возобновить", "Resume"),
    "tally.pause.reason": ("Причина", "Причина", "Reason"),
    "tally.pause.reason.illness": ("Хвороба", "Болезнь", "Illness"),
    "tally.pause.reason.injury": ("Травма", "Травма", "Injury"),
    "tally.pause.reason.travel": ("Поїздка", "Поездка", "Travel"),
    "tally.pause.reason.other": ("Інша причина", "Другая причина", "Other reason"),
    "tally.pause.notePlaceholder": ("Коментар (необов'язково)", "Комментарий (необязательно)", "Comment (optional)"),
    "tally.pause.from": ("З", "С", "From"),
    "tally.pause.to": ("По", "По", "Until"),
    "tally.pause.hasEnd": ("Знаю дату кінця", "Знаю дату окончания", "I know the end date"),
    "tally.pause.until": ("до %@", "до %@", "until %@"),
    "tally.pause.untilResumed": ("до відновлення", "до возобновления", "until resumed"),
    "tally.pause.footer": ("Дні паузи не рахуються: серія не переривається, відсоток не падає, нагадувань немає. Без дати кінця пауза триває, доки не натиснеш «Відновити».",
                           "Дни паузы не считаются: серия не прерывается, процент не падает, напоминаний нет. Без даты окончания пауза длится, пока не нажмёшь «Возобновить».",
                           "Paused days don't count: the streak isn't broken, the rate doesn't drop, no reminders. Without an end date the pause lasts until you tap Resume."),
    "tally.pause.history": ("Паузи", "Паузы", "Pauses"),
    "tally.quit.clean": ("Без зриву", "Без срыва", "Clean"),
    "tally.quit.slipped": ("Зрив", "Срыв", "Slipped"),

    "tally.group.all": ("Усі", "Все", "All"),
    "tally.group.filter": ("Група", "Группа", "Group"),
    "tally.group.title": ("Групи", "Группы", "Groups"),
    "tally.group.new": ("Нова група", "Новая группа", "New group"),
    "tally.group.rename": ("Перейменувати групу", "Переименовать группу", "Rename group"),
    "tally.group.name": ("Назва групи", "Название группы", "Group name"),

    "tally.action.enterValue": ("Ввести значення…", "Ввести значение…", "Enter value…"),
    "tally.action.minus": ("Відняти %@", "Отнять %@", "Subtract %@"),
    "tally.action.timer": ("Таймер", "Таймер", "Timer"),
    "tally.action.complete": ("Виконано повністю", "Выполнено полностью", "Mark as done"),
    "tally.action.skip": ("Пропустити день", "Пропустить день", "Skip the day"),
    "tally.action.unskip": ("Скасувати пропуск", "Отменить пропуск", "Undo skip"),
    "tally.action.reset": ("Скинути день", "Сбросить день", "Clear the day"),
    "tally.action.stats": ("Статистика", "Статистика", "Statistics"),
    "tally.action.edit": ("Редагувати", "Редактировать", "Edit"),
    "tally.action.archive": ("В архів", "В архив", "Archive"),
    "tally.action.unarchive": ("Повернути з архіву", "Вернуть из архива", "Restore from archive"),
    "tally.action.delete": ("Видалити", "Удалить", "Delete"),

    "tally.entry.title": ("День", "День", "Day"),
    "tally.entry.value": ("Значення", "Значение", "Value"),
    "tally.entry.done": ("Виконано", "Выполнено", "Done"),
    "tally.entry.slipped": ("Був зрив", "Был срыв", "Slipped"),
    "tally.entry.minutes": ("хв", "мин", "min"),
    "tally.entry.target": ("Мета: %@", "Цель: %@", "Goal: %@"),
    "tally.entry.skip": ("Пропустити день", "Пропустить день", "Skip the day"),
    "tally.entry.skipFooter": ("Пропуск не перериває серію і не рахується у відсотку виконання.",
                               "Пропуск не прерывает серию и не учитывается в проценте выполнения.",
                               "A skipped day neither breaks the streak nor counts in the completion rate."),
    "tally.entry.note": ("Нотатка", "Заметка", "Note"),
    "tally.entry.notePlaceholder": ("Як пройшло?", "Как прошло?", "How did it go?"),

    "tally.timer.start": ("Старт", "Старт", "Start"),
    "tally.timer.finish": ("Завершити", "Завершить", "Finish"),
    "tally.timer.discard": ("Скасувати", "Отменить", "Discard"),
    "tally.timer.total": ("За день: %@ із %@", "За день: %@ из %@", "Today: %@ of %@"),
    "tally.timer.hint": ("Таймер іде, навіть якщо закрити застосунок. «Завершити» додає час до дня старту.",
                         "Таймер идёт, даже если закрыть приложение. «Завершить» добавляет время ко дню старта.",
                         "The timer keeps running when the app is closed. Finish adds the time to the day it started."),

    "tally.habit.new": ("Нова звичка", "Новая привычка", "New habit"),
    "tally.habit.edit": ("Звичка", "Привычка", "Habit"),
    "tally.editor.templates": ("Шаблони", "Шаблоны", "Templates"),
    "tally.editor.name": ("Назва", "Название", "Name"),
    "tally.editor.notes": ("Опис (необов'язково)", "Описание (необязательно)", "Description (optional)"),
    "tally.editor.color": ("Колір", "Цвет", "Color"),
    "tally.editor.customColor": ("Інший колір", "Другой цвет", "Other color"),
    "tally.editor.group": ("Група", "Группа", "Group"),
    "tally.editor.noGroup": ("Без групи", "Без группы", "None"),
    "tally.editor.type": ("Тип і мета", "Тип и цель", "Type and goal"),
    "tally.editor.goal": ("Мета", "Цель", "Goal"),
    "tally.editor.kind": ("Відмічати", "Отмечать", "Track"),
    "tally.editor.target": ("Мета на день", "Цель на день", "Daily goal"),
    "tally.editor.limit": ("Ліміт на день", "Лимит на день", "Daily limit"),
    "tally.editor.unit": ("Одиниця", "Единица", "Unit"),
    "tally.editor.unitPlaceholder": ("мл, сторінок, кроків", "мл, страниц, шагов", "ml, pages, steps"),
    "tally.editor.step": ("Крок за дотик", "Шаг за касание", "Step per tap"),
    "tally.editor.summaryCheck": ("*Виконувати: %@", "*Выполнять: %@", "*Do it: %@"),
    "tally.editor.summaryBuild": ("*Досягати %@: %@", "*Достигать %@: %@", "*Reach %@: %@"),
    "tally.editor.summaryQuitCheck": ("*Утримуватися: %@", "*Воздерживаться: %@", "*Stay away: %@"),
    "tally.editor.summaryQuit": ("*Не більше %@: %@", "*Не больше %@: %@", "*At most %@: %@"),
    "tally.editor.schedule": ("Розклад", "Расписание", "Schedule"),
    "tally.editor.frequency": ("Як часто", "Как часто", "Frequency"),
    "tally.editor.timeOfDay": ("Час дня", "Время дня", "Time of day"),
    "tally.editor.dates": ("Дати", "Даты", "Dates"),
    "tally.editor.start": ("Початок", "Начало", "Start"),
    "tally.editor.hasEnd": ("Кінцева дата", "Конечная дата", "End date"),
    "tally.editor.end": ("Кінець", "Конец", "End"),
    "tally.editor.deleteFooter": ("Архів ховає звичку, але зберігає історію. Видалення стирає її назавжди.",
                                  "Архив скрывает привычку, но сохраняет историю. Удаление стирает её навсегда.",
                                  "Archiving hides the habit and keeps its history. Deleting erases it for good."),
    "tally.editor.deleteConfirm": ("Видалити звичку разом з усією історією?", "Удалить привычку вместе со всей историей?", "Delete the habit with all its history?"),

    "tally.goal.build": ("Розвивати", "Развивать", "Build"),
    "tally.goal.quit": ("Позбутися", "Избавиться", "Quit"),
    "tally.kind.check": ("Так / ні", "Да / нет", "Yes / no"),
    "tally.kind.count": ("Кількість", "Количество", "Amount"),
    "tally.kind.duration": ("Час", "Время", "Time"),

    "tally.freq.daily": ("Щодня", "Каждый день", "Every day"),
    "tally.freqMode.daily": ("Щодня", "Каждый день", "Every day"),
    "tally.freqMode.weekdays": ("Дні тижня", "Дни недели", "Weekdays"),
    "tally.freqMode.perWeek": ("Разів на тиждень", "Раз в неделю", "Times a week"),
    "tally.freqMode.perMonth": ("Разів на місяць", "Раз в месяц", "Times a month"),
    "tally.freqMode.everyN": ("Кожні N днів", "Каждые N дней", "Every N days"),

    "tally.time.anytime": ("Будь-коли", "Любое время", "Anytime"),
    "tally.time.morning": ("Ранок", "Утро", "Morning"),
    "tally.time.afternoon": ("День", "День", "Afternoon"),
    "tally.time.evening": ("Вечір", "Вечер", "Evening"),

    "tally.reminder.title": ("Нагадування", "Напоминания", "Reminders"),
    "tally.reminder.time": ("Час", "Время", "Time"),
    "tally.reminder.add": ("Додати нагадування", "Добавить напоминание", "Add a reminder"),
    "tally.reminder.message": ("Текст нагадування (необов'язково)", "Текст напоминания (необязательно)", "Reminder text (optional)"),
    "tally.reminder.disabledFooter": ("Нагадування вимкнені в налаштуваннях Tally.", "Напоминания выключены в настройках Tally.", "Reminders are off in Tally settings."),

    "tally.icon.title": ("Іконка", "Иконка", "Icon"),
    "tally.icon.custom": ("Будь-яке емодзі", "Любое эмодзи", "Any emoji"),

    "tally.template.water": ("Пити воду", "Пить воду", "Drink water"),
    "tally.template.read": ("Читати", "Читать", "Read"),
    "tally.template.meditate": ("Медитація", "Медитация", "Meditate"),
    "tally.template.walk": ("Прогулянка", "Прогулка", "Walk"),
    "tally.template.workout": ("Тренування", "Тренировка", "Workout"),
    "tally.template.vitamins": ("Вітаміни", "Витамины", "Vitamins"),
    "tally.template.stretch": ("Розтяжка", "Растяжка", "Stretch"),
    "tally.template.journal": ("Щоденник", "Дневник", "Journal"),
    "tally.template.sleep": ("Лягти до 23:00", "Лечь до 23:00", "Bed by 11 pm"),
    "tally.template.noSugar": ("Без солодкого", "Без сладкого", "No sweets"),
    "tally.template.noSmoking": ("Не курити", "Не курить", "No smoking"),
    "tally.unit.ml": ("мл", "мл", "ml"),
    "tally.unit.pages": ("стор.", "стр.", "pages"),
    "tally.unit.steps": ("кроків", "шагов", "steps"),
    "tally.unit.pcs": ("шт.", "шт.", "pcs"),
    "tally.unit.hours": ("%ld год", "%ld ч", "%ld h"),
    "tally.unit.minutes": ("%ld хв", "%ld мин", "%ld min"),
    "tally.unit.seconds": ("%ld с", "%ld с", "%ld s"),

    "tally.habits.active": ("Активні (%ld)", "Активные (%ld)", "Active (%ld)"),
    "tally.habits.none": ("Немає звичок", "Нет привычек", "No habits"),
    "tally.habits.footer": ("Порядок тут — порядок на екрані «Сьогодні». Свайп вліво — архів, вправо — редагування.",
                            "Порядок здесь — порядок на экране «Сегодня». Свайп влево — архив, вправо — редактирование.",
                            "This order is the order on Today. Swipe left to archive, right to edit."),
    "tally.archive.title": ("Архів", "Архив", "Archive"),
    "tally.archive.empty": ("Архів порожній", "Архив пуст", "The archive is empty"),
    "tally.archive.badge": ("в архіві", "в архиве", "archived"),

    "tally.detail.missing": ("Звичку не знайдено", "Привычка не найдена", "Habit not found"),
    "tally.detail.notes": ("Нотатки", "Заметки", "Notes"),
    "tally.stat.current": ("Поточна серія", "Текущая серия", "Current streak"),
    "tally.stat.best": ("Найкраща серія", "Лучшая серия", "Best streak"),
    "tally.stat.rate": ("Виконання", "Выполнение", "Completion"),
    "tally.stat.rate30": ("За 30 днів", "За 30 дней", "Last 30 days"),
    "tally.stat.doneDays": ("Днів виконано", "Дней выполнено", "Days done"),
    "tally.stat.cleanDays": ("Чистих днів", "Чистых дней", "Clean days"),
    "tally.stat.total": ("Усього", "Всего", "Total"),
    "tally.stat.since": ("Від", "С", "Since"),
    "tally.legend.done": ("виконано", "выполнено", "done"),
    "tally.legend.partial": ("частково", "частично", "partly"),
    "tally.legend.skipped": ("пропуск", "пропуск", "skipped"),
    "tally.legend.paused": ("пауза", "пауза", "paused"),
    "tally.chart.month": ("Місяць", "Месяц", "Month"),
    "tally.chart.weeks": ("12 тижнів", "12 недель", "12 weeks"),
    "tally.chart.year": ("Рік", "Год", "Year"),
    "tally.chart.monthCaption": ("Значення за днями, %@", "Значения по дням, %@", "Values by day, %@"),
    "tally.chart.weeksCheck": ("Днів виконано за тиждень", "Дней выполнено за неделю", "Days done per week"),
    "tally.chart.weeksValue": ("Сума за тиждень", "Сумма за неделю", "Total per week"),
    "tally.chart.yearCaption": ("Виконання за місяцями, %", "Выполнение по месяцам, %", "Completion by month, %"),

    "tally.stats.week": ("Тиждень", "Неделя", "Week"),
    "tally.stats.month": ("Місяць", "Месяц", "Month"),
    "tally.stats.year": ("Рік", "Год", "Year"),
    "tally.stats.empty": ("Немає даних", "Нет данных", "No data yet"),
    "tally.stats.rate": ("Виконання", "Выполнение", "Completion"),
    "tally.stats.checkins": ("Відміток", "Отметок", "Check-ins"),
    "tally.stats.perfectDays": ("Ідеальних днів", "Идеальных дней", "Perfect days"),
    "tally.stats.habits": ("Звичок", "Привычек", "Habits"),
    "tally.stats.chartTitle": ("Виконання за днями", "Выполнение по дням", "Completion by day"),
    "tally.stats.gridTitle": ("Звички", "Привычки", "Habits"),
    "tally.stats.streaks": ("Серії", "Серии", "Streaks"),
    "tally.stats.bestShort": ("макс. %@", "макс. %@", "best %@"),

    "tally.settings.appearance": ("Вигляд", "Внешний вид", "Appearance"),
    "tally.settings.theme": ("Тема", "Тема", "Theme"),
    "tally.settings.language": ("Мова", "Язык", "Language"),
    "tally.settings.calendar": ("Календар", "Календарь", "Calendar"),
    "tally.settings.weekStart": ("Початок тижня", "Начало недели", "Week starts on"),
    "tally.settings.dayEnd": ("Кінець дня", "Конец дня", "Day ends at"),
    "tally.settings.dayEndFooter": ("Відмітки до цієї години зараховуються попередньому дню (для нічних сов).",
                                    "Отметки до этого часа засчитываются предыдущему дню (для сов).",
                                    "Logs before this hour count for the previous day (for night owls)."),
    "tally.settings.reminders": ("Нагадування", "Напоминания", "Reminders"),
    "tally.settings.remindersFooter": ("Сповіщення йдуть через Pocket з назвою Tally. Плануються найближчі %ld, решта — автоматично згодом.",
                                       "Уведомления идут через Pocket с названием Tally. Планируются ближайшие %ld, остальные — автоматически позже.",
                                       "Notifications come through Pocket, titled Tally. The nearest %ld are planned, the rest later on their own."),
    "tally.theme.system": ("Як у системі", "Как в системе", "System"),
    "tally.theme.dark": ("Темна", "Тёмная", "Dark"),
    "tally.theme.light": ("Світла", "Светлая", "Light"),
    "tally.language.system": ("Як у системі", "Как в системе", "System"),
    "tally.language.uk": ("Українська", "Украинский", "Ukrainian"),
    "tally.language.ru": ("Російська", "Русский", "Russian"),
    "tally.language.en": ("Англійська", "Английский", "English"),

    "tally.data.title": ("Дані", "Данные", "Data"),
    "tally.data.footer": ("JSON — повна копія (звички, групи, відмітки, налаштування). CSV — відмітки для таблиць; імпорт CSV додає відмітки й створює звички, яких бракує.",
                          "JSON — полная копия (привычки, группы, отметки, настройки). CSV — отметки для таблиц; импорт CSV добавляет отметки и создаёт недостающие привычки.",
                          "JSON is a full copy (habits, groups, logs, settings). CSV holds the logs for spreadsheets; importing CSV adds logs and creates missing habits."),
    "tally.data.exportJSON": ("Експорт JSON", "Экспорт JSON", "Export JSON"),
    "tally.data.exportCSV": ("Експорт CSV", "Экспорт CSV", "Export CSV"),
    "tally.data.import": ("Імпорт з файла", "Импорт из файла", "Import from a file"),
    "tally.data.backups": ("Резервні копії", "Резервные копии", "Backups"),
    "tally.data.backupNow": ("Створити копію зараз", "Создать копию сейчас", "Back up now"),
    "tally.data.backupsFooter": ("Копія робиться автоматично раз на день; зберігаються останні %ld. Дотик до копії відновлює її.",
                                 "Копия делается автоматически раз в день; хранятся последние %ld. Касание копии восстанавливает её.",
                                 "A backup is made automatically once a day; the last %ld are kept. Tap one to restore it."),
    "tally.data.noBackups": ("Копій ще немає", "Копий пока нет", "No backups yet"),
    "tally.data.backupCreated": ("Копію створено", "Копия создана", "Backup created"),
    "tally.data.exported": ("Файл збережено", "Файл сохранён", "File saved"),
    "tally.data.restore": ("Відновити", "Восстановить", "Restore"),
    "tally.data.restoreConfirm": ("Відновити цю копію?", "Восстановить эту копию?", "Restore this backup?"),
    "tally.data.restoreMessage": ("Поточні дані замінить вміст копії. Перед цим вони збережуться окремою копією.",
                                  "Текущие данные заменит содержимое копии. Перед этим они сохранятся отдельной копией.",
                                  "The backup replaces the current data, which is saved as a separate backup first."),
    "tally.data.restored": ("Відновлено звичок: %ld", "Восстановлено привычек: %ld", "Restored %ld habits"),
    "tally.data.csvImported": ("Імпортовано рядків: %ld, нових звичок: %ld", "Импортировано строк: %ld, новых привычек: %ld", "Imported %ld rows, %ld new habits"),
    "tally.data.csvColumns": ("У CSV бракує стовпців: %@", "В CSV не хватает столбцов: %@", "The CSV lacks columns: %@"),
    "tally.data.csvLine": ("Помилка в рядку %ld CSV", "Ошибка в строке %ld CSV", "Error on CSV line %ld"),
    "tally.data.readFailed": ("Не вдалося прочитати файл", "Не удалось прочитать файл", "Could not read the file"),
    "tally.data.notBackup": ("Це не резервна копія Tally", "Это не резервная копия Tally", "This is not a Tally backup"),
    "tally.data.newerVersion": ("Копію створено новішою версією Tally", "Копия создана более новой версией Tally", "The backup is from a newer Tally"),

    "tally.about.title": ("Про застосунок", "О приложении", "About"),
    "tally.about.storage": ("Сховище", "Хранилище", "Storage"),
    "tally.about.shared": ("Спільне (App Group)", "Общее (App Group)", "Shared (App Group)"),
    "tally.about.private": ("Локальне", "Локальное", "Local"),
    "tally.about.habits": ("Звичок", "Привычек", "Habits"),
    "tally.about.widgetsOn": ("Віджети бачать ті самі дані: додай віджет Tally на головний екран або екран блокування.",
                              "Виджеты видят те же данные: добавь виджет Tally на домашний экран или экран блокировки.",
                              "Widgets see the same data: add a Tally widget to the Home or Lock Screen."),
    "tally.about.widgetsOff": ("Застосунок зібрано без App Group, тож віджети не бачать даних.",
                               "Приложение собрано без App Group, поэтому виджеты не видят данных.",
                               "The app was built without an App Group, so widgets cannot see the data."),

    "tally.notification.done": ("Виконано", "Выполнено", "Done"),
    "tally.notification.snooze": ("Через 10 хв", "Через 10 мин", "In 10 min"),
    "tally.notification.body": ("Час для звички", "Время для привычки", "Time for your habit"),
    "tally.notification.quitBody": ("Тримайся, ти впораєшся", "Держись, ты справишься", "Hold on, you've got this"),
    "tally.notification.progress": ("Вже: %@", "Уже: %@", "So far: %@"),

    "tally.error.save": ("Не вдалося зберегти: %@", "Не удалось сохранить: %@", "Could not save: %@"),
    "tally.error.storage": ("Сховище недоступне", "Хранилище недоступно", "Storage unavailable"),

    # Demo data (DEBUG launch argument -tallySeedDemo YES).
    "tally.demo.health": ("Здоров'я", "Здоровье", "Health"),
    "tally.demo.mind": ("Розвиток", "Развитие", "Growth"),
    "tally.demo.measure": ("Заміри", "Замеры", "Make measurements"),
    "tally.demo.measureNotes": ("Фото й вага", "Фото и вес", "Photo and weight"),
    "tally.demo.face": ("Догляд за обличчям", "Уход за лицом", "Daily face care"),
    "tally.demo.supplements": ("Добавки", "Добавки", "Supplements"),
    "tally.demo.supplementsNotes": ("Креатин, вітаміни, омега-3", "Креатин, витамины, омега-3", "Creatine, vitamins, omega-3"),
    "tally.demo.water": ("Пити воду", "Пить воду", "Stay hydrated"),
    "tally.demo.waterNotes": ("Менше солодких напоїв", "Меньше сладких напитков", "Fewer sweet drinks"),
    "tally.demo.core": ("М'язи кору", "Мышцы кора", "Core routine"),
    "tally.demo.learn": ("Одна тема на день", "Одна тема в день", "Learn one topic"),
    "tally.demo.learnNotes": ("Прочитати чи повторити", "Прочитать или повторить", "Read or review a short topic"),
    "tally.demo.noSweets": ("Без солодкого", "Без сладкого", "No sweets"),
    "tally.demo.pauseNote": ("Розтягнення", "Растяжение", "Sprain"),
    "tally.demo.note": ("Повторив async/await", "Повторил async/await", "Reviewed async/await"),

    "tally.widget.today": ("Сьогодні", "Сегодня", "Today"),
    "tally.widget.todayDescription": ("Звички на сьогодні: відмічай просто з віджета.", "Привычки на сегодня: отмечай прямо из виджета.", "Today's habits: log them right from the widget."),
    "tally.widget.lock": ("Прогрес дня", "Прогресс дня", "Day progress"),
    "tally.widget.lockDescription": ("Скільки звичок уже виконано й що далі.", "Сколько привычек уже выполнено и что дальше.", "How many habits are done and what's next."),
    "tally.widget.noStorage": ("Немає доступу до даних Tally", "Нет доступа к данным Tally", "No access to Tally data"),
    "tally.widget.noHabits": ("Додай звичку в Tally", "Добавь привычку в Tally", "Add a habit in Tally"),
    "tally.widget.allDone": ("✓ Усе виконано (%ld)", "✓ Всё выполнено (%ld)", "✓ All done (%ld)"),
    "tally.widget.allDoneShort": ("Усе виконано", "Всё выполнено", "All done"),
    "tally.widget.nothingToday": ("Сьогодні вільно", "Сегодня свободно", "Nothing today"),
    "tally.widget.doneOf": ("%ld з %ld", "%ld из %ld", "%ld of %ld"),
}

# Plurals: key -> (uk (one, few, many), ru (one, few, many), en (one, other)).
P: dict[str, tuple[tuple[str, str, str], tuple[str, str, str], tuple[str, str]]] = {
    "tally.plural.days": (("%ld день", "%ld дні", "%ld днів"), ("%ld день", "%ld дня", "%ld дней"), ("%ld day", "%ld days")),
    "tally.plural.weeks": (("%ld тиждень", "%ld тижні", "%ld тижнів"), ("%ld неделя", "%ld недели", "%ld недель"), ("%ld week", "%ld weeks")),
    "tally.plural.months": (("%ld місяць", "%ld місяці", "%ld місяців"), ("%ld месяц", "%ld месяца", "%ld месяцев"), ("%ld month", "%ld months")),
    "tally.plural.timesPerWeek": (("%ld раз на тиждень", "%ld рази на тиждень", "%ld разів на тиждень"),
                                  ("%ld раз в неделю", "%ld раза в неделю", "%ld раз в неделю"),
                                  ("%ld time a week", "%ld times a week")),
    "tally.plural.timesPerMonth": (("%ld раз на місяць", "%ld рази на місяць", "%ld разів на місяць"),
                                   ("%ld раз в месяц", "%ld раза в месяц", "%ld раз в месяц"),
                                   ("%ld time a month", "%ld times a month")),
    "tally.plural.everyNDays": (("Кожен %ld день", "Кожні %ld дні", "Кожні %ld днів"),
                                ("Каждый %ld день", "Каждые %ld дня", "Каждые %ld дней"),
                                ("Every %ld day", "Every %ld days")),
}


def escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def main() -> None:
    for index, code in enumerate(["uk", "ru", "en"]):
        lines = [f"/* Generated by tools/strings.py. Edit there, then run `make strings`. */", ""]
        for key in sorted(S):
            lines.append(f'"{key}" = "{escape(S[key][index])}";')
        for key in sorted(P):
            forms = P[key][index]
            if code == "en":
                one, other = forms
                values = {"one": one, "few": other, "many": other, "other": other}
            else:
                one, few, many = forms
                values = {"one": one, "few": few, "many": many, "other": many}
            for category in ("one", "few", "many", "other"):
                lines.append(f'"{key}.{category}" = "{escape(values[category])}";')
        directory = OUT / f"{code}.lproj"
        directory.mkdir(parents=True, exist_ok=True)
        (directory / "Localizable.strings").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{len(S)} strings, {len(P)} plurals × 3 languages")


if __name__ == "__main__":
    main()
