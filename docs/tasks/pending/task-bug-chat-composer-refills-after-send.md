# Bug: после отправки композер снова заполнен черновиком

**Статус:** ✅ fixed in code (2026-12-10) — ждёт ручной QA  
**Приоритет:** 🔴 Высокий  
**Категория:** Баг, composer draft, optimistic send

## Симптомы

1. Наговорил / прикрепил / отправил — optimistic bubble есть, ответ может уже грузиться.
2. Уходишь с экрана сессии и возвращаешься → **поле ввода снова забито** тем же текстом/вложениями.
3. Даже когда ответ уже виден в ленте, композер сам не очищается.

## Корневая причина

`detachComposerForSend()` чистил только in-memory UI. Manifest на диске оставался до `clearSavedComposerDraft()` после полного успеха. Leave mid-send (или до clear) → destroy VM → reopen → `restoreComposerDraftIfNeeded()` поднимал старый draft в поле.

## Исправление

- [x] `ComposerDraftStore.clearRestorableContent` — удаляет `manifest.json`, **файлы** для in-flight upload / Retry оставляет.
- [x] `detachComposerForSend` вызывает clearRestorableContent (текущий + deferred draft ids).
- [x] Unit: `testReopenDuringInFlightSendDoesNotRefillComposer` (TDD: red → green).
- [x] Обновлены inflight / failed-send draft store expectations.
- [x] UITest: `testSendLeaveReopenKeepsComposerEmpty`.
- [ ] Ручной QA: голос на существующей сессии → send → back → open → composer пустой.

## QA

1. Существующая сессия → голос или текст → Отправить → дождаться обработки.
2. Назад на список → снова открыть сессию.
3. **Ожидание:** поле ввода пустое; сообщение только в ленте.

## Связанные

- `task-ux-chat-error-retry-instead-of-draft-restore.md` (completed)
- `task-bug-chat-navigation-pop-on-draft-promote.md` (fixed)
- `task-bug-chat-send-outbox-optimistic-merge.md` — outbox P1

## CI

- Lint follow-ups: `a18a1f9`, `e845521` (file split / trailing commas).
