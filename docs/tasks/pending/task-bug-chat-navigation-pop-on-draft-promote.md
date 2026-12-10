# Bug: выкидывает из чата на список при голосе / первом send с draft

**Статус:** ✅ fixed in code (2026-12-10) — ждёт ручной QA  
**Приоритет:** 🔴 P0  
**Категория:** Баг, навигация, lazy draft, голос

## Симптомы

1. Пустая сессия (`+` → local draft) → записал голосовуху → **Отправить** → экран чата **закрывается**, остаёшься на списке сессий.
2. Иногда то же во время **обработки/транскрибации** голоса (ещё до send): «просто швыряет назад на главный».
3. Черновик на диске спасает контент — без него сообщение было бы потеряно.

## Корневая причина

`NavigationLink(value: KBSession)` в `List` + refresh списка (`kbSessionThreadDidChange` / появление local-draft row) заставляли SwiftUI снимать destination. Параллельно `promoteLocalDraft` менял `session.id`, а `ChatView.task(id: session.id)` пересоздавал load/scroll mid-send.

## Исправление

- [x] `ChatRoute` со стабильным `navigationID` (Hashable только по нему).
- [x] Path: `[ChatRoute]` вместо `NavigationPath` + `KBSession`.
- [x] Список: programmatic `Button` → `openSession` (не `NavigationLink(value:)`).
- [x] `promoteLocalDraft` шлёт `previousSessionId`; MainView remaps seed **без** смены `navigationID`.
- [x] `ChatView.chatLoadIdentity` заморожен на push — `.task` не рестартится на promote.
- [x] Unit: `ChatRouteTests`.
- [x] UITest: `testDraftFirstSendDoesNotPopToSessionList` (stub `-UITesting`).
- [ ] Ручной QA (шаги ниже; голос на устройстве UITest не покрывает).

## QA — воспроизведение (до фикса ломалось; после — остаёшься в чате)

### A. Первый send с пустого draft + голос (главный кейс)

1. Открыть вкладку Чаты.
2. Нажать **+** (пустой local draft, без строки в списке).
3. Зажать/тапнуть mic → записать короткую голосовуху → отпустить / Send в recording UI так, чтобы клип попал в composer (или текст транскрипта).
4. Нажать **Отправить** в композере.
5. **Ожидание:** остаёшься на экране чата; появляется optimistic/user bubble; идёт обработка ответа.  
   **Было:** мгновенный pop на список сессий.

### B. Текст с пустого draft

1. **+** → ввести текст → **Отправить**.
2. **Ожидание:** чат не закрывается; сессия промоутится в серверную, title обновляется.

### C. Draft из списка (после swipe-back с непустым composer)

1. **+** → набрать текст / добавить фото → swipe back.
2. В списке появилась строка «Черновик» → открыть её снова.
3. **Отправить**.
4. **Ожидание:** без pop; после успеха draft-строка сменяется обычной сессией.

### D. Транскрибация без send

1. **+** → записать голос так, чтобы шла транскрибация в composer (ещё не Send).
2. Подождать завершения транскрипта / появления chip.
3. **Ожидание:** экран чата не сбрасывается на список.

### Логи

В Log / tag `Chat`: строки `[chat-nav] promote remap draft=… → … pathCount=1` при успешном первом send.

## Файлы

- `KnowledgeBaseApp/Models/ChatRoute.swift`
- `KnowledgeBaseApp/Views/MainView.swift`
- `KnowledgeBaseApp/Views/MainView+SessionList.swift`
- `KnowledgeBaseApp/Views/MainView+SessionChrome.swift`
- `KnowledgeBaseApp/ViewModels/ChatViewModel.swift`
- `KnowledgeBaseApp/Views/Chat/ChatView.swift`
- `KnowledgeBaseAppTests/ChatRouteTests.swift`

## Связанные

- `task-ux-lazy-new-chat.md` (completed)
- `task-bug-chat-composer-refills-after-send.md`
- `task-bug-chat-send-outbox-optimistic-merge.md`
