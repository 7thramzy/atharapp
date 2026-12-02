# Agent handoff — issue 66

## Identity

- Date: 2026-12-02
- Agent role/ID: `@ci-team`
- GitHub issue: Issue #66 (plus conditional CI wiring for Issue #65)
- Branch: `fix/ci/stop-quran-asset-leak`
- Base commit: `57cccd02dab7aba6ee568706f275d04912032541` (`origin/main`)
- Head commit: See branch head / PR commit (created after writing this handoff)
- Reserved paths: `.github/workflows/flutter-ci.yml`, `docs/agents/handoffs/issue-66.md`

## Result

- Status: COMPLETED (implemented on branch and pushed; CI workflow execution on GitHub Actions pending PR/push run)
- Summary:
  - **Issue #66 fix in `finalize-generated-sources` (`.github/workflows/flutter-ci.yml`):**
    - Removed the `Download official Quran source and generated import payload` (`athaar-tanzil-uthmani-v1.1-source`) step and the `acquire-quran-source` dependency entry from `finalize-generated-sources`.
    - Removed the `mkdir -p assets/content/quran/source` and `cp .athaar-quran-artifact/...` commands so `quran-uthmani-v1.1.txt`, `quran-data.xml`, `source-manifest.json`, and `tanzil-uthmani-v1.1.json` are no longer copied into the checked-out Git working tree during `finalize-generated-sources`.
    - Removed `assets/content/quran` from `git add` in `finalize-generated-sources` (`git add pubspec.lock .metadata lib test android ios windows`), preventing unrelated `retrievedAtUtc` updates from polluting `agent/*`, `release/*`, or `main` commits.
    - Preserved `acquire-quran-source` and the `athaar-tanzil-uthmani-v1.1-source` artifact upload/download steps across `quality`, `android-build`, `ios-build`, `windows-build`, `web-preview`, and `web-build` so builds and tests still stage `tanzil-uthmani-v1.1.json` in runner workspaces without modifying Git history.
  - **Issue #65 check & conditional CI wiring (`quality` job in `.github/workflows/flutter-ci.yml`):**
    - Verified that neither `tooling/content/tafsir/test_validate_quranpedia_tafsir.py` nor `test/features/tafsir` is merged on `origin/main` (`57cccd0`) yet.
    - Added guarded `Offline tafsir validator tests` (`if [ -f tooling/content/tafsir/test_validate_quranpedia_tafsir.py ]; then python -m unittest discover -s tooling/content/tafsir -p 'test_*.py' -v; else ...; fi`) and `Offline tafsir pack store tests` (`if compgen -G "test/features/tafsir/*_test.dart" > /dev/null; then flutter test test/features/tafsir --reporter expanded --timeout 60s; else ...; fi`) steps to `quality` so they skip cleanly on `main` now and automatically run once PR #64/#72 lands.
- Exact paths changed:
  - `.github/workflows/flutter-ci.yml`
  - `docs/agents/handoffs/issue-66.md`
- Decisions made:
  - Kept all other jobs (`notification-worker`, `acquire-quran-source`, `android-build`, `ios-build`, `windows-build`, `web-preview`, `web-build`, `deploy-web`) unchanged.
  - Used file/glob guards for Issue #65 tafsir test steps to avoid breaking `main` before the tafsir PR merges.

## Validation

| Command or check | Result | Notes |
|---|---|---|
| `python -c "import yaml, os; d = yaml.safe_load(open('.github/workflows/flutter-ci.yml', 'r', encoding='utf-8')); ..."` | PASS | Confirmed valid YAML; all 10 jobs intact (`notification-worker`, `acquire-quran-source`, `quality`, `android-build`, `ios-build`, `windows-build`, `finalize-generated-sources`, `web-preview`, `web-build`, `deploy-web`); `finalize-generated-sources.needs` is `['quality', 'android-build', 'ios-build', 'windows-build']`; confirmed `tooling/content/tafsir/test_validate_quranpedia_tafsir.py` and `test/features/tafsir` are absent on `origin/main`. |
| GitHub Actions `flutter-ci.yml` run | NOT RUN | Workflow edits must be exercised on GitHub Actions (`pull_request` / `push` to `agent/*`, `release/*`, or `main`). |


## CI coverage update — 2026-12-02

The workflow now runs feature-owned test suites on their owning PR branches and on `main`, rather than silently skipping them when a feature test directory is absent from an unrelated PR:

- Adhkar owner branch / PR: `flutter test test/adhkar --reporter expanded --timeout 90s`.
- Tafsir owner branch / PR: `python3 -m unittest discover -s tooling/content/tafsir -p 'test_*.py' -v` and `flutter test test/features/tafsir --reporter expanded --timeout 90s`.
- Sharing owner branch / PR: `flutter test test/sharing --reporter expanded --timeout 60s`.
- Each feature job also runs on `main` after its feature has landed.
- Pull requests targeting this CI-fix branch are included by the `fix/**` pull-request branch filter. PR #74 and PR #72 are intentionally stacked on this branch so the feature-specific suites execute using this workflow revision; after this CI PR is merged to `main`, those PRs should be retargeted to `main`.

The branch filters now include `fix/**` for both `pull_request` targets and direct `push` events. `finalize-generated-sources` remains explicitly excluded on `fix/**`; CI validation on the fix branch therefore runs quality and platform jobs without committing generated Quran source files.

The current head is `2818b2831046ad81e9546b8bc2c9912dd4cc10f5`. Its PR workflow run `46940108143` has passed the quality job (format/analyze/tests); the Android and Windows builds were still in progress and iOS was queued at the last inspection. The feature-specific suites correctly show skipped on this CI-only PR because its head is `fix/ci/**`, not an adhkar/tafsir/sharing feature branch. Their own PR runs are the evidence required for the feature suites.

Do not mark #65 or #66 completed solely from this workflow commit; verify the exact current feature heads and their named jobs before release sign-off.

## Source and safety review

- New dependency/assets: None.
- Source URL and exact version: N/A (CI workflow configuration only; `acquire-quran-source` Tanzil Uthmani v1.1 pipeline unchanged).
- License/attribution: Preserved; canonical Quran files in Git are no longer silently overwritten by `finalize-generated-sources`.
- Privacy/security impact: None; permissions and secret handling in `.github/workflows/flutter-ci.yml` unchanged.
- Data migration impact: None.
- Secrets/media included: NO.

## Known gaps and blockers

- `finalize-generated-sources` triggers only on `push` to `main`, `agent/**`, or `release/**` (`if: github.event_name == 'push' && ...`), so a `pull_request` run from `fix/ci/stop-quran-asset-leak` will validate `acquire-quran-source`, `quality`, and platform build jobs, while `finalize-generated-sources` itself will execute after merge to `main` (or when pushed to an `agent/*` / `release/*` branch).
- Conditional tafsir tests in `quality` are skipped until PR #64/#72 adds `tooling/content/tafsir/test_validate_quranpedia_tafsir.py` and `test/features/tafsir/*_test.dart` to `main`.

## Next recommended action

One bounded next step:

- Integration lead (`@coordinator`) to review and merge `fix/ci/stop-quran-asset-leak` into `main`, then verify on the next `main` / `agent/*` push run that `finalize-generated-sources` no longer commits `assets/content/quran/*`.

## Instructions for the next agent

- Relevant files/contracts: `.github/workflows/flutter-ci.yml`, `docs/STATUS.md`, `tooling/content/quran/download_source.py`, `tooling/content/quran/build_dataset.py`.
- Do not change: Do not re-add `assets/content/quran` to `finalize-generated-sources`; canonical Quran updates belong only in a dedicated, reviewed source-refresh PR/workflow.
- Required prerequisite: Merge to `main` before rebasing open feature branches to stop CI Quran asset commits on subsequent pushes.
