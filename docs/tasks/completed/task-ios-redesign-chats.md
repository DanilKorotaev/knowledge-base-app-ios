# Редизайн: список чатов

**Эпик:** [task-epic-ios-redesign.md](../pending/task-epic-ios-redesign.md)  
**Кадры:** `Screen / Chats — Redesign`, `Chats — Updating`, `Chats — Offline`, `Chats — Failed`  
**Код:** `MainView+SessionList.swift`, `SyncStatusBannerView.swift`, строки поиска в `Localizable.xcstrings`  
**Сначала:** [палитра](../completed/task-ios-redesign-theme.md). Цвета только её токенами.  
**Верстать по:** кадрам из строки выше. Парный `Light / …` — те же размеры и расположение, его отдельно не собирать.

## Что меняется

- Кнопку обновления слева убрать. Остаётся pull-to-refresh.
- Справа: колокольчик, архив, «ещё». В меню «ещё» на iPhone: новая сессия и изменённые файлы.
- Плейсхолдер поиска: «Session name». Сейчас в коде «ID or message text». Запрос тот же, `GET /api/sessions/search`.
- Подзаголовок строки: «276 messages · Today», не «Knowledge base» / «Chat only». Сегодня — только время или «Today» как на кадре, прошлые дни — дата. Пин остаётся. Шеврон остаётся: строка открывает чат.
- «Updated 2 min ago» — тихая серая строка, без зелёной галочки.
- Updating, Offline и Failed — одинаковые врезные карточки. У Updating белый индикатор из точек, не иконка обновления.

## Не делать

Подсвечивать режим базы знаний на строке списка. Переключатель KB остаётся в меню чата.
