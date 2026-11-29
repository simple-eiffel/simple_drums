# Spike S8: does playback speed help drum transcription? RESULT (2026-11-29)

**Verdict: no.** For kick, snare and hi-hat, no speed other than normal speed beats normal speed, on the full
mix or on the separated drums. Combining speeds does not help either. Slowing down hurts, and hi-hat is hurt
the most. The only cheap remedy that wins steadily, the shifted frame grid (O), gains at most 0.012, which is
below the mark. Plan and marks: PLAN.md, written before any run.

## Marks
| # | Mark | Result |
|---|---|---|
| 1 | Baseline reproduces S3 (and S7 on stems) within 0.001 | **PASS**: mix 0.854 / 0.800 / 0.719, stems 0.919 / 0.844 / 0.797, both exact |
| 2 | Some speed other than 1 beats normal speed by 0.02 or more, with more track wins than losses | **FAIL** for kick, snare, hi-hat and cymbals, on mixes and stems. Toms on stems at 1.25 passes literally (+0.057, 3 wins, 1 loss), but on 7 tracks with few tom hits; most of the gain is one track (Grunge, 3 hits found). Not credible. |
| 3 | O, L or M helps a drum by the same rule | **FAIL** for every drum. Best: O on mix snare +0.012 (13 wins, 2 losses) |
| 4 | simple_stretch at speed 1.0 changes nothing | **PASS**: W100 equals B on every track and drum |
| 5 | Same-drum reference hits closer than 40 ms | 23 pairs among about 8,000 hits: kick 0, snare 19 (flams and drags), hi-hat 2, toms 1, cymbals 1. Finer time steps have almost nothing to separate. |

## Mean F per track at 50 ms (in brackets: 20 ms), and track wins-losses against normal speed (logs/02_eval.log)
Full mix, all 23 tracks:
| Condition | Kick | Snare | Hi-hat |
|---|---|---|---|
| B: normal speed | 0.854 [0.788] | 0.800 [0.761] | 0.719 [0.668] |
| W 0.50, slowed, pitch kept | 0.753 [0.716] 2-20 | 0.621 [0.602] 2-19 | 0.218 [0.212] 0-18 |
| W 0.75 | 0.815 [0.748] 4-14 | 0.734 [0.716] 3-17 | 0.530 [0.500] 3-15 |
| W 1.25, faster | 0.844 [0.745] 8-9 | 0.788 [0.722] 6-10 | 0.706 [0.641] 6-11 |
| W 1.50 | 0.830 [0.719] 8-11 | 0.762 [0.704] 2-15 | 0.657 [0.602] 5-12 |
| T 0.50, tape speed (pitch drops an octave) | 0.280 [0.272] 0-23 | 0.308 [0.306] 0-22 | 0.088 [0.088] 0-18 |
| T 1.25, tape speed | 0.859 [0.748] 12-7 | 0.792 [0.703] 8-11 | 0.681 [0.595] 8-8 |
| O: frame grid shifted 4 ways | 0.858 [0.779] 10-6 | 0.812 [0.761] 13-2 | 0.727 [0.662] 11-6 |
| E: all speeds averaged | 0.839 [0.793] 4-12 | 0.755 [0.728] 3-16 | 0.630 [0.594] 4-14 |
| L: per-drum thresholds, leave-one-out | 0.846 [0.779] 7-7 | 0.800 [0.756] 11-5 | 0.724 [0.669] 8-10 |
| M: per-drum best speed, leave-one-out | 0.854, chose normal speed on all 23 | same | same |

Separated drums (S7's Demucs drum stems), all 23 tracks:
| Condition | Kick | Snare | Hi-hat |
|---|---|---|---|
| B: normal speed | 0.919 [0.828] | 0.844 [0.788] | 0.797 [0.713] |
| W 0.50 | 0.897 [0.858] 4-11 | 0.772 [0.753] 1-17 | 0.699 [0.649] 5-14 |
| W 1.25 | 0.919 [0.783] 8-6 | 0.839 [0.721] 4-10 | 0.806 [0.695] 11-5 |
| W 1.50 | 0.915 [0.741] 6-7 | 0.820 [0.685] 1-13 | 0.811 [0.683] 7-8 |
| O | 0.917 [0.824] 6-5 | 0.846 [0.773] 7-4 | 0.794 [0.711] 6-8 |
| E | 0.917 [0.851] 4-9 | 0.814 [0.788] 2-13 | 0.807 [0.735] 7-8 |
| M (hi-hat took 1.50 on 22 of 23) | 0.907 [0.816] 0-5 | 0.844 0-0 | 0.806 [0.679] 7-8 |

**Non-jazz, 15 tracks (closest to modern music with a typical drum part), separated drums at normal speed:
kick 0.975, snare 0.909, hi-hat 0.937.** All three clear 0.80. The S3 and S7 hi-hat failures are the jazz
tracks (brushes and ride patterns), not rock and pop. Full mix, non-jazz: 0.968 / 0.891 / 0.845.

## Why (what the numbers show)
- **Slowing hurts, and hi-hat is hurt most.** At half speed with pitch kept, hi-hat falls from 0.72 to 0.22 on the mix.
  Likely cause (not separately tested): the stretcher repeats bits of each cymbal's ringing, and the model
  meets ringing at a rate it was not trained on. Tape speed
  (pitch an octave down) is worse still (0.09): the model knows drums at their real pitch.
- **Faster costs little but gains nothing.** 1.25 is within about 0.01 of normal, winning and losing about as often.
- **Timing at 20 ms:** slowed copies place kicks a little more tightly (stems, kick at 20 ms: 0.858 at half speed against
  0.828), but they lose hits, so the 50 ms score drops. An idea not tested here: find hits at normal speed, then
  refine only their times from another pass. The 20 ms scores of O did not improve, so a finer grid alone does not do it.
- **Picking a best speed per drum (M) found nothing to pick.** On the mix it chose normal speed for every drum on every
  held-out track. On stems it chose 1.5 for hi-hat and gained +0.009 with 7 wins and 8 losses: noise.

## Setup
- Stretch: simple_stretch 0.1.0 (code 9824277; master d09dfe0 adds only docs) through DRUMS_SONG (simple_drums 00677ee) and STRETCH_OFFLINE, in
  `s8_speed.exe` (this folder; F_code, contracts on). Lengths exact (577,320 frames to 1,154,640 at 0.5).
- Tape speed: librosa 1.0.1 `resample` (soxr) to 44,100 / s, treated as 44,100 Hz, times multiplied by 44,100 / target.
- Model, front end, picker, data, scoring: S3's (ADTOF Frame RNN ONNX, onnxruntime 1.32 CPU, published thresholds,
  MDB Drums @ b29e2d6, mir_eval 0.8.2). Stems: S7's `htdemucs_ft_drums.onnx` output.
- O: the audio shifted by 0, 110, 220 and 331 samples, four runs interleaved into one 400-per-second curve, picked with
  the same settings in seconds. E: B plus W 0.5, 0.75, 1.25, 1.5, each mapped to the 100-per-second grid and averaged.
- Run time: 230 renders in 34 s (one process per song); evaluation 134 s for 23 tracks, 2 inputs, 14 conditions.

## Problems
- **Memory: 23 songs in one `s8_speed.exe` process ran out ("No more memory" in MANAGED_POINTER.make after 14 songs).**
  One 104-second song rendered at five speeds peaked at 997 MB working set. Each STRETCH_OFFLINE result and its copy
  are freed only when the collector runs, and the collector does not see the C-side memory. Worked around with one
  process per song. **For the app:** loading song after song, or a long offline render, could run out the same
  way. Look at it when song switching is built (an explicit release of the old STRETCH_SOURCE, or a full collect).
- The `total_order_on_reals` setting was added after the first compile (warning VD83; it applies on a clean build). No real comparisons depend on it.

## Decision this supports
Transcribe at normal speed, on the separated drum stem (S7's pipeline). Do not build multi-speed transcription.
Speed stays what it is for: practice playback.

## Files
`PLAN.md` (marks, before the run), `s8_app.e`, `s8_wav.e`, `s8_speed.ecf` (renderer), `s8_eval.py` (scoring),
`logs/01_render.log`, `logs/02_eval.log`. Rendered WAVs and cached activations lived in the scratchpad and are deleted.
