# Reading & Accessibility Audit (Athaar)

**Date:** 2026-12-02  
**Branch:** `agent/accessibility/reading-a11y-audit`  
**Base commit:** `ae01a081b2ea65308d19170b885aace6864ee123` (`origin/main`)  
**Scope:**
- `lib/core/design_system/**`
- `lib/features/home/presentation/home_screen.dart`
- `lib/features/settings/presentation/**`
- `lib/features/quran/presentation/**` (read-only audit; Mushaf layout & Quran text untouched)

---

## 1. Executive Summary

An end-to-end code and WCAG 2.1 AA contrast audit was performed across Athaar's design system, Home screen, Settings & About screens, and Quran reading screens in both light and dark modes, RTL (`ar`) and LTR (`en`), and `2.0x` text scaling.

Several concrete WCAG contrast failures, hardcoded light-mode colors in dark mode, hardcoded RTL chevrons, and a missing screen-reader tooltip on the Settings back button were identified and fixed in `lib/core/design_system/**`, `lib/features/home/presentation/home_screen.dart`, and `lib/features/settings/presentation/**`.

---

## 2. WCAG 2.1 Contrast Audit (Light & Dark Modes)

All ratios below were computed using the WCAG 2.1 relative luminance formula $(L_1 + 0.05) / (L_2 + 0.05)$.

| Surface / Pair | Before | After | Status |
|---|---|---|---|
| `lightText` (`#1D2B31`) on `lightBackground` (`#F7F5EF`) | 13.36:1 | 13.36:1 | PASS AA |
| `lightTextMuted` (`#65747A` -> `#5B6A70`) on `lightBackground` (`#F7F5EF`) | **4.45:1 (FAIL)** | **5.15:1** | Fixed (PASS AA) |
| `lightTextMuted` (`#65747A` -> `#5B6A70`) on `lightSurface` (`#FFFEFB`) | 4.81:1 | **5.57:1** | Improved (PASS AA) |
| `HomeScreen` Journey CTA (`#FFFFFF` -> `#1D2B31` on `mutedGold #B69A62`) | **2.70:1 (FAIL)** | **5.40:1** | Fixed (PASS AA) |
| `HomeScreen` & `SettingsScreen` icon `petrol` (`#006F88`) on `darkSurface` (`#1D272E`) | **2.63:1 (FAIL)** | **7.08:1** (`colorScheme.primary #61BED0`) | Fixed (PASS AA) |
| `SettingsScreen` shield icon (`#28745B` -> `darkSuccess #6CC4A1`) on `#203B36` | **2.15:1 (FAIL)** | **5.77:1** | Fixed (PASS AA) |
| `AboutScreen` `Colors.green` (`#4CAF50` -> `success #397D63`) on `lightSurface` | **2.76:1 (FAIL)** | **4.86:1** | Fixed (PASS AA) |
| `AboutScreen` `Colors.orange` (`#FF9800` -> `warning #8A6324`) on `lightSurface` | **2.14:1 (FAIL)** | **5.35:1** | Fixed (PASS AA) |
| `AthaarColors.warning` (`#9A7130` -> `#8A6324`) on `lightBackground` | **4.03:1 (FAIL)** | **4.95:1** | Fixed (PASS AA) |
| `darkText` (`#E8EEF0`) on `darkBackground` (`#141B20`) | 14.84:1 | 14.84:1 | PASS AA |
| `darkTextMuted` (`#B3C0C5`) on `darkBackground` (`#141B20`) | 9.33:1 | 9.33:1 | PASS AA |

---

## 3. RTL, Typography & Text Scaling (`textScaler` / Overflow)

- **RTL & LTR Directionality:**
  - `HafsMushafScreen` explicitly wraps `QuranPageView` in `Directionality(textDirection: TextDirection.rtl)` so the 604-page Hafs Mushaf remains RTL even when the UI locale is English (`en`).
  - `SurahBasmalaHeader` and `DownloadedQuranReaderScreen` explicitly set `textDirection: TextDirection.rtl` on Quranic Arabic text.
  - **Fixed:** `HomeScreen._PathTile` and `SettingsScreen._SettingsRow` previously hardcoded `Icons.chevron_left_rounded`, which pointed backwards in LTR (`en`). Both now switch between `Icons.chevron_left_rounded` (RTL) and `Icons.chevron_right_rounded` (LTR).
- **Fonts (D-006):**
  - **Open Gap:** `pubspec.yaml` and `AthaarTheme` do not yet bundle or configure the `Cairo` UI font (D-006 requires Cairo only after including its SIL OFL notice). System fallback fonts are currently used for UI text.
- **Text Scaling (`textScaler`) & Overflow:**
  - **Fixed:** `SettingsScreen` `SegmentedButton<ThemeMode>` segment labels now wrap `Text` in `FittedBox(fit: BoxFit.scaleDown)` to prevent wrapping/clipping under `2.0x` text scaling on narrow viewports.
  - **Fixed:** `SettingsScreen._SectionCard` header title wrapped in `Expanded` to prevent horizontal overflow on long titles at large text scales.
  - `HafsMushafScreen` uses `Wrap` for its top chip controls (`التجويد الملوّن`, `عرض صفحتين`, badge, page counter), avoiding horizontal overflow.

---

## 4. Touch Targets (>= 48x48dp) & Screen Reader Semantics

- **Touch Targets:**
  - `AppBar` `IconButton`s, `ListTile`s (`HomeScreen._PathTile`, `SettingsScreen._SettingsRow`), `NavigationBar` destinations, and `DownloadedQuranReaderScreen` `IconButton`s all inherit Material 3 minimum `48x48dp` interactive bounds.
- **Screen Reader Semantics (`Semantics` / `tooltip`):**
  - **Fixed:** `SettingsScreen` `AppBar` leading back `IconButton` had no `tooltip`; added `MaterialLocalizations.of(context).backButtonTooltip`.
  - **Fixed:** Decorative icons (`HomeScreen` app bar logo, `_JourneyCard` eco icon, `_PathTile` leading/trailing icons, privacy banner icons, `SettingsScreen` section/row icons) are now wrapped in `ExcludeSemantics` so TalkBack/VoiceOver do not read redundant or unlabeled icons.

---

## 5. Quran & Hafs Mushaf Reading Screens (Read-Only Audit)

Per task constraints, `lib/features/quran/presentation/**` was audited without modifying Mushaf layout or Quran text:

1. **QCF Glyph Accessibility Limitation:** `HafsMushafScreen` renders pages via `qcf_quran_plus` (`QuranPageView`), where words/ayahs are glyph-encoded font runs without per-ayah `Semantics` nodes for screen readers, and individual word tap targets are smaller than 48x48dp. `DownloadedQuranReaderScreen` ("وضع مساعد") provides an accessible, selectable, text-based alternative with `ListView` cards and standard `48x48dp` `IconButton` actions.
2. **Mushaf Action Bar (`HafsMushafScreen`):** Top `AppBar` actions (`القراءة النصية المحلية — تنزيل`, `الانتقال إلى صفحة`), `_SelectedAyahPanel` buttons, and `_PageNavigation` buttons all have descriptive Arabic `tooltip`s.
3. **Downloaded Reader Action Row (`DownloadedQuranReaderScreen`):** The 5-button `Row` at lines 312–364 (`5 * 48dp = 240dp`) fits on `320dp` screens (`264dp` available inside card padding), though converting it to `Wrap` in a future PR would add extra safety if more actions are added.

---

## 6. Verification Status

- **Tests added:** `test/accessibility/accessibility_audit_test.dart`
- **Local execution:** **Not run locally** because Flutter/Dart SDK is not installed in this Windows environment (consistent with D-002; CI runs Flutter 3.50.0).
- **What is verified:** Exact WCAG 2.1 contrast math verified via Python script; widget & theme tests written to run in CI (`flutter test test/accessibility/accessibility_audit_test.dart`).


## Reader renderer follow-up — 2026-12-10

The primary Hafs reader now uses selectable, reflowable Tanzil text with the bundled Amiri Quran font rather than glyph-only QCF pages. Verse and word spans have individual Flutter gesture targets. RTL and theme-aware contrast are explicit; text size follows Flutter's text scaling. Device-level TalkBack and VoiceOver checks remain a release QA task.
