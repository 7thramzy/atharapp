# PR #102 — Unified memorization, mistakes, and spaced review

## Implementation contract

- Drift schema v4 → v5.
- Add exactly three tables: recitation_sessions, recitation_mistakes, review_schedule.
- No daily-goal tables. Read the configured goal from existing settings and derive the daily summary from existing activity/reading/adhkar/memorization data plus recitation sessions.
- Keep event semantics canonical: `recitation_sessions` is the single session record. Emit exactly one `activity_events` ledger entry for points/impact, but never create a second `memorization_sessions` row for the same Tasmi session; daily recitation counts read `recitation_sessions`, not both ledgers.
- Migration tests must seed and verify existing user data across every pre-v5 table touched by the migration.

## Tasmi completion

- Live stop produces a reviewable candidate list.
- A candidate becomes a mistake only after explicit user confirmation; excluded candidates are never persisted as mistakes.
- User rating (forgot / hard / good / easy) drives SM-2 scheduling. ASR confidence or alignment alone never determines mastery.
- Persist the session, confirmed mistakes, and review schedule in one transaction where possible.
- /downloads remains the sole owner of model download/install/delete state for Abdou/quran-asr-small. Tasmi links to that state rather than owning a second download flow.

## Memorization and home

- Memorization hub order: due reviews, surah progress map backed by memorization_progress, confirmed mistake history embedded in the same screen.
- Surah rows reveal an ayah grid on demand; do not render all ayahs at once.
- Home: Continue Reading → compact “يومك في أثَر” → reduced core shortcuts. Merge memorization and Tasmi into one destination; remove duplicate all-tools card; move long-term impact to More and reminders into Notifications.
- Mushaf: compact contextual ayah actions, clickable page indicator, and secondary note/share actions.
- Unify semantic colors: green stable, blue active, amber review/unstable, grey neutral, red only user-confirmed error.
- Reduce oversized introductory copy/headers in Adhkar and Downloads.

## Non-negotiable invariants

- Android and iOS together.
- Offline-first local user data; no ordinary user accounts or login.
- Keep Firebase Cloud Messaging and the admin notification panel.
- Keep the pinned Abdou/quran-asr-small model and Sherpa-ONNX runtime.
- No new daily-goal tables or duplicate activity counters.

## Required validation

- Inspect the complete diff and imports, including material_ui compatibility.
- Run dart format, flutter analyze --fatal-infos, database migration tests, navigation tests, widget tests, and Android + iOS builds.
- Do not mark ready or merge until CI passes on the exact PR head.
