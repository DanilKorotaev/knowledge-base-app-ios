# Bug: лента сообщений моргает / чёрный экран / уезжает скролл

**Статус:** 📋 open (репорт 2026-12-10)  
**Приоритет:** Высокий  
**Категория:** Баг, ScrollView, LazyVStack, пагинация

## Симптомы

1. Список сообщений **моргает**, на мгновение пропадает (чёрный/пустой фон).
2. Скролл **сам уезжает** вверх / в середину, хотя ожидаешь низ (свежие сообщения) или стабильную позицию.
3. При большом чате обычный `VStack` лагает — нужен lazy, но текущий `LazyVStack` даёт артефакты.

## Контекст кода

- `ChatView.messagesScrollView`: `ScrollView` + `LazyVStack` + `ScrollViewReader`.
- `.defaultScrollAnchor(.bottom)`.
- Интенты: `ChatScrollIntent.scrollToBottom` / `.preserve(messageId:)` (`ChatView+Scroll`).
- Пагинация older: geometry near top + sentinel + settle window 0.85s.
- `.task(id: viewModel.session.id)` → `resetChatScrollState()` + `load()` — при promote/id flip сбрасывает готовность скролла.
- `showsCenteredLoader`: `isLoading && messages.isEmpty` — короткий пустой кадр выглядит как «чёрный экран».
- Ранее в RELEASES: `1.0.36` — «Restore LazyVStack for chat message list» (уже откатывали с полного стека).

## Гипотезы

1. **Пересоздание identity**  
   Смена `message.id` (optimistic → server ack), появление/исчезновение waiting/streaming placeholders (`__kb_assistant_*`), reloadLatestWindow — LazyVStack выкидывает offscreen views → вспышка пустоты + прыжок anchor.

2. **Конфликт scroll intents**  
   `scrollToBottom` на каждый growth стрима vs `preserve` после prepend older vs `defaultScrollAnchor(.bottom)` vs пользовательский scroll — гонка proxy.scrollTo.

3. **Reset на session id / refresh**  
   Promote mid-send или `reloadLatestWindow` обнуляет `isChatScrollReady` / messages window → loader или empty Lazy stack.

4. **Pagination cascade**  
   После prepend `onAppear`/geometry снова у top edge → лишний `loadOlder` или preserve на неверный id.

5. **Тяжёлый bubble layout**  
   Markdown / image grid / structured UI в lazy cell → estimated height 0 → jump when realized (классика LazyVStack).

## Что менять (направление)

- [ ] Зафиксировать воспроизведение + логи (`ChatPaginationLogger` / `ChatOpenLogger`): open, promote, stream tick, loadOlder, scrollIntent.
- [ ] Не показывать centered loader, если уже есть optimistic/in-flight UI; не `messages = []` на mid-send reload.
- [ ] Стабильные id для user turns (`client_message_id`) — не менять `.id` view при ack (обновлять модель in place).
- [ ] Развести auto-stick-to-bottom (только если near bottom) и preserve-on-prepend; не звать scrollTo при user drag.
- [ ] Оценить альтернативы без возврата к полному VStack:  
  - окна/страницы с фиксированным хвостом (уже pageSize=5 — проверить merge);  
  - UIKit `UICollectionView` / `UITableView` bridge для ленты;  
  - `scrollTargetLayout` / iOS 17+ APIs если стабильнее.
- [ ] Placeholder высоты для image/markdown, пока контент грузится (меньше jump).
- [ ] Регрессия: длинный чат (100+), send, stream, load older ×3 — нет black flash, низ остаётся низом если был у низа.

## Файлы

- `ChatView.swift`, `ChatView+Scroll.swift`
- `ChatViewModel+History.swift` (merge / loadOlder / scrollIntent)
- `ChatOlderLoadScrollMetrics.swift`, `ChatPaginationLogger.swift`
- bubble views (`RichMessageBubbleView`, streaming)

## Связанные

- `task-bug-chat-navigation-pop-on-draft-promote.md` — promote → task reset
- `task-bug-chat-send-outbox-optimistic-merge.md` — optimistic id swap
- `task-ux-chat-streaming-feedback.md` (completed) — placeholders в ленте
