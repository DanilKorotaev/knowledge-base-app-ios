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

- Доступ не дан: по центру текст и «Allow Health access».
- Доступ есть: сегодня «No data for today yet», если за сегодня файла нет. Последний дневной файл vault был 2026-11-09, эти числа не подписывать как сегодня.
- Тренировки: статус сервера. Кнопка «Sync recent data».
- Ниже на том же экране: Daily history (From, To, Re-export, Upload selected period) и Export archive (Include workouts, Create ZIP archive).
- Выбора отдельных типов HealthKit нет.
