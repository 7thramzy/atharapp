# Quran ASR research candidate — superseded decision

**Review history:** 2026-11-25 to 2026-11-30  
**Candidate:** Abdou/quran-asr-small  
**Current status:** NOT SELECTED; NOT INTEGRATED; research note retained for historical context only.

## Historical claims

The candidate model card reported 4.49% word error rate and 2.17% character error rate on its stated test set. Those were author-published figures, not results independently reproduced by Athaar. They must not be represented as verified accuracy for Athaar users.

The candidate referenced several recitation datasets. Model-repository licensing does not automatically grant rights to the underlying recordings. Dataset provenance, speaker separation, and recording-level permissions would have required independent review before any benchmark.

## Superseding decision

As of 2026-11-30, Athaar has selected Quran Lab TajweedFormer V4 through its official Flutter SDK as the single app inference engine. The quran-asr-small candidate is not used by the app, and its model files and inference runner are not part of the project runtime.

The old candidate-specific inference harness has been removed. The remaining transcript-metrics utility is text-only: it does not load audio, download models, or perform inference.

## Important distinction

TajweedFormer returns recognition/model outputs; it does not issue religious rulings or authoritative Tajweed judgments. Athaar currently displays the model's sound tokens only. No token-to-ayah diff, alignment score, or guessed correction labels are enabled.

## Historical sources

- Candidate model card: https://huggingface.co/Abdou/quran-asr-small
- Quran-Lab benchmark information: https://huggingface.co/datasets/quran-lab/quran-lab
- AQQD dataset paper: https://doi.org/10.1016/j.dib.2026.112972
- AQQD Harvard Dataverse record: https://doi.org/10.7910/DVN/A8GM5Y
