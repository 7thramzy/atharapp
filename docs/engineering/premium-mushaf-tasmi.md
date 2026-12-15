# Premium Mushaf and Tasmi implementation

## Phase boundaries

1. **Mushaf UI** — `HafsMushafScreen` renders each logical Tanzil page as a connected Uthmani text flow with inline ornamental Arabic-Indic ayah markers. A bounded 12-page LRU cache stores tokenized page layouts. The downloaded-text Reading Mode remains a separate option and both modes persist the same surah/ayah reading position.
2. **Tasmi engine and quiz** — `tasmi_session_machine.dart` and `tasmi_quiz.dart` contain Flutter-independent session and verse-completion rules. `TasmiMatcher` and `TasmiLiveAlignment` remain the text diff/alignment layer. The screen owns microphone orchestration and presentation only. Backgrounding cancels PCM capture, stops the Sherpa worker, clears rolling audio, and deletes an interrupted temporary recording.
3. **Session report** — the screen presents the text-alignment percentage, word categories, duration, and tap-to-inspect differences. Candidate errors are saved only after user confirmation through the existing local store.

## Integrity and privacy

- Canonical Tanzil Uthmani text, tashkeel, ayah numbering, and the 604 logical page map are unchanged.
- No database migration is required by this implementation; existing local recitation-review and confirmed-mistake persistence are reused.
- Recognition runs on-device after the model has been prepared. The app does not upload recitation audio.
- Similarity is a text-alignment estimate, not a Tajweed, makharij, or harakah grade. Harakah observations require user review.

## Manual Android QA checklist

- [ ] Open Quran from a clean install; verify the connected Mushaf is the default.
- [ ] Check Al-Fatihah, Al-Baqarah opening, At-Tawbah, and a later surah: basmala placement, verse markers, Uthmani glyphs, and page boundaries.
- [ ] Swipe RTL through pages, jump to a page, select a word/ayah, bookmark it, and open the study/tasmi actions.
- [ ] Switch to Reading Mode and back; confirm the same surah and ayah are restored without a reset to the beginning.
- [ ] Repeat reader checks at large text scale and in light/dark themes; inspect scrolling, clipping, and touch targets.
- [ ] Prepare the local ASR model once, then enable airplane mode and verify recognition still works.
- [ ] Start live tasmi; verify the waveform and elapsed timer respond, recognized words reveal progressively, and hidden words remain masked.
- [ ] Use first-letter hint and manual reveal; verify the word counter and visual feedback.
- [ ] Switch to another app while recording; verify microphone capture stops, the Sherpa worker is released, and the interrupted temporary file is removed.
- [ ] Reopen the app and start a fresh session; confirm there is no stale recording or stuck busy state.
- [ ] Try the verse-completion quiz with typed input and on-device voice input; verify the privacy disclosure and answer feedback.
- [ ] Finish a session; inspect matched/substituted/missing/extra words, duration, and distinct ayahs requiring review.
- [ ] Tap several highlighted words; confirm expected/recognized text and the text-only assessment disclaimer.
- [ ] Confirm an error candidate and verify it appears in local review history; leave another unconfirmed and verify it is not saved.
- [ ] Force-close and reopen; verify reading position and confirmed review history persist.
- [ ] Repeat on iOS before release. CI simulator builds do not replace physical-device audio QA.

## Automated validation

Run `flutter analyze --fatal-infos`, all existing unit/widget/migration tests, the new tasmi state-machine and quiz tests, Android debug and ARM64 test-release builds, iOS simulator build, and the remaining configured platform builds. Record the final APK SHA-256 and attach CI evidence before marking the PR ready.
