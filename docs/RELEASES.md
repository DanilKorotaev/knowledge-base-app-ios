# iOS releases

Mapping of marketing SemVer ↔ TestFlight build ↔ git tag.

Rows are written by `scripts/ci/prepare_release.py` during Deploy TestFlight and finalized (build column) after a successful upload.

| Version | Build (CI) | Git tag | Date | Notes |
|---------|------------|---------|------|-------|
| 2.0.38 | 340 | `ios/v2.0.38` | 2026-12-17 | TestFlight release |
| 2.0.37 | 339 | `ios/v2.0.37` | 2026-12-17 | Use Homebrew Ruby on self-hosted Mac mini runner |
| 2.0.36 | 335 | `ios/v2.0.36` | 2026-12-16 | Cover Yandex Disk settings so CI stays above 35% |
| 2.0.35 | 333 | `ios/v2.0.35` | 2026-12-11 | Wrap remaining SwiftLint line_length hits |
| 2.0.34 | 329 | `ios/v2.0.34` | 2026-12-10 | Note SwiftLint follow-up for composer refill task |
| 2.0.33 | 324 | `ios/v2.0.33` | 2026-12-10 | UITest that draft first send stays on chat |
| 2.0.32 | 321 | `ios/v2.0.32` | 2026-12-09 | TestFlight release |
| 2.0.31 | 320 | `ios/v2.0.31` | 2026-12-09 | Drop invalid UIBackgroundModes healthkit for ASC |
| 2.0.30 | 315 | `ios/v2.0.30` | 2026-12-08 | TestFlight release |
| 2.0.29 | 314 | `ios/v2.0.29` | 2026-12-08 | TestFlight release |
| 2.0.28 | 313 | `ios/v2.0.28` | 2026-12-08 | Canonize tap-to-record UX; mark overview done in epic |
| 2.0.27 | 312 | `ios/v2.0.27` | 2026-12-08 | Raise Fastlane showBuildSettings timeout for TestFlight |
| 2.0.26 | 310 | `ios/v2.0.26` | 2026-12-08 | Tap-to-record voice like ChatGPT (confirm → transcribe) |
| 2.0.25 | 309 | `ios/v2.0.25` | 2026-12-07 | Sync polish, live waveform, composer-locked voice |
| 2.0.24 | 307 | `ios/v2.0.24` | 2026-12-07 | Cover sync status banners for coverage gate |
| 2.0.23 | 299 | `ios/v2.0.23` | 2026-12-07 | Clear SwiftLint gate for redesign follow-ups |
| 2.0.22 | 293 | `ios/v2.0.22` | 2026-12-07 | Spell out the redesign tasks, starting with the palette |
| 2.0.21 | 291 | `ios/v2.0.21` | 2026-12-05 | Clone signing certs with a deploy key |
| 2.0.20 | 288 | `ios/v2.0.20` | 2026-11-13 | Bound hung UI smoke tests so Actions cannot stall for hours |
| 2.0.19 | 286 | `ios/v2.0.19` | 2026-11-11 | Wait for the Crashlytics dSYM upload to finish |
| 2.0.18 | 285 | `ios/v2.0.18` | 2026-11-11 | Report crashes and log breadcrumbs through Crashlytics |
| 2.0.17 | 284 | `ios/v2.0.17` | 2026-11-07 | Notifications inbox bell with unread badge |
| 2.0.16 | 283 | `ios/v2.0.16` | 2026-11-06 | SwiftLint whitespace in voice retry tests |
| 2.0.15 | 276 | `ios/v2.0.15` | 2026-11-06 | TestFlight release |
| 2.0.14 | 275 | `ios/v2.0.14` | 2026-11-06 | Fail-fast on SwiftLint and align notify outcomes. |
| 2.0.13 | 273 | `ios/v2.0.13` | 2026-11-06 | Show event time on external ingress bubbles. |
| 2.0.12 | 272 | `ios/v2.0.12` | 2026-11-06 | Fix SwiftLint blank line and report overall CI to ingress. |
| 2.0.11 | 268 | `ios/v2.0.11` | 2026-11-06 | Restore in-flight reply UI from ChatViewModel init. |
| 2.0.10 | 266 | `ios/v2.0.10` | 2026-10-31 | TestFlight release |
| 2.0.9 | 265 | `ios/v2.0.9` | 2026-10-31 | TestFlight release |
| 2.0.8 | 262 | `ios/v2.0.8` | 2026-10-31 | TestFlight release |
| 2.0.7 | 261 | `ios/v2.0.7` | 2026-10-31 | Enable soft line_length (160/200) after clearing errors and long lines. |
| 2.0.6 | 260 | `ios/v2.0.6` | 2026-10-30 | Clear remaining test force_unwrapping and enable in soft CI. |
| 2.0.5 | 259 | `ios/v2.0.5` | 2026-10-30 | TestFlight release |
| 2.0.4 | 257 | `ios/v2.0.4` | 2026-10-30 | TestFlight release |
| 2.0.3 | 254 | `ios/v2.0.3` | 2026-10-30 | TestFlight release |
| 2.0.2 | 253 | `ios/v2.0.2` | 2026-10-30 | Add soft SwiftLint CI gate with strict inventory and cleanup epic. |
| 2.0.1 | 252 | `ios/v2.0.1` | 2026-10-30 | Fix auth logout/session handling and improve login UX for multi-server use. |
| 2.0.0 | 250 | `ios/v2.0.0` | 2026-10-26 | TestFlight release |
| 1.0.114 | 244 | `ios/v1.0.114` | 2026-10-26 | Multi-account switch with per-user cache and board presets |
| 1.0.113 | 243 | `ios/v1.0.113` | 2026-10-25 | TestFlight release |
| 1.0.112 | 242 | `ios/v1.0.112` | 2026-10-25 | TestFlight release |
| 1.0.111 | 241 | `ios/v1.0.111` | 2026-10-25 | Raise unit coverage above CI 35% gate |
| 1.0.110 | 238 | `ios/v1.0.110` | 2026-10-25 | Drill-down kb_folder picker without blue list rows |
| 1.0.109 | 237 | `ios/v1.0.109` | 2026-10-25 | Pick or create Nextcloud kb_folder |
| 1.0.108 | 236 | `ios/v1.0.108` | 2026-10-25 | Kb_folder and has_nc_app_password on /auth/me |
| 1.0.107 | 235 | `ios/v1.0.107` | 2026-10-25 | TestFlight release |
| 1.0.106 | 234 | `ios/v1.0.106` | 2026-10-25 | Keyboard dismiss, Actions empty state, friendlier stubs |
| 1.0.105 | 233 | `ios/v1.0.105` | 2026-10-25 | Drop baked secrets; generate passwords on register |
| 1.0.104 | 231 | `ios/v1.0.104` | 2026-10-25 | Align AuthLoginUITests with server-first onboarding |
| 1.0.103 | 229 | `ios/v1.0.103` | 2026-10-24 | Raise coverage above CI gate for JWT auth paths |
| 1.0.102 | 226 | `ios/v1.0.102` | 2026-10-24 | Add multi-user auth task backlog for KB App |
| 1.0.101 | 225 | `ios/v1.0.101` | 2026-10-24 | Prefer NC open-file deeplink with /f/{id} link param |
| 1.0.100 | 224 | `ios/v1.0.100` | 2026-10-23 | Open changed files in Safari by default |
| 1.0.99 | 223 | `ios/v1.0.99` | 2026-10-23 | Open changed files via Nextcloud deeplink or auth web |
| 1.0.98 | 222 | `ios/v1.0.98` | 2026-10-22 | Include Unit and UI blocks in Telegram test notify |
| 1.0.97 | 221 | `ios/v1.0.97` | 2026-10-22 | UI coverage for Overview boards and Actions jobs |
| 1.0.96 | 220 | `ios/v1.0.96` | 2026-10-19 | List_row swipe_actions for history delete |
| 1.0.95 | 219 | `ios/v1.0.95` | 2026-10-19 | Preserve lyric newlines in Share markdown preview |
| 1.0.94 | 218 | `ios/v1.0.94` | 2026-10-19 | Lyrics Actions tiles, share markdown, keep search draft |
| 1.0.93 | 217 | `ios/v1.0.93` | 2026-10-19 | Compile ShareConversationIntentDonator without IntentsUI |
| 1.0.92 | 215 | `ios/v1.0.92` | 2026-10-18 | Open interactive remote_ui from Share via deep link |
| 1.0.91 | 214 | `ios/v1.0.91` | 2026-10-18 | Proxy remote_ui absolute URLs via /api/remote-ui?url= |
| 1.0.90 | 213 | `ios/v1.0.90` | 2026-10-18 | Remote_ui AppAction and Share destinations |
| 1.0.89 | 212 | `ios/v1.0.89` | 2026-10-14 | Actions presets section + compose_camera for photo→nutrition |
| 1.0.88 | 211 | `ios/v1.0.88` | 2026-10-14 | Mark Actions smoke presets via quick_actions done |
| 1.0.87 | 210 | `ios/v1.0.87` | 2026-10-14 | Expect Overview to hide jobs boards in BoardsViewModelTests |
| 1.0.86 | 208 | `ios/v1.0.86` | 2026-10-13 | TestFlight release |
| 1.0.85 | 207 | `ios/v1.0.85` | 2026-10-13 | Share chat via public read-only URL |
| 1.0.84 | 206 | `ios/v1.0.84` | 2026-10-13 | Keep unsaved local drafts in the session list |
| 1.0.83 | 205 | `ios/v1.0.83` | 2026-10-13 | Keep draft media files through lazy-session promote |
| 1.0.82 | 204 | `ios/v1.0.82` | 2026-10-13 | Mark chat overflow menu task as code done |
| 1.0.81 | 203 | `ios/v1.0.81` | 2026-10-01 | Archive sessions and open archive list |
| 1.0.80 | 202 | `ios/v1.0.80` | 2026-09-30 | TestFlight release |
| 1.0.79 | 201 | `ios/v1.0.79` | 2026-09-30 | Daily chart density with linear marks and month zoom |
| 1.0.78 | 200 | `ios/v1.0.78` | 2026-09-30 | Localize attachment limit alerts and raise video size cap |
| 1.0.77 | 198 | `ios/v1.0.77` | 2026-09-29 | Unified AppAction routing for boards and chart detail |
| 1.0.76 | 197 | `ios/v1.0.76` | 2026-09-29 | Compact voice lock controls and clear chat pushes on open |
| 1.0.75 | 195 | `ios/v1.0.75` | 2026-09-29 | Structured UI timer node for live job elapsed time |
| 1.0.74 | 194 | `ios/v1.0.74` | 2026-09-28 | Archive and restore Overview boards |
| 1.0.73 | 193 | `ios/v1.0.73` | 2026-09-28 | Native drag-reorder for Overview boards |
| 1.0.72 | 192 | `ios/v1.0.72` | 2026-09-27 | Board charts and cancel query jobs |
| 1.0.71 | 191 | `ios/v1.0.71` | 2026-09-27 | Localize ISO dates in board tables |
| 1.0.70 | 190 | `ios/v1.0.70` | 2026-09-26 | Pin calendar month on first date tap |
| 1.0.69 | 189 | `ios/v1.0.69` | 2026-09-26 | Keep range selection and TabView month paging |
| 1.0.68 | 188 | `ios/v1.0.68` | 2026-09-26 | Fitted range sheet, empty all-time draft, polish calendar |
| 1.0.67 | 187 | `ios/v1.0.67` | 2026-09-26 | Range calendar layout, weekdays, swipe months |
| 1.0.66 | 186 | `ios/v1.0.66` | 2026-09-26 | Proper board date-range calendar UX |
| 1.0.65 | 185 | `ios/v1.0.65` | 2026-09-25 | Qualify BoardPeriodSelection.isoDay in hash |
| 1.0.64 | 183 | `ios/v1.0.64` | 2026-09-25 | Use .date components for board month picker |
| 1.0.63 | 181 | `ios/v1.0.63` | 2026-09-24 | Update FailingBoardsClient for period API |
| 1.0.62 | 179 | `ios/v1.0.62` | 2026-09-24 | Boards metric grid and constrained table scroll |
| 1.0.61 | 178 | `ios/v1.0.61` | 2026-09-23 | Overview tab with Boards list and Structured UI detail |
| 1.0.60 | 177 | `ios/v1.0.60` | 2026-09-12 | Keep draft until compose ack, fix optimistic merge |
| 1.0.59 | 176 | `ios/v1.0.59` | 2026-09-12 | Task for send outbox and optimistic merge data loss |
| 1.0.58 | 175 | `ios/v1.0.58` | 2026-09-09 | Stabilize paste image unit test against CI timing flakes. |
| 1.0.57 | 173 | `ios/v1.0.57` | 2026-09-09 | Fix false paste error on focused screenshot drop. |
| 1.0.56 | 172 | `ios/v1.0.56` | 2026-09-09 | Handle image drops while the composer text field is focused. |
| 1.0.55 | 171 | `ios/v1.0.55` | 2026-09-09 | TestFlight release |
| 1.0.54 | 170 | `ios/v1.0.54` | 2026-09-09 | Keep empty composer compact when attachments are present. |
| 1.0.53 | 169 | `ios/v1.0.53` | 2026-09-09 | Dismiss keyboard on record start and drop overlay mic icon. |
| 1.0.52 | 168 | `ios/v1.0.52` | 2026-09-09 | Stop composer scroll from moving the keyboard; cap field at 4 lines. |
| 1.0.51 | 167 | `ios/v1.0.51` | 2026-09-09 | Fix composer overflow by owning height in SwiftUI. |
| 1.0.50 | 166 | `ios/v1.0.50` | 2026-09-09 | Fix composer 3-line min with attachments and last-line clip. |
| 1.0.49 | 165 | `ios/v1.0.49` | 2026-09-09 | Fix pasted screenshot chips and composer text overflow. |
| 1.0.48 | 164 | `ios/v1.0.48` | 2026-09-07 | Keep composer text field compact when empty. |
| 1.0.47 | 163 | `ios/v1.0.47` | 2026-09-06 | Raise clipboard paste coverage above the CI gate. |
| 1.0.46 | 161 | `ios/v1.0.46` | 2026-09-03 | Stop eternal chat processing on orphan user messages. |
| 1.0.45 | 159 | `ios/v1.0.45` | 2026-09-02 | TestFlight release |
| 1.0.44 | 158 | `ios/v1.0.44` | 2026-09-02 | TestFlight release |
| 1.0.43 | 157 | `ios/v1.0.43` | 2026-09-02 | Share Send merges drafts, logs locally, and exits after accept. |
| 1.0.42 | 156 | `ios/v1.0.42` | 2026-09-02 | Fix CHANGELOG sections after Share UX rebase. |
| 1.0.41 | 154 | `ios/v1.0.41` | 2026-09-02 | TestFlight release |
| 1.0.40 | 153 | `ios/v1.0.40` | 2026-09-02 | Add Share Extension to compose into chat drafts or send. |
| 1.0.39 | 152 | `ios/v1.0.39` | 2026-09-02 | Make HTTP body log truncation configurable in Debug log settings. |
| 1.0.38 | 151 | `ios/v1.0.38` | 2026-09-02 | Show Health sync alerts, truncate huge debug logs, and note foreground limits. |
| 1.0.37 | 150 | `ios/v1.0.37` | 2026-09-02 | Export Activity ring goals from HKActivitySummary in daily JSON. |
| 1.0.36 | 149 | `ios/v1.0.36` | 2026-09-02 | Restore LazyVStack for chat message list |
| 1.0.35 | 148 | `ios/v1.0.35` | 2026-09-01 | Treat HealthKit empty days as zero, restore file chip remove |
| 1.0.34 | 147 | `ios/v1.0.34` | 2026-09-01 | Health sync resilience, composer chips, chat open UX |
| 1.0.33 | 146 | `ios/v1.0.33` | 2026-09-01 | Health sync checkpoints, chat nav, table inline markdown |
| 1.0.32 | 145 | `ios/v1.0.32` | 2026-09-01 | Stream health history sync, chat open UX, composer height |
| 1.0.31 | 144 | `ios/v1.0.31` | 2026-09-01 | Composer height with attachments, L10n sync progress, chat open perf |
| 1.0.30 | 143 | `ios/v1.0.30` | 2026-09-01 | Match archive progress callback signature for CI build |
| 1.0.29 | 141 | `ios/v1.0.29` | 2026-09-01 | Table row height, composer text field, restore 72% columns |
| 1.0.28 | 140 | `ios/v1.0.28` | 2026-09-01 | Expand Health export and fix chat composer rendering |
| 1.0.27 | 139 | `ios/v1.0.27` | 2026-09-01 | Split Health sync UX, ZIP export, and attachment limit 10 |
| 1.0.26 | 138 | `ios/v1.0.26` | 2026-09-01 | Preserve HealthKit entitlements through XcodeGen in CI |
| 1.0.25 | 137 | `ios/v1.0.25` | 2026-09-01 | Handle missing HealthKit authorization before sync |
| 1.0.24 | 136 | `ios/v1.0.24` | 2026-09-01 | Expand Health module coverage above CI threshold |
| 1.0.23 | 132 | `ios/v1.0.23` | 2026-08-31 | TestFlight release |
| 1.0.22 | 130 | `ios/v1.0.22` | 2026-08-31 | Fix cache preview test for UTType jpeg extension. |
| 1.0.21 | 128 | `ios/v1.0.21` | 2026-08-31 | Fix cache age helper and run XcodeGen automatically in CI. |
| 1.0.20 | 126 | `ios/v1.0.20` | 2026-08-29 | Highlight submitted Structured UI values in history |
| 1.0.19 | 124 | `ios/v1.0.19` | 2026-08-29 | Restore missingLoader for API paths without attachment loader |
| 1.0.18 | 122 | `ios/v1.0.18` | 2026-08-28 | Improve Structured UI markdown, stepper, and progress UX |
| 1.0.17 | 120 | `ios/v1.0.17` | 2026-08-28 | Resolve P3 test compile errors |
| 1.0.16 | 118 | `ios/v1.0.16` | 2026-08-28 | Stabilize Structured UI media coverage tests |
| 1.0.15 | 114 | `ios/v1.0.15` | 2026-08-28 | Add Structured UI fullscreen and media polish tasks |
| 1.0.14 | 113 | `ios/v1.0.14` | 2026-08-28 | Load public Structured UI media without KB API auth |
| 1.0.13 | 112 | `ios/v1.0.13` | 2026-08-27 | Structured UI image, link, file, and divider nodes |
| 1.0.12 | 111 | `ios/v1.0.12` | 2026-08-27 | Keep Interactive UI toolbar icon visible when Off |
| 1.0.11 | 110 | `ios/v1.0.11` | 2026-08-27 | Interactive UI preference toggle and read-only history |
| 1.0.10 | 109 | `ios/v1.0.10` | 2026-08-27 | TestFlight release |
| 1.0.9 | 108 | `ios/v1.0.9` | 2026-08-27 | Keep Structured UI waiting cue only in chat pending bubble |
| 1.0.8 | 107 | `ios/v1.0.8` | 2026-08-27 | Structured UI forms with deferred submit |
| 1.0.7 | 105 | `ios/v1.0.7` | 2026-08-27 | Hide chat tab bar and expand RU/EN localization |
| 1.0.6 | 104 | `ios/v1.0.6` | 2026-08-27 | Keep shake-to-send toggle only in log settings |
| 1.0.5 | 103 | `ios/v1.0.5` | 2026-08-27 | Tab shell with Chats and Settings, remove list mic bar |
| 1.0.4 | 102 | `ios/v1.0.4` | 2026-08-27 | MainActor log toggle, MainView type-check, isolate voice tests |
| 1.0.3 | 97 | `ios/v1.0.3` | 2026-08-27 | Restore idle timer immediately on voice Send |
| 1.0.2 | 96 | `ios/v1.0.2` | 2026-08-27 | Keep screen awake during voice recording |
| 1.0.1 | 95 | `ios/v1.0.1` | 2026-08-27 | Discard deploy workspace changes before release rebase |
| 1.0.0 | — | `ios/v1.0.0` | 2026-08-26 | SemVer baseline; prior TF builds used marketing `1.0` |
