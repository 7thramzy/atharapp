# UI impact implementation plan — Athaar

This plan adopts the static UI impact review supplied for the Athaar app while preserving the current product architecture and feature set.

## Guardrails

- Keep ordinary user data local/offline; do not introduce user accounts or cloud sync.
- Preserve the admin-only Firebase Cloud Messaging broadcast capability and its admin console.
- Keep the Hafs Mushaf as the reference reading experience and the local Quran text reader as its accessible companion.
- Do not treat a static code review as visual or usability validation. Device and emulator checks remain required.
- No merge to `main` is authorized by this plan.

## Implementation order

### P1 — unblock tasks and protect trust

- [x] Add a home-screen continuation action using the locally saved Quran reading position and preserve the saved reading mode.
- [x] Connect the selected memorization ayah range to an immediate local reading/practice action while retaining the session-recording action.
- [x] Replace raw Quran/memorization loading exceptions in the touched flows with user-facing recovery messages.
- [x] Add a retry action to the Quran index load-failure state.
- [ ] Audit remaining loading, empty, and error states across adhkar, personal impact, reminders, notifications, sharing, and audio.
- [ ] Clear stale translation and Tasmi results whenever the selected source/range changes; add race-condition regression tests.

### P2 — navigation and discoverability

- [ ] Add a searchable surah/ayah index to the Hafs Mushaf without changing its page rendering or saved-position behavior.
- [ ] Explain word/ayah gestures with a dismissible first-use hint.
- [x] Distinguish “search not started” from “no results” in the Quran search; clear results on an empty query and ignore stale asynchronous responses.
- [ ] Add explicit first-use guidance to the personal impact screen.

### P2 — consistency and safe actions

- [ ] Complete Arabic/English localization for all primary navigation, error, helper, and share strings.
- [ ] Add recording duration and a safe delete confirmation/undo.
- [ ] Clarify backup integrity checks: SHA-256 is not encryption; JSON backups may contain personal data.
- [ ] Group settings into customization, reminders, data/privacy, and about.

### P3 — performance and accessibility

- [ ] Replace eager long-verse lists with lazy builders where appropriate.
- [ ] Validate RTL/LTR, text scaling, contrast, focus, and screen-reader labels.
- [ ] Test small, medium, and large phones plus tablets where supported.

## Verification gates

For each implementation batch:
1. Run Dart formatting and static analysis.
2. Run targeted widget/unit tests, including loading, empty, failure, and retry paths.
3. Run the full Flutter test suite and platform build matrix.
4. Manually verify Arabic and English on Android and iOS devices/emulators.
5. Do not mark a UX item complete solely because it compiles; confirm the interaction and recovery path.

## Current branch status

Implemented items above are on `feat/offline-only-android-ios-launch` and remain part of draft PR #93. This plan does not authorize merging the PR or changing `main`.
