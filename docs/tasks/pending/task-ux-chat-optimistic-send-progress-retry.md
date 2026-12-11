# UX: прогресс отправки на optimistic bubble + retry без возврата в composer

**Статус:** 🟡 in progress — delivery `.sending`/`.failed` + sending row (2026-12-11); per-attachment progress ещё нет  
**Приоритет:** Высокий  
**Категория:** UX, optimistic UI, вложения

## Проблема

Сейчас после «Отправить»:

- композер сразу пустеет (`detachComposerForSend`) — ок;
- optimistic bubble появляется, но **нет понятного Progress/Activity** на время upload текста/картинок;
- непонятно, можно ли уходить с экрана, пока фото ещё грузятся;
- при fail retry частично есть (`MessageSendRetryBar` / `pendingSendRetry`), но не доведён до «как в мессенджере»: per-attachment state, явный sending/failed на бабле.

## Целевой UX

1. Optimistic user bubble сразу после tap Send.
2. Индикатор **отправки текста/всего сообщения** (spinner / progress на бабле или status row).
3. Для **каждой картинки (и желательно video/file)** — свой uploading overlay / Progress, пока байты не ушли.
4. Успех → обычный server bubble (merge по `client_message_id`).
5. Fail → тот же bubble в состоянии failed + **Retry** (и опционально удалить); **composer не заполнять** (см. `task-bug-chat-composer-refills-after-send`).
6. Не требовать «не закрывай экран» без сигнала — либо outbox доживает фон, либо явный «отправляется…» пока view жив.

## Что менять

- [x] Модель delivery state: `sending | failed` на optimistic bubble (`MessageDeliveryState` / `messageDeliveryById`).
- [ ] `uploading(progress)` per-attachment ещё нет.
- [x] UI: status row «Отправка…» под bubble при `.sending`.
- [ ] Overlay на `AttachmentImageGrid` / per-image progress.
- [ ] Compose upload pipeline: репортить progress per part (URLSession task progress → ViewModel).
- [ ] Retry переиспользует snapshot draft/`client_message_id`, не text field.
- [x] Unit: sending mid-flight / failed / cleared on success.
- [ ] Manual + unit: 3 фото slow network → 3 progress; airplane → failed + retry.

## Файлы

- `ChatViewModel+Send*.swift`, `RichMessageBubbleView`, `AttachmentImageGrid`
- `MessageSendRetryBar` / `FailedSendRetry`
- multipart compose in `URLSessionKnowledgeBaseAPIClient+Chat*`

## Связанные

- `task-bug-chat-send-outbox-optimistic-merge.md` — outbox + explicit bubble states
- `task-ux-chat-error-retry-instead-of-draft-restore.md`
- `task-ux-structured-ui-optimistic-ui-bubble-retry.md` — похожий паттерн для `[UI]` events
- `task-bug-chat-empty-message-bubble.md` — пустой optimistic при media
