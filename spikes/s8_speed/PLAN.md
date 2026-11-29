# Spike S8: does playback speed help drum transcription? PLAN (2026-11-29)

Larry, 2026-11-29: "At what playback speed would the drum parts (each individuated instrument) be best
picked up and isolated? Is there a best speed for each instrument, such that the software should evaluate
the MP3 across many speeds and combine it all at the end?" ... "run the spike to see what happens."

## Question
For each drum (kick, snare, hi-hat; toms and cymbals reported, not graded), does transcribing a sped-up or
slowed-down copy of the song, with hit times mapped back, find the hits better than transcribing it at
normal speed? And how do three other remedies compare?

## Fixed setup (S3's, unchanged)
- Transcriber: ADTOF Frame RNN, S3's ONNX export, onnxruntime 1.32 CPU, the published thresholds and peak picker.
- Answer key: MDB Drums (CarlSouthall/MDBDrums @ b29e2d6), 23 tracks, `class` annotations.
- Score: `mir_eval.onset.f_measure`, mean per track (tracks with no reference hits of a class left out), at
  50 ms (S3's window) and 20 ms (a tighter window, where better time resolution would show).
- Subsets: all 23 tracks; and "non-jazz", the 15 tracks without "Jazz" in their names (closest to Larry's
  target, modern music with a typical drum part).

## Conditions
| Id | Input | What changes |
|---|---|---|
| B | full mix | nothing: the S3 baseline (must reproduce 0.854 / 0.800 / 0.719) |
| W-s | full mix | simple_stretch (WSOLA, pitch kept) at s = 0.5, 0.75, 1.0, 1.25, 1.5; times multiplied by s |
| T-s | full mix | tape speed (resampled, pitch moves with speed, no stretch artifacts) at s = 0.5, 0.75, 1.25, 1.5 |
| O | full mix | four runs at normal speed with the 10 ms frame grid shifted by 0, 1/4, 1/2, 3/4 frame, interleaved into one 400-per-second curve, picked once |
| L | full mix | per-drum thresholds chosen leave-one-out (tuned on the other 22 tracks, scored on the held-out one) |
| M | full mix | per-drum best speed (Larry's "combine at the end"): each drum's hits taken from the W speed that scored best for that drum on the other 22 tracks |
| stems | Demucs drum stem (S7's) | B, W-s, O and L again on the separated drums, the planned pipeline |

## Marks, set before any run
1. Baseline reproduces S3 within 0.001 on kick, snare and hi-hat. Otherwise the harness is wrong and nothing else counts.
2. **Larry's hypothesis holds for a drum** if some speed s other than 1 (W or T) beats B on that drum by at least
   0.02 mean F at 50 ms over all 23 tracks AND wins on more tracks than it loses. Reported per drum, on mixes and stems.
3. A remedy (O, L, M) **helps** a drum by the same rule against B (or against stems-B for stems).
4. W-1.0 against B shows the stretcher's own cost when it changes nothing (expect near 0).
5. Resolution need: the count of same-drum reference hit pairs closer than 40 ms. If it is near zero, finer time
   steps cannot matter much, whatever the scores say.

## Hygiene
Stretched WAVs and features live in the scratchpad (`s8/`), deleted when logged. This folder keeps the source,
scripts and logs. EIFGENs deleted after the run. One Eiffel compile at a time.
