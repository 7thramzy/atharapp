# Handoff: adaptive Android launcher icons

**Branch:** `agent/icons/adaptive-main-rebased`
**Rebased onto:** current `main` after the background-audio integration
**Scope:** Android adaptive launcher artwork and deterministic icon generation.

## Implemented

- Adds a transparent square foreground SVG dedicated to the Android adaptive safe zone.
- Adds Android v26 adaptive icon XML for standard and round launcher icons.
- Adds the dark green adaptive background color resource.
- Extends the existing main-branch icon generator instead of replacing its platform behavior:
  - preserves Android legacy launcher PNG generation;
  - generates adaptive foreground PNGs at all density sizes;
  - validates SVG square viewBox, generated dimensions, alpha transparency, XML structure and drawable references;
  - preserves existing Windows ICO and iOS AppIcon generation and validation.
- Does not commit generated binary PNGs; CI generates them from the SVG sources.

## Validation

- Current-main Flutter CI must run the icon generator and Android/Windows/iOS builds on the exact PR head.
- Adaptive launcher resources must remain paired with the `@mipmap/ic_launcher` application icon reference.
- Physical Android launcher appearance should be checked on API 26+ devices with different icon masks. CI resource validation is not a substitute for visual device QA.

## Revalidation

The PR is rebased onto current main. The earlier run began before PR #80 was merged; run the full PR workflow again on the latest branch head before merging.

- Current main also includes PR #89's full 604-page QCF/Hafs coordinate integrity test; keep the icon changes isolated from that reader/data validation.
