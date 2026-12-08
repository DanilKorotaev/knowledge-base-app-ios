# Epic: редизайн iOS по макетам Figma

**Статус:** в работе (1–8 ✅ · дальше 9–10)  
**Файл:** https://www.figma.com/design/yTzrP1UKQYqKddokP1oC7n  
**Страница:** iOS. Тёмные кадры `Screen / …` левее x=9000. Светлые близнецы `Light / …` под заголовком «Светлая».  
Не брать: картинки вдоль y=0 и кадры x≥10000 («Не готово»). Страница Platforms — Android и веб, не эта работа.

Агент открывает кадр через MCP `open-figma-mcp` (Figma Desktop на этой машине, файл открыт, плагин Open Figma MCP запущен). Правило: `.cursor/rules/figma-kb-app.mdc`.

## Как идём

Сначала палитра, потом по одному разделу. Размеры и расположение берутся с тёмного кадра `Screen / …`. Светлый кадр `Light / …` с тем же именем — тот же макет, другой только цвет. В коде цвет берётся из палитры, и система сама выбирает светлое или тёмное значение. Второй проход «перекрасить экраны в светлую» не делаем.

Новых возможностей нет, кроме двух, которые уже есть в макете и в API:

- вход через Telegram, если аккаунт уже привязан;
- подтверждение «Switch to …?» перед сменой аккаунта. Сейчас `AuthSessionStore.switchToAccount` переключает сразу.

## Где мы сейчас (дек 2026)

| Этап | Статус |
|------|--------|
| 1–7 палитра → чат → запись → сообщения → настройки | ✅ в TestFlight |
| 5 запись — post-ship UX | ✅ тап-to-record как ChatGPT; текст/вложения остаются; bar вместо `+/mic/send`; волна до таймера |
| 8 Обзор / деталка | ✅ в коде; задача закрыта |
| **9 Действия и Здоровье** | **следующий** |
| 10 Экраны из чатов | потом |

**Долг по Figma (не блокирует код):** кадры `Screen / Chat — Recording` и `Locked` (+ `Light / …`) ещё описывают hold/slide-to-cancel. Нужно подогнать под канон в [задаче записи](../completed/task-ios-redesign-voice.md). Плагин Open Figma MCP должен быть запущен на этой машине.

## Общие правила для всех разделов

- Корневые вкладки без кнопки назад. У пуша компактный заголовок по центру экрана и нет таб-бара.
- Шеврон только у строки, которая открывает следующий экран. Нет шеврона у логина, кнопок, значений, шитов и меню.
- Кнопки обновления в тулбаре нет. Остаётся pull-to-refresh. Календарь на деталке борда остаётся.
- Значок книг над заголовком логина входит в приложение. Это не декор «на потом».
- Пустые и ошибочные состояния по центру между навбаром и таб-баром.
- Цвет только токеном палитры из [задачи палитры](../completed/task-ios-redesign-theme.md). Hex с кадра в код не копировать.

## Порядок

| # | Задача | Кадры |
|---|--------|--------|
| 1 | [Палитра](../completed/task-ios-redesign-theme.md) ✅ | Tokens: KB / Light, KB / Dark. Экраны не трогать |
| 2 | [Вход](../completed/task-ios-redesign-login.md) ✅ | `Screen / Login server`, `Login`, `Login — Telegram`, `Login — Register` |
| 3 | [Список чатов](../completed/task-ios-redesign-chats.md) ✅ | `Screen / Chats — Redesign`, Updating, Offline, Failed |
| 4 | [Чат](../completed/task-ios-redesign-chat.md) ✅ | More, Updated, Updating, Offline, Failed, Plus, Draft, Sent, Mixed |
| 5 | [Запись](../completed/task-ios-redesign-voice.md) ✅ | Recording, Locked, Transcribing, Voice failed · **Figma sync pending** |
| 6 | [Ответ, Structured UI, Ingress](../completed/task-ios-redesign-messages.md) ✅ | Markdown, Structured, Ingress |
| 7 | [Настройки и аккаунт](../completed/task-ios-redesign-settings.md) ✅ | Settings, Account, Change password, Switch, разделы |
| 8 | [Обзор и деталка](../completed/task-ios-redesign-overview.md) ✅ | Overview, Archive, Fuel, даты, график, Search |
| 9 | [Действия и Здоровье](task-ios-redesign-actions-health.md) | Actions, Job, Health, Health — Access |
| 10 | [Экраны из чатов](task-ios-redesign-from-chats.md) | Notifications, Archive, Changed files, Diff |

У каждой задачи со 2-й: верстать по названным `Screen / …`. Парный `Light / …` не собирать отдельно. Проверки из [UI-тестов](task-ios-redesign-ui-tests.md) пишутся в той же задаче, что экран, и идут в уже существующий `fastlane ui_test`.
