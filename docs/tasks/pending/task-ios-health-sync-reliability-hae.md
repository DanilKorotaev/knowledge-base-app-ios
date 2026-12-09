# Health sync reliability + HAE-inspired redesign

**Status:** in progress (reliability first)  
**Inspiration:** [Health Auto Export](https://apps.apple.com/ru/app/health-auto-export-json-csv/id1115567069) / [Automations docs](https://help.healthyapps.dev/en/health-auto-export/automations/)  
**Related:** [task-ios-redesign-actions-health.md](task-ios-redesign-actions-health.md), vault `Документация/Задачи/task-healthkit-background-sync-kb-app.md`

## Reality check (2026-12-09)

Vault `HealthData/`:

| Stream | Last file | Gap to today |
|--------|-----------|--------------|
| daily | 2026-11-09 | ~30 days |
| workouts | 2026-11-02 | ~37 days |

Root causes in KB App:

1. **`syncRecent` only wrote today** → missed days never catch up unless manual history.
2. **BGTask IDs in Info.plist but no registrar/scheduler.**
3. **No `UIBackgroundModes: healthkit`** (needed for HK background delivery).
4. Toggle «Enable Health tab» did not start observers / refresh.

Apple/HAE constraint (keep honest in UI): HealthKit reads need an **unlocked** phone; iOS does not guarantee BG cadence.

## What we take from HAE (not a clone)

| HAE | KB App target |
|-----|----------------|
| Automation Enabled + Sync Frequency | Health tab on = auto sync when iOS allows |
| Since Last Sync / Default (yesterday+today) | `syncRecent` catch-up from `last_daily_export_date` → today (cap 45d) |
| Activity Logs | stale banner + existing sync stage footers; richer log later |
| REST API destination | already: KB App API → vault |
| Metric picker | later; fixed HealthKit set is OK for v1 |
| Reminders / Shortcuts | optional later |

## Done in code (this pass)

- [x] `syncRecent` daily catch-up (+ unit tests)
- [x] `HealthBackgroundSyncCoordinator` (BGAppRefresh + BGProcessing)
- [x] `HealthKitBackgroundObserverRegistrar` (workouts + steps)
- [x] HealthKit background delivery via entitlement + HKObserver (not UIBackgroundModes `healthkit` — ASC rejects it)
- [x] Wire launch / become-active / settings toggle
- [x] Stale banner on Health tab when last daily &lt; yesterday

## Next (redesign)

Figma frames `Health` / `Health — Access` still drive visual restyle ([epic §9](task-epic-ios-redesign.md)). After reliability lands on TestFlight:

1. Status card: last daily, last workout, last run, BG last attempt.
2. Settings: clear «auto sync» copy (not only «show tab»).
3. Optional: activity log list (last N runs).
4. Manual Upload range remains (already: Daily history).

## Device verification

1. Settings → enable Health tab; Allow Health access.
2. Health → Sync recent once (should fill Nov 10 → today up to 45d; longer → History).
3. Leave app, unlock phone later → check new `HealthData/daily` / workouts.
4. Confirm stale banner clears after successful catch-up.
