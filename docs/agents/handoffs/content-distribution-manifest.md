# Agent handoff — content distribution manifest policy

## Identity

- Date: 2026-12-02
- Agent role/ID: `@content-manifest-team`
- GitHub issue: Content distribution and licensing programmatic manifest (swarm assignment #28)
- Branch: `feat/content/distribution-manifest-policy`
- Base commit: `57cccd02dab7aba6ee568706f275d04912032541` (`origin/main` at branch creation; note brief referenced earlier `ae01a08`, which `origin/main` has already advanced past)
- Head commit: recorded on commit to `feat/content/distribution-manifest-policy`
- Reserved paths: `lib/core/content/**`, `test/core/content/**`, `docs/agents/handoffs/content-distribution-manifest.md`

## Result

- Status: COMPLETED (implemented locally; awaiting CI Flutter analysis/test run)
- Summary:
  - Created `lib/core/content/content_distribution_manifest.dart` defining:
    - `ContentDistributionClass` (`bundledOffline`, `userDownloadedOffline`, `onlineWithLocalCache`, `blocked`)
    - `ContentResourcePolicy` (`id`, `titleAr`, `titleEn`, `distributionClass`, `sourceName`, `authorOrRightsHolder`, `editionOrVersion`, `licenseIdentifier`, `sourceUrl`, `sha256`, `attribution`, `limitations`, `offlineAvailableByDefault`, `userDownloadSupported`, plus convenience predicates)
    - `kAthaarContentResources` covering all 8 resources in alignment with `docs/CONTENT_SOURCES.md` and `docs/DECISIONS.md` (D-008, D-009, D-010, D-015, D-016):
      1. `tanzil-uthmani-v1.1` (`bundledOffline`, SHA-256 `4b91f9e6e8ac645d039e4ed85b3be492e795232a31cd22d668ac58238722e26f`)
      2. `opendua-hisn-al-muslim-v0.0.4` (`bundledOffline` core, CC BY 4.0)
      3. `alquran-cloud-islamic-network-recitations` (`userDownloadedOffline`, app-private user-requested storage only)
      4. `al-jami-al-wajiz-tafsir` (`onlineWithLocalCache`, CC BY-ND 4.0, `v1.2.3`)
      5. `quranenc-translations` (`onlineWithLocalCache`, per-edition terms)
      6. `qcf-mushaf-font-page-assets` (`blocked` for public distribution pending official KFGQPC asset provenance; MIT covers code only)
      7. `arabic-word-by-word-lexical-dataset` (`blocked`, no licensed & reviewed Arabic lexical source)
      8. `cairo-ui-font` (`bundledOffline`, conditioned on bundling the SIL OFL 1.1 notice with the font files)
    - `findAthaarContentResource` and `validateContentDistributionManifest` helpers.
  - Created `test/core/content/content_distribution_manifest_test.dart` verifying unique IDs, mandatory non-empty fields & URL/digest formatting, `blocked` never marked `offlineAvailableByDefault`, `userDownloadedOffline` never classified as `bundledOffline`, Tanzil SHA-256 verification, and validator failure detection.
- Exact paths changed:
  - `lib/core/content/content_distribution_manifest.dart`
  - `test/core/content/content_distribution_manifest_test.dart`
  - `docs/agents/handoffs/content-distribution-manifest.md`
- Decisions made:
  - Kept `lib/core/content/content_distribution_manifest.dart` pure Dart with no Flutter UI/package dependencies so domain, data, and tooling layers can import it directly without dependency cycles.
  - Left `lib/features/settings/presentation/about_screen.dart` and `docs/CONTENT_SOURCES.md` untouched per strict file-ownership rules.

## Validation

| Command or check | Result | Notes |
|---|---|---|
| `dart format` / `flutter analyze --fatal-infos` | NOT RUN | `flutter` and `dart` CLIs are not installed on this Windows host; must run in CI |
| `flutter test test/core/content/content_distribution_manifest_test.dart` | NOT RUN | `flutter` and `dart` CLIs are not installed on this Windows host; must run in CI |
| Tanzil SHA-256 cross-check vs `assets/content/quran/source/source-manifest.json` | PASS | Verified exact 64-char hex match `4b91f9e6e8ac645d039e4ed85b3be492e795232a31cd22d668ac58238722e26f` |

## Source and safety review

- New dependency/assets: None (pure Dart policy constants & tests only; no religious texts, fonts, or audio assets added).
- Source URL and exact version: Derived strictly from `docs/CONTENT_SOURCES.md`, `docs/DECISIONS.md`, `docs/content-reviews/*.md`, and `assets/content/quran/source/source-manifest.json`.
- License/attribution: Preserves all required attributions, no-derivative restrictions, OFL notice requirements, and blocked status for unprovenanced QCF assets and Arabic word-by-word datasets.
- Privacy/security impact: None.
- Data migration impact: None (no Drift schema or database files touched).
- Secrets/media included: NO

## Known gaps and blockers

- `flutter` / `dart` toolchain is absent on the Windows worker host, so `flutter analyze --fatal-infos` and `flutter test test/core/content/content_distribution_manifest_test.dart` remain unexecuted locally and must pass in GitHub Actions CI before merge.
- `AboutScreen` (`lib/features/settings/presentation/about_screen.dart`) still contains hard-coded source cards; wiring it to `kAthaarContentResources` is left to a follow-up integration task with settings-screen ownership.

## Next recommended action

Run `flutter analyze --fatal-infos` and `flutter test test/core/content/content_distribution_manifest_test.dart` in CI on `feat/content/distribution-manifest-policy`, then review and wire `AboutScreen` to consume `kAthaarContentResources`.

## Instructions for the next agent

- Relevant files/contracts: `lib/core/content/content_distribution_manifest.dart`, `test/core/content/content_distribution_manifest_test.dart`, `docs/CONTENT_SOURCES.md`
- Do not change: Do not weaken `blocked` or `userDownloadedOffline` distribution guards without an approved update to `docs/CONTENT_SOURCES.md`.
- Required prerequisite: Passing CI (`dart format`, `flutter analyze --fatal-infos`, `flutter test test/core/content/`).
