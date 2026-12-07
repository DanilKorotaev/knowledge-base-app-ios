# Редизайн: палитра

**Эпик:** [task-epic-ios-redesign.md](../pending/task-epic-ios-redesign.md)  
**Статус:** ✅ Done (2026-12-07)  
**Макет:** страница Tokens, коллекции переменных **KB / Light** и **KB / Dark**, доска «Палитра».  
**Код:** новый файл `KnowledgeBaseApp/Theme/Palette.swift`. Экраны в этой задаче не перекрашивать.

## Что сделать

Один токен — пара light и dark, как `Color` в Youla (`lightValue` / `darkValue`, `value` смотрит на `traitCollection.userInterfaceStyle`). Тип не называть `Color`, чтобы не перекрыть SwiftUI. Группы — вложенные типы `Palette.Background`, `Palette.Text`, `Palette.Icon`, `Palette.UI`, `Palette.External`. Светлая и тёмная выбираются системой. Экрана выбора темы нет.

Значения ниже. Имя в коде совпадает с именем переменной в Figma: `Background/page` → `Palette.Background.page`.

| Токен | Light | Dark |
|---|---|---|
| Background.page | `#F2F2F7` | `#000000` |
| Background.surface | `#FFFFFF` | `#1C1C1E` |
| Background.elevated | `#FFFFFF` | `#2C2C2E` |
| Background.overlay | `#000000` 40% | `#000000` 45% |
| Text.primary | `#1C1C1E` | `#F2F2F7` |
| Text.secondary | `#8E8E93` | `#8E8E93` |
| Text.hint | `#636366` | `#636366` |
| Text.link | `#007AFF` | `#0A84FF` |
| Text.contrast | `#FFFFFF` | `#FFFFFF` |
| Icon.primary | `#1C1C1E` | `#F2F2F7` |
| Icon.accent | `#007AFF` | `#0A84FF` |
| Icon.danger | `#FF3B30` | `#FF453A` |
| UI.accent | `#007AFF` | `#0A84FF` |
| UI.onAccent | `#FFFFFF` | `#FFFFFF` |
| UI.danger | `#FF3B30` | `#FF453A` |
| UI.success | `#34C759` | `#30D158` |
| UI.warning | `#FF9500` | `#FF9F0A` |
| UI.divider | `#D1D1D6` | `#38383A` |
| UI.inactive | `#C7C7CC` | `#636366` |
| External.telegram | `#2AABEE` | `#2AABEE` |

Нужны и `UIColor`, и `SwiftUI.Color`, чтобы токен можно было поставить и в UIKit, и во вью.

## Не делать

Перекрашивать экраны. Это следующие задачи: они берут размеры с кадра `Screen / …` и цвет из этой палитры. Отдельный проход по светлым кадрам не нужен: расположение то же, отличается только цвет, а его уже выбирает палитра.

## Готово, когда

Тёмные и светлые цвета доступны вьюхам. Юнит-тест на каждый токен: при `.light` левый столбец таблицы, при `.dark` правый. Экраны ещё не переведены на палитру.
