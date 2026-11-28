# Spike S3: ADTOF to ONNX: RESULT (2026-11-28)

**Verdict: FAIL on accuracy (hi-hat); export and parity PASS.** Mean per-track F-measure on MDB Drums full mixes:
kick 0.854 (pass), snare 0.800 (0.8004, at the line), hi-hat 0.719 (fail). Drum-only tracks: 0.954 / 0.866 / 0.791 (hi-hat still fails).

## Setup (logs/01_export.log, 03_parity_timing.log)
- Port: github.com/xavriley/ADTOF-pytorch @ 85c192e78f716ea0b111cc8a5ee4a8f6a3a4f8a9 (2025-11-11). Weights `adtof_frame_rnn_pytorch_weights.pth`
  SHA-256 1bc986e5...49217320. Loaded with `torch.load(weights_only=True)`, `strict=True`: all keys matched. 449,741 parameters.
- Exported with torch 2.10.0, opset 17, legacy exporter. `adtof_frame_rnn.onnx` 1,822,284 bytes, SHA-256 40d69a7d...cb7f7
  (the ONNX is not in the repository). Ops: Conv, BatchNormalization, MaxPool, Pad, GRU, MatMul, Sigmoid and shape ops. Checker passed.
- Input `features` [batch, frames, 84, 1], output `activations` [batch, frames, 5]; frames is dynamic. Use batch 1 (exporter warning on GRU states).
  The max-pool "same" padding was traced as constants; valid because the 84 frequency bins are fixed.
- onnxruntime 1.32.0 (CPU provider, venv) = fleet version; torch CPU for reference; librosa 1.0.1, mir_eval 0.8.2.
- Data: github.com/CarlSouthall/MDBDrums @ b29e2d63c3a023506f4bf353c5b2e8a558eed135. It holds audio: 23 tracks, full mix and drum-only each, plus multitracks. Downloaded
  with git clone; no registration. Reference: `class` annotations (KD, SD, HH, TT, CY, OT).
- Python run without `-I`: `-I` hides the user site-packages where torch lives. My scripts live in this folder; downloads were only read by path
  (I read model.py, audio.py, post_processing.py, cli.py first). The weights file is a pickle, loaded weights-only.

## Parity, PyTorch CPU vs onnxruntime 1.32 CPU, same features (logs/03_parity_timing.log)
| Frames | Largest difference | Percent of peak | Peak-picked onsets identical |
|---|---|---|---|
| 1 | 8.9e-08 | 0.0000 | yes (no onsets) |
| 7 | 1.2e-07 | 0.0000 | yes |
| 100 | 2.1e-07 | 0.0000 | yes (5 onsets) |
| 1,310 (13 s) | 4.8e-07 | 0.0001 | yes (77 onsets) |
| 24,001 (4 min) | 8.3e-07 | 0.0001 | not run separately |
Across all 46 real files (logs/02_eval.log): worst difference 0.0031 percent of peak; peak-picked onsets identical on 46 of 46. PASS (mark: 1 percent, identical).

## F-measure, ADTOF thresholds, 50 ms, mir_eval.onset.f_measure per track (logs/02_eval.log, 02_eval.json)
Tracks with no reference onsets of a class are left out of that class's average (hi-hat n/a on 3 tracks, snare on 1).
| Track | Mix K | Mix S | Mix H | Drum K | Drum S | Drum H |
|---|---|---|---|---|---|---|
| 80sRock | 0.98 | 0.91 |  n/a | 0.98 | 1.00 |  n/a |
| Beatles | 0.98 | 0.83 |  n/a | 1.00 | 0.83 |  n/a |
| BebopJazz | 0.29 | 0.38 | 0.86 | 0.68 | 0.36 | 0.63 |
| Britpop | 0.95 | 0.78 | 0.96 | 0.98 | 0.95 | 0.96 |
| CoolJazz | 0.33 | 0.40 | 0.02 | 0.91 | 0.69 | 0.63 |
| Country1 | 0.98 |  n/a | 0.58 | 1.00 |  n/a | 0.70 |
| Disco | 1.00 | 1.00 | 0.96 | 1.00 | 1.00 | 0.98 |
| FreeJazz | 0.55 | 0.60 | 0.00 | 0.94 | 0.84 | 0.00 |
| FunkJazz | 0.94 | 0.89 | 0.94 | 0.97 | 1.00 | 0.94 |
| FusionJazz | 0.89 | 0.74 | 0.77 | 0.94 | 0.89 | 0.83 |
| Gospel | 1.00 | 0.95 | 0.93 | 0.99 | 0.97 | 0.95 |
| Grunge | 0.97 | 0.91 | 0.97 | 0.98 | 0.95 | 0.98 |
| Hendrix | 1.00 | 0.97 | 0.91 | 1.00 | 1.00 | 0.99 |
| LatinJazz | 0.95 | 0.84 | 0.74 | 0.98 | 0.91 | 0.77 |
| ModalJazz | 0.37 | 0.72 | 0.00 | 0.83 | 0.91 | 0.00 |
| Punk | 0.92 | 0.82 | 0.75 | 0.92 | 0.87 | 0.98 |
| Reggae | 0.94 | 0.61 | 0.41 | 0.97 | 0.41 | 0.77 |
| Rock | 0.96 | 0.96 | 0.95 | 0.96 | 1.00 | 0.99 |
| Rockabilly | 0.98 | 1.00 | 0.98 | 0.98 | 1.00 | 0.99 |
| Shadows | 0.93 | 1.00 |  n/a | 1.00 | 1.00 |  n/a |
| SpeedMetal | 0.95 | 0.96 | 0.96 | 0.98 | 0.95 | 0.95 |
| SwingJazz | 0.79 | 0.58 | 0.91 | 0.97 | 0.54 | 0.83 |
| Zeppelin | 0.99 | 0.76 | 0.78 | 0.99 | 0.98 | 0.94 |
| **Mean** | **0.854** | **0.800** | **0.719** | **0.954** | **0.866** | **0.791** |
Also (not graded): toms 0.523 / 0.666, cymbals 0.720 / 0.777 (mix / drum-only). Pooled over all onsets (logs/04_pooled.log), full mix:
kick F 0.848, snare 0.701 (recall 0.596), hi-hat 0.850. The track-average hi-hat is dragged down by jazz: CoolJazz 82 reference hits, 2 found;
ModalJazz 177, 0 found; FreeJazz 7, 0 found. Snare in the mix misses hits (recall 0.60 pooled). No threshold tuning was done.

## Timing, 4-minute song (Rock mix tiled to 240 s), 32 logical processors (logs/03_parity_timing.log)
- Features (load, resample, STFT, filterbank): 0.267 s. onnxruntime CPU model run: median 0.474 s of 5 (first 0.441 s); 1 thread 1.256 s, 4 threads 0.814 s, 8 threads 0.580 s.
- PyTorch CPU: 3.514 s. Peak picking in Python: 0.004 s. Total about 0.75 s with default threads.

## Front end (audio.py in the port), to rebuild in Eiffel
- Mono (channel mean), resample to 44,100 Hz, no amplitude normalization. 100 frames per second: hop 441 samples.
- STFT: n_fft 2048, np.hanning(2048) (symmetric), center=True with zero padding, magnitude, keep the lowest 1,024 bins.
- Filterbank: log-spaced triangles, 12 per octave, centers from 20 Hz upward (20 x 2^(k/12)) to 20,000 Hz, each snapped to the nearest FFT bin
  (bin spacing 21.5 Hz), duplicate bins dropped; 84 triangular filters, each normalized to sum 1 (`_create_madmom_filterbank`).
- Log: log10(1 + filtered magnitude). Output frames x 84 x 1. The port notes its features differ from madmom's (MSE 0.001785, max 0.976).
- Network: 2 conv blocks (3x3 conv, ReLU, batch norm eps 1e-3, twice; 32 then 64 channels; max-pool 1x3 over frequency "same" padded; dropout) ->
  frames x 640 -> 3 bidirectional GRU layers of 60 -> Linear 5 -> sigmoid. No context layer (context_frames is 1). Output length = input length, 100 per second.
- Classes, in model output order: index 0 to 4 = MIDI 35 kick, 38 snare, 47 toms, 42 hi-hat, 49 cymbals (`LABELS_5`; the port gives no names; 49 is crash and ride together).
  So: kick = 0, snare = 1, toms = 2, hi-hat = 3, cymbals = 4. Eval mapping: MDB KD to 35, SD to 38, HH to 42, TT to 47, CY to 49; OT ignored.
- Peak picking (port's re-implementation of madmom NotePeakPickingProcessor), per class, fps 100: thresholds 0.22, 0.24, 0.32, 0.22, 0.30 (class order above);
  subtract a moving average (10 frames before, 1 after, edge padded), floor at 0, keep frames that equal the local maximum (2 before, 1 after) and are at least the
  threshold, merge peaks within 2 frames keeping the highest. Onset time = frame / 100.

## Licenses (as stated in their own files)
- ADTOF original: MZehren/ADTOF README.md lines 7-8: "The content of this repository is licensed under a Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License". GitHub's API reports license "Other".
- Port: no LICENSE file (git ls-files), no license field in pyproject.toml, no license text in its README; GitHub API license null. The bundled weights are converted from the original's, so
  the original's CC BY-NC-SA terms are the only terms stated; the port's own code is unlicensed (all rights reserved by default).
- MDB Drums: README.md "The audio and annotation files are published under a Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License."
- Consequence for an MIT library: ADTOF weights are non-commercial and share-alike; use as an optional user-downloaded model, never bundled.

## Problems
- First export failed: my dummy input used 168 bins; the front end gives 84 (run 1 in 01_export.log was overwritten by the corrected run).
- First evaluation run skipped full mixes (my file-name slice bug); fixed, rerun; the logs hold the rerun.
- Tiling one 13-second track to 4 minutes tests speed, not accuracy. GPU not tried (S6 covers the provider; the model's GRU ops are standard).
