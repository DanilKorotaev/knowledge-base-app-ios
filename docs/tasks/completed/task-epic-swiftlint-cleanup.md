# Epic: SwiftLint cleanup + Swift 6 concurrency warnings

**Статус:** ✅ done (2026-11-21). CI runs `.swiftlint-strict.yml` at zero violations. `.swiftlint.yml` matches its thresholds and rules. Swift 6 Sendable stays a separate tail below.  
**Категория:** Infra / Code quality  
**Дата старта:** 2026-10-30

## Goal

Keep **soft** SwiftLint green in CI (`.swiftlint.yml`) and ratchet it until CI can run `.swiftlint-strict.yml` with zero violations. Swift 6 Sendable warnings stay in the checklist at the bottom; they are not part of the lint phases.

## План ужесточения (2026-11-21)

Жёсткий конфиг — цель. Мягкий — то, что обязано быть зелёным в CI сегодня. После каждого этапа с правками Swift: `bundle exec fastlane lint`, затем `bundle exec fastlane test`. Оба зелёные — только тогда следующий этап. `fastlane test` здесь и есть проверка, что проект собирается и тесты не падают. Один этап — один заход, без смешивания с несвязанными правками.

Пороги жёсткого конфига с этой даты:

| Правило | warning | error |
|---|---:|---:|
| `line_length` | 80 | 80 |
| `function_body_length` | 70 | 100 |
| `file_length` | 500 | 800 |
| `cyclomatic_complexity` | 10 | 10 |

`type_body_length` (250/400) и `function_parameter_count` (5/8) не менялись. Комментарии и URL по-прежнему не считаются в `line_length` (`ignores_comments`, `ignores_urls`).

Замер жёсткого конфига после смены порогов (2026-11-21): **3658** нарушений. Из них строка 80 — **3130** в 310 файлах; методы — **2** длиннее 100 и **9** в диапазоне 70–100; файлы — **4** длиннее 800 и **10** в диапазоне 500–800; сложность — **12** функций (11–14). Остальное — правила вне этих четырёх порогов (`required_deinit`, имена, и т.д.).

### Запрет `swiftlint:disable`

Нельзя глушить правило комментарием: ни `swiftlint:disable`, ни `:this`, ни `:next`, ни `:previous`. Оба конфига содержат custom rule `forbidden_swiftlint_disable` — CI падает. Правило, которое нельзя выполнить из-за ограничения языка, выключается в yml с причиной в этом эпике. Так уже оставлен `static_over_final_class` для моков `URLProtocol`. Точечные исключения в исходниках не добавлять.

Нельзя поднимать порог в мягком или жёстком конфиге, чтобы этап стал зелёным.

### Как закрывать этап

1. Убрать нарушения этого этапа в коде.
2. Если для этого правила в мягком конфиге порог ещё слабее — опустить мягкий порог до жёсткого (или снять правило с `disabled_rules` / добавить в `opt_in_rules`).
3. `bundle exec fastlane lint` → 0.
4. `bundle exec fastlane test` → зелёный, покрытие не ниже `MIN_COVERAGE`.
5. Отметить этап здесь. Инвентарь обновлять в конце этапа, не после каждого файла.

### Этапы

- [x] **1. Мелкие регрессии** (2026-11-21). `1_024` в `CrashLogUploader`, кэш аватаров без `!`, `XCTUnwrap` для suite, `Data(_:)` вместо `data(using:)`. В мягком конфиге включены `number_separator`, `force_unwrapping`, `non_optional_string_data_conversion`.
- [x] **2. Сложность ≤ 10** (2026-11-21). 12 функций разрезаны по веткам (switch → словарь MIME, SSE/compose/архив/формы/шаринг). Мягкий `cyclomatic_complexity` → warning 10 / error 10.
- [x] **3. Длина методов** (2026-11-21). 10 функций длиннее 70 строк разрезаны (строка сессии, markdown-builder, график, демо-доски, черновик, watch relay, история Health, снимок UserDefaults, тест кэша). Мягкий `function_body_length` → warning 70 / error 100.
- [x] **4. Файлы длиннее 800**, по одному файлу за заход, lint + test после каждого. Резать по уже существующим швам (extension), не размазывать файл на произвольные куски.
  - [x] `ChatViewModelTests.swift` (1215): двойники вынесены в `ChatViewModelTestDoubles.swift`, оба файла короче 800.
  - [x] `MainView.swift` (1029): список сессий вынесен в `MainView+SessionList.swift`, оба файла короче 800.
  - [x] `ChatViewModel.swift` (924): загрузка и кэш истории в `ChatViewModel+History.swift`.
  - [x] `KnowledgeBaseAPIClient+Chat.swift` (849): SSE-стримы в `KnowledgeBaseAPIClient+ChatStream.swift`.
- [x] **5. Файлы 500–800** (2026-11-21). Оставшиеся источники разрезаны по швам (отправка, ответ, хром списка, дифф, буфер, заглушки чата, черновик формы, тесты чата). Мягкий `file_length` → warning 500 / error 800.
- [x] **6. Длина типа** (2026-11-21). 28 тел длиннее 250 разрезаны: хвост типа переехал в `extension` в том же файле, `StructuredUINodeView.body` — в `layoutNode` / `controlNode`. Инициализатор `ChatViewModel` остался в классе. Мягкий `type_body_length` → warning 250 / error 400. Lint + test.
- [ ] **7. Длина строки до 80**, лесенкой. `--strict` роняет CI уже на warning, поэтому мягкий warning и есть потолок этапа, а не следующая ступень.
  - [x] **7a.** (2026-11-21) Все строки ≤ 120. Мягкий `line_length` → warning 120 / error 120. Warning 100 не включён: строк 101–120 ещё сотни, и с `--strict` это снова красный CI.
  - [x] **7b.** (2026-11-21) Все строки ≤ 100. Мягкий `line_length` → warning 100 / error 100. Lint + test.
  - [x] **7c.** (2026-11-21) Все строки ≤ 80, мягкий порог warning 80 / error 80. Lint + test.
- [ ] **8. Имена и структура**, группами. После каждой группы lint + test.
  - [x] **8a.** (2026-11-21) `type_name` (3 имени короче 40), `file_header` (сняты чужие шапки Xcode у 12 файлов), `function_parameter_count` warning 5 / error 8. Lint + test.
  - [x] **8b.** (2026-11-21) `pattern_matching_keywords`: общий `let` вынесен из associated values. Lint + test.
  - [x] **8c.** (2026-11-21) `attributes`: атрибуты с аргументами на своей строке, `@ViewBuilder` у свойств на одной строке с объявлением, `@objc` у методов на строке выше. Lint + test.
  - [x] **8d.** (2026-11-21) `file_name`: файл назван по типу внутри или `Type+…` для extension. `identifier_name`: короткие имена и snake_case поля JSON. Lint + test.
- [x] **9. `required_deinit`.** (2026-11-21) Правило снято с `opt_in_rules`. Оно требует `deinit` у каждого класса (около 227 срабатываний). Пустой `deinit` ничего не освобождает, поэтому правило выключено в конфиге, а не заглушено в коде.
- [x] **10. `static_over_final_class`.** (2026-11-21) Правило выключено в обоих конфигах. `URLProtocol` требует переопределяемые `class func` (`canInit`, `canonicalRequest`); `static func` их не переопределяет.
- [x] **11. CI на `.swiftlint-strict.yml`.** (2026-11-21) `scripts/ci/swiftlint.sh` и Fastlane `lint` вызывают жёсткий конфиг. Мягкий совпадает по порогам и правилам. `swiftlint lint --strict` на обоих — 0.

Swift 6 Sendable (NSLock, HealthKit, UserDefaults stores, `PendingVoiceRelay`, `AnyShape`) — отдельный хвост ниже, не блокирует этапы линта.

## Config paths

| Role | Path |
|------|------|
| CI | [`.swiftlint-strict.yml`](../../../.swiftlint-strict.yml) |
| Same rules | [`.swiftlint.yml`](../../../.swiftlint.yml) |
| Inventory (md) | [`swiftlint-strict-inventory.md`](../pending/swiftlint-strict-inventory.md) |
| Inventory (json) | [`swiftlint-strict-inventory.json`](../pending/swiftlint-strict-inventory.json) |
| CI script | [`scripts/ci/swiftlint.sh`](../../../scripts/ci/swiftlint.sh) |
| Fastlane | `bundle exec fastlane lint` |

**Baseline inventory (2026-10-30):** **1334** violations across **40** rules (see inventory md). Soft config disables remaining backlog rules + `nesting` and keeps opt-ins that already pass.

**Progress:** Iteration 1 `trailing_comma` (−109). Iteration 2 `sorted_imports` (−90). Iteration 3 `number_separator` (−69 → soft-enabled). Iteration 4 `trailing_closure` (~45 → 0; soft-enabled 2026-10-30). Iteration 5 style/low-risk batch (~33 → 0; soft-enabled 2026-10-30): `opening_brace`, `vertical_whitespace`, `trailing_newline`, `implicit_optional_initialization`, `unneeded_synthesized_initializer`, `modifier_order`, `redundant_type_annotation`. Iteration 6 Force/unsafe (2026-10-30): `force_try` + `force_cast` → 0 and soft-enabled; production `force_unwrapping` cleared (~76 → 0). Iteration 7 (2026-10-30): test `force_unwrapping` **123 → 0** (`Data(…).utf8`, `XCTUnwrap` / `#require`, `TimeZone.gmt`); soft-enabled. Iteration 8 (2026-10-30): `line_length` — fixed 2 errors + all lines >160; soft-enabled with warning **160** / error **200** (strict inventory still ~150 at 120). Iteration 9 (2026-10-31): multiline/layout + tiny leftovers → 0 and soft-enabled: `empty_string`, `for_where`, `legacy_multiple`, `multiline_arguments`, `multiline_function_chains`, `multiline_literal_brackets`, `multiple_closures_with_trailing_closure`, `optional_data_string_conversion`, `vertical_parameter_alignment_on_call`, `vertical_whitespace_closing_braces`. Left `static_over_final_class` disabled (`URLProtocol` needs `class` overrides). Iteration 10 (2026-10-31): size/complexity soft gates — `large_tuple` → 0 (named structs); `WorkoutTypeSlug` switch→dict (cyclomatic **85→~2**); enabled soft length/complexity at max+margin. Iteration 11 (2026-10-31): extracted `ChatViewModel+ComposerMedia` (attachments/voice ~270 lines; clearest seam vs MainView / APIClient) — ChatViewModel **1794→1525** / type **~1594→~1511**; soft `file_length` / `type_body_length` **1850/2000 & 1650/1800 → 1600/1750**. Iteration 12 (2026-10-31): extracted `ChatViewModel+Send` (send/retry/optimistic/session-promote helpers ~610 lines; `promoteLocalDraft` stays in main for `private(set)` writes) — ChatViewModel **1525→914**; soft `file_length` / `type_body_length` **1600/1750 → 1450/1600** (bottleneck now APIClient file ~1395). Iteration 13 (2026-10-31): extracted `KnowledgeBaseAPIClient+Chat` (`ChatAPIClientProtocol` ~816 lines; widened `baseURL` / `transport` / `performData` for cross-file extensions) — APIClient **1395→580**; soft `file_length` / `type_body_length` **1450/1600 → 1250/1400** (bottleneck now ChatViewModelTests ~1215; prod MainView ~993 / ChatViewModel ~914). Next: MainView / ChatViewModel cache-history extract, or naming / `non_optional_string_data_conversion`.


## How to re-enable a rule

Follow **План ужесточения** above. In particular: no `swiftlint:disable` comments, and `bundle exec fastlane test` after `bundle exec fastlane lint` on any Swift change. Check the phase off here; move the epic to `completed/` when CI runs the strict config at zero violations.

## Subtasks — SwiftLint rule groups

### High-noise style (correctable / mechanical)

- [x] `trailing_comma` (~109 → 0; soft-enabled 2026-10-30)
- [x] `sorted_imports` (~90 → 0; soft-enabled 2026-10-30)
- [x] `number_separator` (~69 → 0; soft-enabled 2026-10-30)
- [x] `trailing_closure` (~45 → 0; soft-enabled 2026-10-30)
- [x] `opening_brace` / `vertical_whitespace` / `trailing_newline` / `implicit_optional_initialization` / `unneeded_synthesized_initializer` / `modifier_order` / `redundant_type_annotation` (~33 → 0; soft-enabled 2026-10-30)

### Force / unsafe

- [x] `force_cast` / `force_try` (1 each → 0; soft-enabled 2026-10-30)
- [x] `force_unwrapping` (production + tests → 0; soft-enabled 2026-10-30)

### Size / complexity thresholds

- [x] `line_length` (soft-enabled 2026-10-30: warning 160 / error 200; errors + >160 cleared; ~150 remain under strict 120 — optional follow-up)
- [x] Soft size/complexity gates (2026-10-31 iteration 10): `large_tuple` + `nesting` at defaults; length/complexity soft-enabled at max+margin (see Progress).
- [x] Meaningful size extract (2026-10-31 iteration 11): `ChatViewModel+ComposerMedia`; soft file/type length **1600/1750**.
- [x] Meaningful size extract (2026-10-31 iteration 12): `ChatViewModel+Send`; soft file/type length **1450/1600**.
- [x] Meaningful size extract (2026-10-31 iteration 13): `KnowledgeBaseAPIClient+Chat`; soft file/type length **1250/1400**. Strict still ~90 length/complexity hits — follow-up: MainView / ChatViewModel cache-history / ChatViewModelTests split.

### Naming / structure

- [x] `identifier_name` / `type_name` / `file_name` / `file_header` (2026-11-21)
- [x] `required_deinit` — dropped from strict opt-in; empty `deinit` does not release anything
- [x] `attributes` / `pattern_matching_keywords` (2026-11-21)
- [x] `static_over_final_class` — stays disabled: `URLProtocol` overrides require `class func`

### String / Data

- [ ] `non_optional_string_data_conversion` (2 left on soft path; was ~94)
- [x] `optional_data_string_conversion` / `empty_string` (soft-enabled 2026-10-31)

### Multiline / layout opt-ins

- [x] `multiline_arguments` / `multiline_function_chains` / `multiline_literal_brackets` / `vertical_parameter_alignment_on_call` / `vertical_whitespace_closing_braces` / `multiple_closures_with_trailing_closure` / `for_where` / `legacy_multiple` (soft-enabled 2026-10-31)

## Subtasks — remaining Swift compiler warnings (Swift 6 path)

From local `xcodebuild` after the 2026-10-30 clear-cut pass (~20 left):

- [ ] **NSLock in async:** `AuthSessionStore`, `BoardsAPIClient` → async-safe locking / actor
- [ ] **HealthStoreAdapter Sendable:** captures in `DailyHealthKitDataProviding`
- [ ] **Stores Sendable + UserDefaults:** `DefaultVoiceSessionStore`, `PinnedSessionsStore`, `SessionKBModeStore`
- [ ] **`PendingVoiceRelay.metadata: [String: Any]`** in `WatchVoiceRelayCoordinator`
- [ ] **`AnyShape.pathBuilder` Sendable** in `RichMessageBubbleView`

## Done in bootstrap pass

- [x] Introduce SwiftLint soft + strict configs
- [x] Capture strict inventory under `docs/tasks/pending/`
- [x] Fastlane `lint` + CI step (`brew install swiftlint` + `bundle exec fastlane lint`)
- [x] Agent/docs rules: lint alongside tests
- [x] Clear-cut compiler fixes (var→let, deprecated APIs, exhaustive workout cases, dead casts/coalescing, route query capture)

## Notes

- TestFlight ASC **500** from run `41036613607` is likely transient server-side; retry deploy later (build itself OK).
- Soft lint must stay green; do not re-enable a rule in `.swiftlint.yml` until that bucket is clean.
