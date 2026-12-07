# Редизайн: ответ, Structured UI, Ingress

**Эпик:** [task-epic-ios-redesign.md](task-epic-ios-redesign.md)  
**Кадры:** `Screen / Chat — Markdown …`, `Structured …`, `Ingress …`  
**Код:** рендер Markdown, `StructuredUI*`, `ExternalMessageBubbleView`  
**Сначала:** [палитра](../completed/task-ios-redesign-theme.md). Цвета только её токенами.  
**Верстать по:** кадрам из строки выше. Парный `Light / …` — те же размеры и расположение, его отдельно не собирать.

## Ответ

Слева, без синего пузыря. Время под ответом. Показать то, что приложение уже умеет: заголовки, жирный, курсив, код, ссылки, списки, цитату, линию, таблицу и её полный экран.

Не добавлять то, чего рендер не умеет: чеклисты, `[[wiki]]`, mermaid. «easy jog» остаётся серым, зачёркивания в API нет.

## Structured UI

Сверять с кадрами content, actions, confirm, form, data. Типы только те, что уже рисует клиент: vstack, hstack, text, markdown, divider, button, list_row, confirm, checkbox, radio, select, text_field, image, link, file, callouts, progress, date, time, slider, stepper, metric, table, chart, timer.

Подтверждение — шит. Две и больше метрик в ряд становятся сеткой. В строке списка не больше трёх метрик.

## Ingress

Карточка слева. В шапке аватар или значок радио, подпись источника, заголовок и время события. «Show details» только если есть текст или ссылки. Кадры: свёрнутая «CI failed», развёрнутая с деталью и ссылкой, только заголовок Grafana без шеврона, безымянная «External».

Время события внутри карточки, второй штамп под ней не нужен.
