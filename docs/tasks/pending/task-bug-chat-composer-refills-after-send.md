# Bug: после отправки композер снова заполнен черновиком

**Статус:** 📋 open (репорт 2026-12-10)  
**Приоритет:** 🔴 Высокий  
**Категория:** Баг, composer draft, optimistic send

## Симптомы

1. Наговорил / прикрепил / отправил — optimistic bubble есть, ответ может уже грузиться.
2. Уходишь с экрана сессии (не обязательно «закрыть сессию») и возвращаешься → **поле ввода снова забито** тем же текстом/вложениями.
3. Даже когда ответ уже виден в ленте, композер сам не очищается.
4. UX: «шляпа» — сообщение как будто и в ленте, и в инпуте.

Канон (уже задуман в `task-ux-chat-error-retry-instead-of-draft-restore`): после send **не** возвращать draft в composer; fail → Retry на bubble.

## Гипотезы

1. **Disk draft переживает send**  
   `detachComposerForSend()` чистит только in-memory; `clearSavedComposerDraft()` — только после `succeeded`.  
   Если ChatView уничтожен mid-send (см. navigation pop), Task отменяется → clear не вызывается → `restoreComposerDraftIfNeeded()` на следующем open поднимает store.

2. **Promote копирует draft на новый session id**  
   `promoteLocalDraft` save’ит draft под server id. Reopen уже **серверной** сессии грузит этот store, даже если UI detach’нул.

3. **Гонка persist**  
   `onDisappear` / `scheduleComposerDraftSave` (350 ms) / scene background могут записать snapshot после detach или до clear.

4. **«Успех» локальный без ack**  
   Частично закрыто в outbox-задаче; residual — clear до `user_message_acked` vs reopen до clear.

## Что менять

- [ ] Единый lifecycle: send start → composer UI empty **и** disk draft помечен `inflight` / привязан к `client_message_id`, не как «обычный редактируемый черновик».
- [ ] `clearSavedComposerDraft` / tombstone после ack **или** явный abandon при Retry-path; reopen не должен `restore` inflight payload в text field.
- [ ] На reopen: если в ленте есть matching optimistic/`client_message_id` user turn — composer пустой.
- [ ] Запретить `persistComposerDraftNow` писать non-empty draft, пока `isSending` / есть pending outbox для сессии (уже частично через `shouldPersistComposerDraft` — закрыть дыры onDisappear + promote remap).
- [ ] Unit: send → destroy VM → recreate → composer empty, bubble/retry state intact.
- [ ] Manual: send with photos → leave during upload → reopen → input empty.

## Файлы

- `ChatViewModel+Send.swift` / `+SendDelivery.swift` — detach / clear / fail paths
- `ChatViewModel.swift` — `promoteLocalDraft`, `restoreComposerDraftIfNeeded`, `shouldPersistComposerDraft`
- `ComposerDraftStore.swift`
- `ChatView.swift` — onDisappear persist

## Связанные

- `task-ux-chat-error-retry-instead-of-draft-restore.md` (completed) — канон; residual bug
- `task-bug-chat-send-outbox-optimistic-merge.md` — P1 outbox / ack
- `task-bug-composer-send-voice-attachments-failure.md` — clear disk too early (обратная ошибка)
- `task-bug-chat-navigation-pop-on-draft-promote.md` — частый триггер «leave mid-send»
