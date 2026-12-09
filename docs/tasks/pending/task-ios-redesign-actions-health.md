# Редизайн: действия и здоровье

**Эпик:** [task-epic-ios-redesign.md](task-epic-ios-redesign.md)  
**Кадры:** `Screen / Actions`, Actions — Empty, Actions — Job, Health — Access, Health  
**Код:** `ActionsTabView`, `HealthTabView`, `TodayPreviewSection`  
**Сначала:** [палитра](../completed/task-ios-redesign-theme.md). Цвета только её токенами.  
**Верстать по:** кадрам из строки выше. Парный `Light / …` — те же размеры и расположение, его отдельно не собирать.

## Действия

Крупный заголовок, вкладка Actions выбрана, кнопки обновления нет.

- Если борды пресетов и активных запросов стоят: подсказка «быстрых действий пока нет» и «Сейчас нет активных запросов».
- Пустое состояние по центру: «No actions yet».
- Живой запрос: статус, старт, сколько идёт, сессия (открывает чат) и кнопка «Отменить». Текст запроса брать из `query_text`, не придумывать.

## Здоровье

Это вкладка, не экран настроек Health sync.

Надёжность и HAE-модель (catch-up / BG / stale): см. [task-ios-health-sync-reliability-hae.md](task-ios-health-sync-reliability-hae.md). Визуальный restyle ниже — после/параллельно с reliability.

- Доступ не дан: по центру текст и «Allow Health access».
- Доступ есть: сегодня «No data for today yet», если за сегодня файла нет. Не подписывать старый vault-день как «сегодня».
- Баннер, если last daily старше вчерашнего.
- Тренировки: статус сервера. Кнопка «Sync recent data» (теперь ещё и catch-up daily).
- Ниже: Daily history (From, To, Re-export, Upload selected period) и Export archive (Include workouts, Create ZIP archive).
- Выбора отдельных типов HealthKit нет (как в текущем коде; HAE-style picker — отдельный follow-up).
