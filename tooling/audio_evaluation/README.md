# Local Quran transcript metrics

This directory contains a text-only helper for calculating word and character error rates from an authorised, reviewer-prepared transcript CSV. It does not download audio, load an ASR model, run speech recognition, or transmit recordings.

## Input

Create a UTF-8 CSV with these columns:

clip_id,reference,hypothesis

Each row must contain a unique clip ID, a human-checked reference and a hypothesis that was obtained and handled under the applicable consent and data-use rules.

## Run

python tooling/audio_evaluation/score_transcripts.py /path/to/transcripts.csv

The script reports exact-match rate, WER and CER after NFC normalization, Arabic tashkeel/tatweel removal and punctuation normalization. It preserves letters.

## Limitations

- Text metrics do not measure Tajweed, makharij, vowel correctness, or religious correctness.
- Metrics are meaningful only for an authorised, correctly labelled evaluation set.
- Do not upload learner recordings or transcripts to third parties without an appropriate, explicit basis and consent.
- This utility is not used by Athaar's runtime tasmee feature. TajweedFormer is the sole app inference engine.
