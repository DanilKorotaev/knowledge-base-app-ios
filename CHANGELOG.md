# Changelog

All notable changes to the Knowledge Base iOS app are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Marketing version (`CFBundleShortVersionString`) comes from the root [`VERSION`](VERSION) file.
Build number (`CFBundleVersion`) is the CI run number (`GITHUB_RUN_NUMBER`) and is listed in [`docs/RELEASES.md`](docs/RELEASES.md).

On each successful **main → TestFlight** deploy, CI auto-bumps **PATCH** (unless a minor/major was requested), folds commit subjects + `[Unreleased]` into a new section below, then tags `ios/v*`. See [`docs/RELEASE_PROCESS.md`](docs/RELEASE_PROCESS.md).

## [Unreleased]

## [2.0.38] - 2026-12-17

### Changed

- Release packaging / TestFlight upload.

## [2.0.37] - 2026-12-17

### Added

- Put Yandex Disk under Account disks

### Changed

- Run CI and TestFlight on Mac mini self-hosted runner
- Use Homebrew Ruby on self-hosted Mac mini runner

## [2.0.36] - 2026-12-16

### Added

- Connect Yandex Disk from Settings

### Fixed

- Cover Yandex Disk settings so CI stays above 35%

## [2.0.35] - 2026-12-11

### Added

- Mark optimistic send bubbles sending/failed

### Changed

- Add development Device IPA workflow for Wi-Fi install
- Satisfy SwiftLint on send delivery helpers
- Wrap remaining SwiftLint line_length hits

## [2.0.34] - 2026-12-10

### Changed

- Fix SwiftLint after chat draft navigation changes
- Note SwiftLint follow-up for composer refill task

### Fixed

- Stop composer refill after send on reopen
- Repair ChatNavigation extract after lint split

## [2.0.33] - 2026-12-10

### Changed

- UITest that draft first send stays on chat

### Fixed

- Keep chat open when draft session is promoted

## [2.0.32] - 2026-12-09

### Changed

- Release packaging / TestFlight upload.

## [2.0.31] - 2026-12-09

### Fixed

- Stop Structured UI note field focus/typing lag
- Health sync catch-up and background pipeline
- Drop invalid UIBackgroundModes healthkit for ASC

## [2.0.30] - 2026-12-08

### Changed

- Release packaging / TestFlight upload.

## [2.0.29] - 2026-12-08

### Changed

- Release packaging / TestFlight upload.

## [2.0.28] - 2026-12-08

### Changed

- Canonize tap-to-record UX; mark overview done in epic

## [2.0.27] - 2026-12-08

### Changed

- Raise Fastlane showBuildSettings timeout for TestFlight

### Fixed

- Keep text/attachments while recording; fill waveform to timer

## [2.0.26] - 2026-12-08

### Fixed

- Tap-to-record voice like ChatGPT (confirm → transcribe)

## [2.0.25] - 2026-12-07

### Fixed

- Sync polish, live waveform, composer-locked voice

## [2.0.24] - 2026-12-07

### Added

- Restyle Overview cards, archive, and board detail

### Changed

- Cover sync status banners for coverage gate

### Fixed

- Readable outgoing bubble text and voice on accent
- Polish sync notices and round session list cards

## [2.0.23] - 2026-12-07

### Fixed

- Clear SwiftLint gate for redesign follow-ups

## [2.0.22] - 2026-12-07

### Added

- Add Telegram sign-in when the server supports it

### Changed

- Sort the Telegram login file in the Xcode project
- Spell out the redesign tasks, starting with the palette

### Fixed

- Clone signing certs with a deploy key

## [2.0.21] - 2026-11-21

### Changed

- Ratchet SwiftLint toward the strict size limits
- Split chat history loading and message streams
- Split three files that were still over 500 lines
- Cap Swift files at 500 lines
- Cap Swift type bodies at 250 lines
- Cap Swift lines at 120 characters
- Cap Swift lines at 100 characters
- Cap Swift lines at 80 characters
- Enable SwiftLint type name and parameter gates
- Enable SwiftLint pattern matching keywords
- Enable the SwiftLint attributes rule
- Switch SwiftLint CI to the strict config

### Fixed

- Pin log_session onto Crashlytics reports

## [2.0.20] - 2026-11-13

### Changed

- Bound hung UI smoke tests so Actions cannot stall for hours

### Fixed

- Add NSCameraUsageDescription to stop TCC abort on camera

## [2.0.19] - 2026-11-11

### Fixed

- Wait for the Crashlytics dSYM upload to finish

## [2.0.18] - 2026-11-11

### Added

- Report crashes and log breadcrumbs through Crashlytics

## [2.0.17] - 2026-11-07

### Added

- Notifications inbox bell with unread badge

## [2.0.16] - 2026-11-06

### Added

- Human errors, client transcription id, auto-retry

### Fixed

- Sort imports in VoicePipelineErrorMessageTests
- Compile VoicePipelineErrorMessage transient check
- Remove duplicate VoicePipelineErrorMessageTests
- Align voice retry tests with silent timeout retries
- Add TransientThenSuccess stub for auto-retry test
- SwiftLint whitespace in voice retry tests

## [2.0.15] - 2026-11-06

### Changed

- Release packaging / TestFlight upload.

## [2.0.14] - 2026-11-06

### Changed

- Add Ingress settings screen for tokens, bindings, and rules.

### Fixed

- Fail-fast on SwiftLint and align notify outcomes.

## [2.0.13] - 2026-11-06

### Changed

- Show event time on external ingress bubbles.

## [2.0.12] - 2026-11-06

### Changed

- Add external ingress message bubbles with cached avatars.
- Wire CI/TestFlight notifies to KB App ingress URL secret.

### Fixed

- Fix external bubble project membership and relative avatars.
- Fix SwiftLint blank line and report overall CI to ingress.

## [2.0.11] - 2026-11-06

### Changed

- Restore in-flight reply UI from ChatViewModel init.

### Fixed

- Fix voice transcription storm from ChatViewModel init resume.

## [2.0.10] - 2026-10-31

### Changed

- Release packaging / TestFlight upload.

## [2.0.9] - 2026-10-31

### Changed

- Release packaging / TestFlight upload.

## [2.0.8] - 2026-10-31

### Changed

- Release packaging / TestFlight upload.

## [2.0.7] - 2026-10-31

### Changed

- Enable soft line_length (160/200) after clearing errors and long lines.

## [2.0.6] - 2026-10-30

### Changed

- Clear remaining test force_unwrapping and enable in soft CI.

## [2.0.5] - 2026-10-30

### Changed

- Release packaging / TestFlight upload.

## [2.0.4] - 2026-10-30

### Changed

- Release packaging / TestFlight upload.

## [2.0.3] - 2026-10-30

### Changed

- Release packaging / TestFlight upload.

## [2.0.2] - 2026-10-30

### Changed

- Add soft SwiftLint CI gate with strict inventory and cleanup epic.

## [2.0.1] - 2026-10-30

### Changed

- Add Structured UI demo boards and Light/Dark screenshot lane for Figma.

### Fixed

- Fix auth logout/session handling and improve login UX for multi-server use.

## [2.0.0] - 2026-10-26

### Changed

- Multi-user KB App: JWT login/register, Keychain session, refresh on 401
- Switch between saved accounts with per-account offline cache (until full logout)
- Board presets catalog install into Overview / Actions
- Nextcloud-style server-first login; pick or create `kb_folder`
- Push registration after login; per-user device tokens
- Account-centric Settings (no baked API URL/token in the binary)
- File open flows use authenticated Nextcloud links / deeplinks (public auto-shares are server-side legacy)
- Requires a multi-user KB App API (per-user vault + App Password). Older shared-token backends are not supported.

### Fixed

- Reload chats / Overview / Actions immediately when switching saved accounts (live Bearer + UI reset)

### Added

- Multi-user KB App: JWT login/register, Keychain session, refresh on 401
- Switch between saved accounts with per-account offline cache (until full logout)
- Board presets catalog install into Overview / Actions
- Nextcloud-style server-first login; pick or create `kb_folder`
- Push registration after login; per-user device tokens
- TestFlight “What to Test” notes from CHANGELOG via prepare_release

### Changed

- Account-centric Settings (no baked API URL/token in the binary)
- File open flows use authenticated Nextcloud links / deeplinks (public auto-shares are server-side legacy)

### Notes

- Requires a multi-user KB App API (per-user vault + App Password). Older shared-token backends are not supported.

## [1.0.114] - 2026-10-26

### Added

- Multi-account switch with per-user cache and board presets

## [1.0.113] - 2026-10-25

### Changed

- Release packaging / TestFlight upload.

## [1.0.112] - 2026-10-25

### Changed

- Release packaging / TestFlight upload.

## [1.0.111] - 2026-10-25

### Changed

- Align API error description tests with localized copy
- Raise unit coverage above CI 35% gate

## [1.0.110] - 2026-10-25

### Added

- Drill-down kb_folder picker without blue list rows

## [1.0.109] - 2026-10-25

### Added

- Pick or create Nextcloud kb_folder

## [1.0.108] - 2026-10-25

### Changed

- Kb_folder and has_nc_app_password on /auth/me

## [1.0.107] - 2026-10-25

### Changed

- Release packaging / TestFlight upload.

## [1.0.106] - 2026-10-25

### Fixed

- Keyboard dismiss, Actions empty state, friendlier stubs

## [1.0.105] - 2026-10-25

### Fixed

- Prefer runtime URL/token over baked Info.plist
- Drop baked secrets; generate passwords on register

## [1.0.104] - 2026-10-25

### Added

- Nextcloud-style server-first login and scrub personal URLs

### Fixed

- Align AuthLoginUITests with server-first onboarding

## [1.0.103] - 2026-10-24

### Added

- Login/register with Keychain session and 401 refresh
- Push after login and per-user offline cache

### Changed

- Raise coverage above CI gate for JWT auth paths

## [1.0.102] - 2026-10-24

### Changed

- Add multi-user auth task backlog for KB App

## [1.0.101] - 2026-10-24

### Fixed

- Prefer NC open-file deeplink with /f/{id} link param

## [1.0.100] - 2026-10-23

### Changed

- Open changed files in Safari by default (Nextcloud deeplink often only foregrounds the app during sync)

### Fixed

- Open changed files in Safari by default

### Fixed

- Nextcloud open links use `index.php/f/{id}` and iOS `open-file?link=…/f/{id}` (path-only deeplinks are ignored by current NC iOS)

## [1.0.99] - 2026-10-23

### Added

- Open changed files via Nextcloud deeplink or auth web

### Changed

- Changed files in chat open Nextcloud/Safari directly (no public share); Diff + Revert live under the chat overflow menu for the current session

## [1.0.98] - 2026-10-22

### Changed

- Include Unit and UI blocks in Telegram test notify

## [1.0.97] - 2026-10-22

### Changed

- Add stub-backed UI smoke tests and CI lane
- UI coverage for Overview boards and Actions jobs

## [1.0.96] - 2026-10-19

### Added

- List_row swipe_actions for history delete

### Changed

- `list_row.swipe_actions` — trailing swipe + long-press menu (remote_ui history delete)
- Remote UI replaces same-path screen on refresh (history delete/clear does not stack)

### Added

- `list_row.swipe_actions` — trailing swipe + long-press menu (remote_ui history delete)

### Fixed

- Remote UI replaces same-path screen on refresh (history delete/clear does not stack)

## [1.0.95] - 2026-10-19

### Fixed

- Preserve lyric newlines in Share markdown preview

## [1.0.94] - 2026-10-19

### Added

- Lyrics Actions tiles, share markdown, keep search draft

## [1.0.93] - 2026-10-19

### Added

- List_row Structured UI + share conversation suggestions

### Fixed

- Compile ShareConversationIntentDonator without IntentsUI

## [1.0.92] - 2026-10-18

### Added

- Open interactive remote_ui from Share via deep link

## [1.0.91] - 2026-10-18

### Fixed

- Proxy remote_ui absolute URLs via /api/remote-ui?url=

## [1.0.90] - 2026-10-18

### Added

- Remote_ui AppAction and Share destinations

### Changed

- Generic `remote_ui` AppAction (fetch Structured UI by URL, Actions sheet stack)
- Share Extension destinations from Actions presets (`share: true` on `remote_ui`)

### Added

- Generic `remote_ui` AppAction (fetch Structured UI by URL, Actions sheet stack)
- Share Extension destinations from Actions presets (`share: true` on `remote_ui`)
- Share → «Открыть в приложении» deep link (`knowledgebase://remote-ui?url=…`) for interactive lyrics UI

## [1.0.89] - 2026-10-14

### Added

- Actions presets section + compose_camera for photo→nutrition

## [1.0.88] - 2026-10-14

### Changed

- Mark Actions smoke presets via quick_actions done

## [1.0.87] - 2026-10-14

### Added

- Actions tab with active jobs document

### Fixed

- Expect Overview to hide jobs boards in BoardsViewModelTests

## [1.0.86] - 2026-10-13

### Changed

- Release packaging / TestFlight upload.

## [1.0.85] - 2026-10-13

### Added

- Share chat via public read-only URL

## [1.0.84] - 2026-10-13

### Added

- Keep unsaved local drafts in the session list

## [1.0.83] - 2026-10-13

### Fixed

- Keep draft media files through lazy-session promote

## [1.0.82] - 2026-10-13

### Added

- Lazy new chat — create session only on first send
- Chat overflow menu for rename, KB mode, Structured UI

### Changed

- Mark chat overflow menu task as code done

## [1.0.81] - 2026-10-01

### Added

- Archive sessions and open archive list

## [1.0.80] - 2026-09-30

### Changed

- Release packaging / TestFlight upload.

## [1.0.79] - 2026-09-30

### Fixed

- Daily chart density with linear marks and month zoom

## [1.0.78] - 2026-09-29

### Fixed

- Space chart preview dates and improve detail zoom

## [1.0.77] - 2026-09-29

### Added

- Unified AppAction routing for boards and chart detail

## [1.0.76] - 2026-09-29

### Fixed

- Stretch Structured UI buttons to full width
- Compact voice lock controls and clear chat pushes on open

## [1.0.75] - 2026-09-29

### Added

- Structured UI timer node for live job elapsed time

## [1.0.74] - 2026-09-28

### Added

- Archive and restore Overview boards

## [1.0.73] - 2026-09-28

### Added

- Native drag-reorder for Overview boards

## [1.0.72] - 2026-09-27

### Added

- Board charts and cancel query jobs

## [1.0.71] - 2026-09-27

### Fixed

- Localize ISO dates in board tables

## [1.0.70] - 2026-09-26

### Fixed

- Pin calendar month on first date tap

## [1.0.69] - 2026-09-26

### Fixed

- Keep range selection and TabView month paging

## [1.0.68] - 2026-09-26

### Fixed

- Fitted range sheet, empty all-time draft, polish calendar

## [1.0.67] - 2026-09-26

### Fixed

- Range calendar layout, weekdays, swipe months

## [1.0.66] - 2026-09-26

### Fixed

- Proper board date-range calendar UX

## [1.0.65] - 2026-09-25

### Added

- Board period_ui with month wheels and range calendar

### Changed

- Board period UI modes (`none` / `month` / `range`) driven by `period_ui`
- Calendar multi-day range filter (`from` / `to`) for Overview boards
- Month picker uses year/month wheels only (no day drum)

### Fixed

- Qualify BoardPeriodSelection.isoDay in hash

### Added

- Board period UI modes (`none` / `month` / `range`) driven by `period_ui`
- Calendar multi-day range filter (`from` / `to`) for Overview boards

### Changed

- Month picker uses year/month wheels only (no day drum)
- Range period picker: tap start/end with filled highlight and month chevrons
- Range picker: swipe months, fix weekday headers, keep chevrons off nav buttons
- Fitted range sheet height; empty draft from «all time»; clean range fill; formatted rendered_at; quick months in range menu
- Localize ISO dates in Structured UI board tables

## [1.0.64] - 2026-09-25

### Fixed

- Clearer board period control and locale
- Use .date components for board month picker

## [1.0.63] - 2026-09-24

### Added

- Board period control and Overview settings toggle

### Fixed

- Update FailingBoardsClient for period API

## [1.0.62] - 2026-09-24

### Changed

- Overview boards: metric KPIs wrap in a 2-column grid; tables skip sideways scroll unless wide or `scroll_horizontal` is set.

### Fixed

- Boards metric grid and constrained table scroll

### Changed

- Overview boards: metric KPIs wrap in a 2-column grid; tables skip sideways scroll unless wide or `scroll_horizontal` is set.

## [1.0.61] - 2026-09-23

### Added

- Overview tab with Boards list and Structured UI detail

### Changed

- Overview tab (Boards): list + detail screens driven by `/api/boards`, with demo fallback when the API is not deployed yet; Structured UI `metric` and `table` nodes.

## [1.0.60] - 2026-09-12

### Fixed

- Keep draft until compose ack, fix optimistic merge

## [1.0.59] - 2026-09-12

### Changed

- Task for send outbox and optimistic merge data loss

## [1.0.58] - 2026-09-09

### Changed

- Stabilize paste image unit test against CI timing flakes.

### Fixed

- Fix stuck Import sheet and screenshot drop failures.

## [1.0.57] - 2026-09-09

### Changed

- Focused composer drop: ignore duplicate UIDrop + SwiftUI handlers so a failed second load no longer shows a false paste error; prefer `UIImage` load for in-app screenshot thumbnails.

### Fixed

- Fix false paste error on focused screenshot drop.

### Fixed

- Screenshot drag-drop: use `UIDropSession.loadObjects(UIImage)` instead of `loadDataRepresentation`, which showed a stuck system “Import 1 object” sheet and often ended in paste_image_failed.
- Drop load timeouts + pasteboard fallback when the drop provider returns nothing.

## [1.0.56] - 2026-09-09

### Changed

- Handle image drops while the composer text field is focused.

## [1.0.55] - 2026-09-09

### Changed

- Empty composer with attachments stays one line tall (no forced 3-line text field).

## [1.0.54] - 2026-09-09

### Changed

- Keep empty composer compact when attachments are present.

### Fixed

- Empty composer with attachments stays one line tall (no forced 3-line text field).
- Drag-drop of screenshots into a focused composer text field (UITextView was swallowing the drop).
- Paste: if clipboard claims an image but bytes are missing, fall back to pasting text instead of a false error when possible.

## [1.0.53] - 2026-09-09

### Changed

- Recording overlay: hide the redundant large mic icon; keep rounded card padding.
- Dismiss composer keyboard/focus as soon as hold-to-record starts.
- Dismiss keyboard on record start and drop overlay mic icon.

## [1.0.52] - 2026-09-09

### Changed

- Composer TextView no longer interactively dismisses the keyboard while scrolling (only the chat list does).
- Cap composer text height at ~4 lines so long drafts scroll inside a smaller field.
- Stop composer scroll from moving the keyboard; cap field at 4 lines.

### Fixed

- Composer TextView no longer interactively dismisses the keyboard while scrolling (only the chat list does).
- Cap composer text height at ~4 lines so long drafts scroll inside a smaller field.

## [1.0.51] - 2026-09-09

### Fixed

- Fix composer overflow by owning height in SwiftUI.

## [1.0.50] - 2026-09-09

### Changed

- Composer: 3-line minimum height when image/file attachments are present; empty field stays one line.
- Last composer line no longer clips under the text-view edge after bounce.
- Retry clipboard image load once when the first paste tick returns no providers; log paste attempts under Chat tag.

### Fixed

- Fix composer 3-line min with attachments and last-line clip.

### Fixed

- Composer height is driven by SwiftUI again (empty = 1 line, with images = 3…8) so text cannot paint over + / mic / send.
- Fresher screenshot paste: multi-step clipboard retry, `loadDataRepresentation`, pasteboard type bytes, and an error if paste still fails.

## [1.0.49] - 2026-09-09

### Fixed

- Fix pasted screenshot chips and composer text overflow.

## [1.0.48] - 2026-09-07

### Changed

- Chat composer text field stays compact when empty (no full-height UITextView stretch).
- Keep composer text field compact when empty.

### Fixed

- Paste/drop of iOS screenshots (HEIC / fake `57_PM` extension) as image chips, not opaque files.
- Composer text no longer paints over attachments and + / mic / send when transcription is long.
- Chat composer text field stays compact when empty (no full-height UITextView stretch).

## [1.0.47] - 2026-09-06

### Changed

- Chat composer: paste and drag-and-drop images as attachment chips (clipboard / drop).
- Add paste and drop of images into the chat composer.
- Raise clipboard paste coverage above the CI gate.

## [1.0.46] - 2026-09-03

### Changed

- Stop eternal chat “processing” when the last user message never got an assistant reply (give up after poll / ignore stale orphans).
- Stop eternal chat processing on orphan user messages.

## [1.0.45] - 2026-09-02

### Changed

- Debug → Logs → Files lists Share Extension App Group logs in a separate section from main-app logs.

## [1.0.44] - 2026-09-02

### Changed

- Release packaging / TestFlight upload.


## [1.0.43] - 2026-09-02

### Changed

- Share Send merges drafts, logs locally, and exits after accept.

## [1.0.42] - 2026-09-02

### Changed

- Gallery picker and Share Extension accept videos (not only photos/files).
- Share Extension: session rows match main list styling, New Session in the sessions section, sticky draft/send bar.
- Polish Share Extension UX and allow gallery videos.

### Fixed

- Fix CHANGELOG sections after Share UX rebase.

### Added

- Gallery picker and Share Extension accept videos (not only photos/files).
- Share Extension writes its own App Group log file (`KBShareLogs/share-extension.log`).

### Changed

- Share Extension: session rows match main list styling, New Session in the sessions section, sticky draft/send bar.
- Share Send merges the current payload with the existing session draft, then clears the draft after accept.
- Share Send dismisses after the compose request is accepted (does not wait for assistant SSE).

## [1.0.41] - 2026-09-02

### Changed

- Share Extension: share text/URLs/images/files into a chat draft or send immediately.

## [1.0.40] - 2026-09-02

### Changed

- Add Share Extension to compose into chat drafts or send.

## [1.0.39] - 2026-09-02

### Changed

- Make HTTP body log truncation configurable in Debug log settings.

## [1.0.38] - 2026-09-02

### Changed

- Show Health sync alerts, truncate huge debug logs, and note foreground limits.

## [1.0.37] - 2026-09-02

### Changed

- Export Activity ring goals from HKActivitySummary in daily JSON.

## [1.0.36] - 2026-09-02

### Changed

- Restore LazyVStack for chat message list

## [1.0.35] - 2026-09-01

### Fixed

- Treat HealthKit empty days as zero, restore file chip remove

## [1.0.34] - 2026-09-01

### Fixed

- Health sync resilience, composer chips, chat open UX

## [1.0.33] - 2026-09-01

### Fixed

- Health sync checkpoints, chat nav, table inline markdown

## [1.0.32] - 2026-09-01

### Fixed

- Stream health history sync, chat open UX, composer height

## [1.0.31] - 2026-09-01

### Fixed

- Composer height with attachments, L10n sync progress, chat open perf

## [1.0.30] - 2026-09-01

### Fixed

- Chat rendering, composer layout, and health sync progress
- Match archive progress callback signature for CI build

## [1.0.29] - 2026-09-01

### Fixed

- Table row height, composer text field, restore 72% columns

## [1.0.28] - 2026-09-01

### Added

- Expand Health export and fix chat composer rendering

## [1.0.27] - 2026-09-01

### Added

- Split Health sync UX, ZIP export, and attachment limit 10

## [1.0.26] - 2026-09-01

### Fixed

- Preserve HealthKit entitlements through XcodeGen in CI

## [1.0.25] - 2026-09-01

### Fixed

- Handle missing HealthKit authorization before sync

## [1.0.24] - 2026-09-01

### Added

- Embed HealthKit sync via KB App API

### Changed

- Expand Health module coverage above CI threshold

### Fixed

- Add BGTaskSchedulerPermittedIdentifiers for Health background modes

## [1.0.23] - 2026-08-31

### Fixed

- Fix Debug locale and smooth tab-bar hide on push.

## [1.0.22] - 2026-08-31

### Changed

- Smooth tab bar push, modal debug session, and cache previews.
- Clarify Debug menu hint for modal presentation.

### Fixed

- Fix cache preview test for UTType jpeg extension.

## [1.0.21] - 2026-08-31

### Changed

- Improve navigation chrome, cache browser, and media UX.

### Fixed

- Fix cache age helper and run XcodeGen automatically in CI.

## [1.0.20] - 2026-08-29

### Added

- Highlight submitted Structured UI values in history

## [1.0.19] - 2026-08-29

### Fixed

- Clearer Structured UI media errors and path fallback
- Restore missingLoader for API paths without attachment loader

## [1.0.18] - 2026-08-28

### Changed

- Update Structured UI task statuses after P2/P3 ship

### Fixed

- Improve Structured UI markdown, stepper, and progress UX

## [1.0.17] - 2026-08-28

### Added

- Structured UI P3 blocks and multiline buttons

### Fixed

- Resolve P3 test compile errors

## [1.0.16] - 2026-08-28

### Added

- Zoomable fullscreen images and SUI media polish
- Add Structured UI P2 blocks

### Changed

- Add Structured UI media coverage tests

### Fixed

- Stabilize Structured UI media coverage tests

## [1.0.15] - 2026-08-28

### Changed

- Add Structured UI fullscreen and media polish tasks

## [1.0.14] - 2026-08-28

### Fixed

- Load public Structured UI media without KB API auth

## [1.0.13] - 2026-08-27

### Added

- Structured UI image, link, file, and divider nodes

## [1.0.12] - 2026-08-27

### Fixed

- Keep Interactive UI toolbar icon visible when Off

## [1.0.11] - 2026-08-27

### Added

- Interactive UI preference toggle and read-only history

## [1.0.10] - 2026-08-27

### Changed

- Release packaging / TestFlight upload.

## [1.0.9] - 2026-08-27

### Fixed

- Keep Structured UI waiting cue only in chat pending bubble

## [1.0.8] - 2026-08-27

### Added

- Structured UI MVP — models, panel, ui-events client
- Structured UI forms with deferred submit

### Changed

- Structured UI contract, OpenAPI, and i18n strings
- Document structured UI agent mode env flags
- Include Structured UI sources in XcodeGen after main rebase
- Mark Structured UI XCTest acceptance done after rebase

### Fixed

- Structured UI waiting progress and toolbar icon

## [1.0.7] - 2026-08-27

### Fixed

- Hide chat tab bar and expand RU/EN localization

## [1.0.6] - 2026-08-27

### Fixed

- Keep shake-to-send toggle only in log settings

## [1.0.5] - 2026-08-27

### Added

- Tab shell with Chats and Settings, remove list mic bar

## [1.0.4] - 2026-08-27

### Added

- Shake-to-send debug logs and log-session API header

### Fixed

- Include debug quick-actions sources in XcodeGen project
- MainActor log toggle, MainView type-check, isolate voice tests

## [1.0.3] - 2026-08-27

### Fixed

- Restore idle timer immediately on voice Send

## [1.0.2] - 2026-08-27

### Added

- Keep screen awake during voice recording

## [1.0.1] - 2026-08-27

### Added

- Automatic SemVer patch releases on each successful main→TestFlight deploy (commit message → changelog, no PR required).
- Settings → About with copyable `version (build)` for support.
- Deploy pipeline: `prepare_release.py`, post-upload release commit, and `ios/v*` git tag.

### Changed

- Marketing version synced from root `VERSION` file across app, widget, and watch targets.
- Info.plist version fields use `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)` instead of hard-coded literals.

## [1.0.0] - 2026-08-26

Baseline SemVer for TestFlight builds that previously shipped as marketing `1.0` with only a rising build number.

### Added

- Client version/build/OS headers on every KB App API request (`X-KB-App-*`).
- SemVer source of truth (`VERSION`), changelog, and release process docs.

### Fixed

- Resume in-flight assistant reply after background / leaving chat (no false “connection lost”).
- Hard send failures: Retry bar instead of restoring the draft into the composer.
- Message copy sheet uses a plain text view so partial selection pastes as text.

[Unreleased]: https://github.com/DanilKorotaev/knowledge-base-app-ios/compare/ios/v2.0.38...HEAD
[2.0.38]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.38
[2.0.37]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.37
[2.0.36]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.36
[2.0.35]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.35
[2.0.34]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.34
[2.0.33]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.33
[2.0.32]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.32
[2.0.31]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.31
[2.0.30]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.30
[2.0.29]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.29
[2.0.28]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.28
[2.0.27]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.27
[2.0.26]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.26
[2.0.25]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.25
[2.0.24]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.24
[2.0.23]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.23
[2.0.22]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.22
[2.0.21]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.21
[2.0.20]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.20
[2.0.19]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.19
[2.0.18]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.18
[2.0.17]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.17
[2.0.16]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.16
[2.0.15]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.15
[2.0.14]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.14
[2.0.13]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.13
[2.0.12]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.12
[2.0.11]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.11
[2.0.10]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.10
[2.0.9]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.9
[2.0.8]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.8
[2.0.7]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.7
[2.0.6]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.6
[2.0.5]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.5
[2.0.4]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.4
[2.0.3]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.3
[2.0.2]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.2
[2.0.1]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.1
[2.0.0]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v2.0.0
[1.0.114]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.114
[1.0.113]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.113
[1.0.112]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.112
[1.0.111]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.111
[1.0.110]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.110
[1.0.109]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.109
[1.0.108]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.108
[1.0.107]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.107
[1.0.106]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.106
[1.0.105]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.105
[1.0.104]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.104
[1.0.103]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.103
[1.0.102]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.102
[1.0.101]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.101
[1.0.100]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.100
[1.0.99]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.99
[1.0.98]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.98
[1.0.97]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.97
[1.0.96]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.96
[1.0.95]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.95
[1.0.94]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.94
[1.0.93]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.93
[1.0.92]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.92
[1.0.91]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.91
[1.0.90]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.90
[1.0.89]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.89
[1.0.88]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.88
[1.0.87]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.87
[1.0.86]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.86
[1.0.85]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.85
[1.0.84]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.84
[1.0.83]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.83
[1.0.82]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.82
[1.0.81]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.81
[1.0.80]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.80
[1.0.79]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.79
[1.0.78]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.78
[1.0.77]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.77
[1.0.76]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.76
[1.0.75]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.75
[1.0.74]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.74
[1.0.73]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.73
[1.0.72]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.72
[1.0.71]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.71
[1.0.70]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.70
[1.0.69]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.69
[1.0.68]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.68
[1.0.67]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.67
[1.0.66]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.66
[1.0.65]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.65
[1.0.64]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.64
[1.0.63]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.63
[1.0.62]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.62
[1.0.61]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.61
[1.0.60]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.60
[1.0.59]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.59
[1.0.58]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.58
[1.0.57]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.57
[1.0.56]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.56
[1.0.55]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.55
[1.0.54]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.54
[1.0.53]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.53
[1.0.52]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.52
[1.0.51]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.51
[1.0.50]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.50
[1.0.49]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.49
[1.0.48]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.48
[1.0.47]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.47
[1.0.46]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.46
[1.0.45]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.45
[1.0.44]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.44
[1.0.43]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.43
[1.0.42]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.42
[1.0.41]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.41
[1.0.40]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.40
[1.0.39]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.39
[1.0.38]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.38
[1.0.37]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.37
[1.0.36]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.36
[1.0.35]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.35
[1.0.34]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.34
[1.0.33]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.33
[1.0.32]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.32
[1.0.31]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.31
[1.0.30]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.30
[1.0.29]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.29
[1.0.28]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.28
[1.0.27]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.27
[1.0.26]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.26
[1.0.25]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.25
[1.0.24]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.24
[1.0.23]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.23
[1.0.22]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.22
[1.0.21]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.21
[1.0.20]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.20
[1.0.19]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.19
[1.0.18]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.18
[1.0.17]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.17
[1.0.16]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.16
[1.0.15]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.15
[1.0.14]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.14
[1.0.13]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.13
[1.0.12]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.12
[1.0.11]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.11
[1.0.10]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.10
[1.0.9]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.9
[1.0.8]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.8
[1.0.7]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.7
[1.0.6]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.6
[1.0.5]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.5
[1.0.4]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.4
[1.0.3]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.3
[1.0.2]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.2
[1.0.1]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.1
[1.0.0]: https://github.com/DanilKorotaev/knowledge-base-app-ios/releases/tag/ios/v1.0.0
