# Spike S4: beat and bar finder (Beat This!): RESULT (2026-11-28)

**Verdict: PASS on all four marks, with one real defect to carry forward.** Eiffel computes the model input
(decimation, spectrum, mel, log), runs `beat_this.onnx` on the RTX 5070 Ti through the TensorRT-RTX plug-in,
and picks the peaks. Its beats and downbeats match the official `beat_this` Python package (processor) on the
23 MDB Drums mixes: pooled 99.25 percent of beats and 99.16 percent of downbeats (in the other direction 99.50 and 98.93)
within 20 milliseconds. A 4-minute song takes 0.64 to 0.68 seconds, decode excluded. Under a 0.85 to 1.15 tempo drift
no downbeat moved by a whole beat on either song.
**The defect:** the ONNX graph takes exactly 1500 frames (29.8 seconds of audio). Pieces shorter than 1489 frames
must be zero-padded, and that changes the answer. Five of the six short mixes fall under 98 percent on their own (table below);
the pooled mark passes only because the other 17 mixes match at 99.9 to 100 percent. **The jazz drift file kept its beats
(F 0.952) but its downbeats fragmented (precision 0.667)**; see the drift section.

## Setup (logs/00_setup_versions.log, 00_ort_version.log, 00_gpu_free_memory.log, 00_build.log)
- Official code: github.com/CPJKU/beat_this commit `b95c8ab0c58c2d9fcfd40508ae8dffbc05ac4f5c` (2026-05-28), MIT for code and weights
  (its README line 354). Checkpoint `final0` SHA-256 8c328b45...8331, loaded by the official loader with `weights_only=True`.
- Model: musetric/beat-this-onnx @25308706, `beat_this.onnx` SHA-256 1337dc6c...b9e55 (verified), `mel-filterbank.bin` 1ee975d9...4533 (fetched
  from the same commit; was not in the models folder).
- Python venv under scratchpad `s4\venv`: torch 2.10.0+cu128, torchaudio 2.10.0+cu128, numpy 2.4.0, soxr 1.1.0 (wheel SHA-256 6ae2a174...f092),
  rotary_embedding_torch 0.6.4 (wheel read first, 291 lines, no I/O). Reference ran on the processor.
- onnxruntime 1.32.0.20261112.3.fab30a4 beside the exe; plug-in TensorRT-RTX-EP-ABI v0.5.0 cu13; GPU only, processor fallback disabled,
  `windows`=1 and `frames`=1500 pinned. Card: driver 621.14, 2,437 MiB free when the runs started (other programs hold the rest).
- Code (this folder): `s4_audio_in.e`, `s4_features.e` (decimator, FFT, mel, inline C), `s4_tracker.e` (session, chunking), `s4_peaks.e`,
  `s4_drift.e` (variable-speed driver on the unchanged S1 `S1_STRETCHER` and `S1_ANALYZER`), `s4_app.e`; scripts `ref_beats.py`,
  `compare_features.py`, `compare_beats.py`, `drift_eval.py`, `mdb_eval.py`, `short_check.py`, `warp_wav.py`, `analyze_resampler.py`, `bar_lengths.py`.
  `ec.sh check` passed, then `ec.sh test` built F_code (logs/00_check2.log, 00_build.log).

## The feature contract, verified against the official source
Confirmed: 22,050 Hz; mean of the channels (float64, from 16-bit integers divided by 32768); FFT 1024, hop 441, periodic Hann, `center=True`
reflect padding (frames = 1 + samples / 441); 128 mel bins, f_min 30, f_max 11000, slaney scale, no area norm (the shipped filterbank is torchaudio's
own `MelScale.fb`); magnitude (power 1); `log1p(1000 x)`; chunk 1500, border 6, `keep_first`, last chunk shifted to end at the piece end.
Corrections and additions:
1. **Normalization is by sqrt(n_fft) = 32**, because torchaudio's `normalized="frame_length"` maps to `torch.stft(normalized=True)`. It is not the window energy
   (sqrt(384) = 19.6). The recorded contract was right; the number is now measured (A column below).
2. **The official resampler is soxr** (`soxr.resample`, default high-quality setting), applied only when the rate is not 22,050. Its low-pass rolls off
   between about 10.4 and 10.95 kHz (logs/04_resampler_gain.log), and the top mel bin (127) reaches 11 kHz, so that bin is where any other resampler shows.
3. **Short pieces:** `split_piece` builds one chunk of (6 + frames + 6) frames when the piece has at most 1488 frames, and the official run uses it at that length.
   The ONNX graph cannot: it contains a constant Reshape to 192,000 values (1500 x 128). The error on the processor is
   `input shape {1,667,128}, requested shape {192000}` (the first run of `short_check.py`; the model card's symbolic `frames` is not a working dimension).
4. **Minimal peak picking** (read in `postprocessor.py`): logit above 0, maximum within plus or minus 3 frames (kernel 7), peaks at most 1 frame apart merged by
   their running mean, frames / 50, each downbeat moved to the nearest beat, repeated downbeats dropped. Ported to `S4_PEAKS`.
5. `beat_this_cli` and the DBN need `madmom`; not installed, not tested.

## Mark 1: feature parity on 3 tracks (logs/03_compare_features.log)
Largest absolute difference of the log-mel, against the official torchaudio output. **A** = Eiffel STFT and mel on the official soxr 22,050 Hz signal
(no resampler difference). **B** = the whole Eiffel front end with its own decimator. Sample counts and frame counts match exactly.
| Track | Frames | Reference peak | A difference | A percent of peak | B difference | B percent of peak | B mean difference |
|---|---|---|---|---|---|---|---|
| 80sRock | 1846 | 8.0682 | 0.000061 | 0.0008 | 0.067276 | 0.834 | 0.000260 |
| SwingJazz | 4476 | 7.6541 | 0.000061 | 0.0008 | 0.062715 | 0.819 | 0.000163 |
| Rock | 655 | 7.9791 | 0.000206 | 0.0026 | 0.046761 | 0.586 | 0.000194 |
The spectrum, mel and log code is exact to float precision. **All of B's difference is the resampler**, and it sits in mel bin 127 (worst frame and bin printed in the log).
The mark (at most 1 percent) passes in both forms. Caution: the decimator (Kaiser window, 381 taps, beta 11.2, centered at 10,550 Hz) was fitted to soxr's gain curve
measured on 80sRock; the other two tracks were not used in the fit. Earlier settings failed: 329 taps gave 1.12, 1.09 and 0.76 percent; 601 taps gave 6.5, 7.0 and 5.0 percent
(too steep; soxr's stopband is gradual).

## Mark 2: output parity, 23 MDB mixes plus the 4-minute file (logs/05_batch_gpu.log, 06_compare_beats.log)
Match = a time in the other list within 20 milliseconds. Recall is over the official list, precision over the Eiffel list. Columns: beats recall/precision, downbeats recall/precision.
| Group | Beats | Downbeats |
|---|---|---|
| 17 mixes of 1489 frames or more, pooled | 2152 of 2152 (100.00 percent), 2152 of 2152 | 769 of 770 (99.87), 769 of 769 (100.00) |
| All 23 mixes, pooled | 2383 of 2401 (99.25), 2383 of 2395 (99.50) | 830 of 837 (99.16), 830 of 839 (98.93) |
| 4-minute joined file | 392 of 392, 392 of 392 | 112 of 112, 112 of 112 |
The 17 long mixes: every row 100/100 for beats and downbeats except BebopJazz downbeat recall 99.0 (101 found, 102 official). The six short mixes (fewer than 1489 frames):
| Track | Frames | Beats | Downbeats | Largest beat logit difference |
|---|---|---|---|---|
| Punk | 1439 | 100/100 | 100/100 | 4.98 |
| Rockabilly | 1298 | 97.9/97.9 | 91.7/91.7 | 5.69 |
| Hendrix | 993 | 90.9/90.9 | 88.9/88.9 | 6.60 |
| Reggae | 874 | 90.6/90.6 | 100/53.3 | 6.39 |
| Rock | 655 | 92.0/95.8 | 85.7/100 | 8.65 |
| Zeppelin | 874 | 76.9/88.2 | 76.9/100 | 5.20 |
On the 17 long mixes the largest logit difference is 0.03 to 0.32 (GPU numerics plus the resampler; a few sign flips that never moved a peak).
**Cause of the short-piece loss, measured (logs/07_short_check.log):** the same zero-padded input run on the processor with Python onnxruntime gives the same
beat lists as the GPU run (Rock 92.0/95.8, Zeppelin 76.9/88.2), so it is the padding, not Eiffel or the GPU. Filling by repeating the piece instead of zeros was no better
(Hendrix and Rockabilly improved on one side and worsened on the other; Zeppelin unchanged). It is one data set; I did not try other fills.
Against the human annotations that ship with MDB (logs/12_mdb_annotations.log), mean F at 70 milliseconds: Eiffel beats 0.925, downbeats 0.865; official 0.922 and 0.869.
Downbeat F is 0.95 or better on 14 of 23 tracks and under 0.70 on five (FreeJazz 0.242, SpeedMetal 0.291, LatinJazz 0.632, ModalJazz 0.667, Reggae 0.696).

## Mark 3: tempo drift (logs/08 to 16)
Driver: `S4_DRIFT` cuts the track into 2-second blocks and runs each through the S1 WSOLA stretcher at speed 1 + 0.15 sin(2 pi t / 30 s) (0.851 to 1.149), joined end to end;
the map from input to output position is written at every block edge and is linear inside a block. Ground truth: the official beats of the unstretched track mapped through it.
Tolerance 70 milliseconds, greedy one-to-one match. The Eiffel pipeline and the official package give identical numbers on both files.
| File | Beat F (precision / recall) | Downbeat F (precision / recall) | Truth downbeats found within 70 ms | Whole-beat shifts |
|---|---|---|---|---|
| 80sRock (rock), 18 blocks | 0.992 (1.000 / 0.985), 65 of 66 | 1.000 (1.000 / 1.000), 17 of 17 | 17 of 17 | 0 |
| SwingJazz (jazz), 45 blocks | 0.952 (1.000 / 0.909), 149 of 164 | 0.776 (0.667 / 0.927), 57 found, 41 true | 38 of 41 | 0 |
Both meet beat F of at least 0.90 and no downbeat is a whole beat off (a nearest detected downbeat 0.6 to 1.4 beats away: none). **The jazz bars fragment, though:**
beats per bar (official on the file) were 4 for all 40 bars before stretching, and after: {1: 4, 2: 32, 3: 4, 4: 15, 6: 1} (logs/13_bar_lengths.log); the rock file stayed 16 bars of 4.
The one truth downbeat at 1.97 beats from any detection is a missed one, not a shift. Controls (logs/16_controls_eval.log) separate the cause:
the same driver at constant speed 1 reproduced the unstretched result exactly (beat F 1.000, downbeat F 1.000), so the block seams do no harm; a plain resampling of the time axis with the same map
(Python, cubic interpolation, pitch moves) gave the same jazz pattern (beat F 0.962, downbeat F 0.796, precision 0.661, recall 1.000), and rock 0.992 / 0.971. So the jazz problem comes from the drift itself
meeting minimal peak picking, not from stretcher artifacts. The DBN post-processing (which holds one tempo) was not run. Two songs only.

## Mark 4: time, 4-minute song (243.8 seconds, 10,751,806 frames; logs/17_timing_long.log, 05_batch_gpu.log)
| Stage | Seconds |
|---|---|
| Decode (AUDIO_DECODER, 16-bit to mono float) | 0.20 to 0.21 |
| **Steady, decoded audio to beat list** (15 later runs in 5 launches) | **0.640 to 0.675** (decimate about 0.41, mel 0.095 to 0.11, model 9 windows 0.133, peaks 0.0025) |
| First run in a process | 0.65 to 0.75 |
| Session build, first load, no cache | 5.9 to 6.7 (5 launches) |
| Session build with the runtime cache (`nv_runtime_cache_path`), empty then filled | 6.0, then 3.7 and 3.8 |
| Official package on the processor, same file (logs/01_ref_official.log) | 3.32 (model 3.09) |
The decimator dominates (scalar double loop, 381 taps); a float or vectorized version is untried. The model costs 15 milliseconds per window. GPU engine build is 6 seconds, not the 17 seconds of Demucs.

## Library gaps (nothing under D:\prod was edited)
- **FFT: none in the fleet.** Searched the `.e` sources of simple_audio, simple_math, simple_linalg, simple_tensor, simple_speech, simple_nn, simple_ml, simple_voice, simple_codec, simple_ffmpeg, simple_stb and others for fft, stft,
  mel and resample (these searches were not saved to a log). The spike carries a radix-2 complex FFT of 1024 in inline C (`c_log_mel`).
- **Resampler: none usable.** The only one found is `simple_speech/src/wav_reader.e` (lines 185-199): nearest-neighbor with no low-pass, which aliases. A proper rational polyphase resampler (Kaiser, quality settings, any rate) belongs in simple_audio; this spike has only the factor-two case at 44,100 Hz and refuses other rates.
- simple_audio: float decode and a bulk "decode to mono float" (as S2 found); a mel-spectrogram class (centered reflect frames, slaney filterbank built in code instead of a shipped file) belongs beside the FFT.
- simple_onnx: everything S2 listed (plug-in provider, persistent sessions, tensor from pointer, output pointer, cache option) plus `AddFreeDimensionOverrideByName` as a named option.
- A chunk-with-border helper (`split_piece` and `aggregate_prediction`, about 40 lines of C here) is generic enough for simple_onnx.

## Decisions for Larry
1. Pieces under 29.8 seconds: accept the padding loss, or re-export the graph from the MIT checkpoint and code with a dynamic length (not attempted).
2. Drifting jazz bars: try the official DBN (needs madmom or an Eiffel port) before relying on bar lines for loops on tempo-drifting music.
3. Write the rational resampler and FFT as simple_* library code; no library in the fleet offers either.

## Problems hit
1. One compile error: `rounded_64` does not exist on REAL_64 (VEEN); recorded with `oracle-cli learn gotcha`. Two more entries recorded (the 1500-frame graph; normalization and resampler facts).
2. The decimator needed three tries (above); the first two builds were measured with `compare_features.py` before moving on.
3. `python` in Git Bash is not the venv; the venv's `torch` is in the user site, so `python -I` cannot import it (S2 found the same). My scripts ran without `-I`; downloaded code (beat_this, the two wheels) was read first, and the beat_this package was copied to `s4\pkg` and imported from there.
4. A heredoc with apostrophe-quoted Eiffel comments broke in Bash once; the tracker was written with the Write tool.
5. A shell word-splitting slip (path with a space) made one reference run fail; rerun, no effect on results.
6. Not done: the DBN, rates other than 44,100 Hz, other platforms, real-song listening, more than two drift songs, tuning other peak settings. The WAVs, reference outputs and Eiffel outputs are in the scratchpad `s4\` folder, not in D:\prod.
