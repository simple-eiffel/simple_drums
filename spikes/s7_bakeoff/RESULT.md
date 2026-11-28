# Spike S7: transcription bake-off: RESULT (2026-11-28)

**Verdict: FAIL as written. No candidate reaches 0.80 on kick, snare and hi-hat together.**
Best overall: ADTOF on Demucs drums stems (kick 0.919, snare 0.844, hi-hat 0.797: misses hi-hat by 0.003).
Best among openly licensed: Magenta Onsets and Frames Drums on Demucs stems (0.908, 0.7996, 0.686).
Test set, rule and score are S3's: MDB Drums, 23 full mixes, mean per-track F-measure, 50 ms, `mir_eval.onset.f_measure`;
tracks with no reference hits of a class are left out (snare n=22, hi-hat n=20). Published thresholds, no tuning (see the last section).

## Results (logs/08, 07, 12)
| Candidate (full mix in) | Kick | Snare | Hi-hat | Pooled F (K / S / H) | Jazz mean F (K / S / H) | Weights license |
|---|---|---|---|---|---|---|
| S3 reference: ADTOF on the mix | 0.854 | 0.800 | 0.719 | 0.848 / 0.701 / 0.850 | n/a | CC BY-NC-SA 4.0 |
| 1. Demucs drums stem, then ADTOF | **0.919** | **0.844** | 0.797 | 0.936 / 0.772 / 0.857 | 0.752 / 0.690 / 0.328 | CC BY-NC-SA 4.0 (ADTOF); MIT (Demucs) |
| 3a. Demucs stem, then Magenta OaF Drums | 0.908 | 0.7996 | 0.686 | 0.914 / 0.772 / 0.766 | 0.794 / 0.744 / 0.580 | Apache-2.0 code; checkpoint license not stated |
| 3b. Omnizart drum model on the mix | 0.814 | 0.687 | 0.690 | 0.741 / 0.586 / 0.670 | 0.524 / 0.458 / 0.407 | MIT |
| 2. D-Composer | not run | | | | | code MIT; no weights released |
Jazz = CoolJazz, ModalJazz, FreeJazz, SwingJazz (4 tracks each). Hi-hat per jazz track, ADTOF / Magenta / Omnizart:
CoolJazz 0.61 / 0.65 / 0.41; ModalJazz 0.01 / 0.76 / 0.62; FreeJazz 0.00 / 0.18 / 0.03; SwingJazz 0.69 / 0.73 / 0.57.
Demucs-then-ADTOF beats ADTOF on the mix on all three: +0.065 kick, +0.044 snare, +0.078 hi-hat. Its hi-hat misses come from ModalJazz and FreeJazz (near 0).
Magenta finds ModalJazz hi-hat where ADTOF does not (0.76 against 0.01), but is worse on some rock tracks (80sRock snare 0.33 against 0.85). The two fail differently; an ensemble was not tried.

## Candidate 1: ADTOF on Demucs drums stems
- `separate.py` runs each mix through `htdemucs_ft_drums.onnx` (S6's model, `infer.py` read first: numpy plus onnxruntime, chunked overlap-add) on the processor
  and keeps only the drums row. `evaluate_stems.py` then runs S3's ADTOF front end, model and peak picker (published thresholds 0.22, 0.24, 0.32, 0.22, 0.30) on the stems.
- Parity (logs/08): PyTorch against onnxruntime 1.32 CPU on all 23 stems: worst difference 0.0043 percent of peak (mark 1 percent); peak-picked onsets identical on 23 of 23. PASS.
  The ONNX export itself is S3's (`adtof_frame_rnn.onnx`); nothing new was exported.
- Licenses as stated in their own files: ADTOF `MZehren/ADTOF` README.md lines 7-8 "licensed under a Creative Commons Attribution-NonCommercial-ShareAlike 4.0
  International License"; the port has no LICENSE file (S3). Demucs ONNX card README.md: front matter `license: mit`, and "This repo is **MIT-licensed**, matching the original HT-Demucs" (logs/17).
  So the Demucs stage can ship; the ADTOF stage stays an optional download (Larry, 2026-11-28).

## Candidate 2: D-Composer (arXiv 2610.22535): skipped, no weights
Code: github.com/oreillyp/dcomposer, `LICENSE` begins "MIT License / Copyright (c) 2026 Patrick O'Reilly". README.md: "**At this time, we do not provide model weights or private one-shot training data.**"
The `pretrained/` folder holds only `tokenizer`. Reason given (README, Model Weights): the training one-shots come from royalty-free commercial libraries whose licenses prohibit redistribution in "repackaged" form.
Training it ourselves needs those one-shots. Nothing to run (logs/02). Worth rechecking if the authors release weights.

## Candidate 3: openly licensed transcribers (two tested, as allowed)
- **Magenta Onsets and Frames Drums** (github.com/magenta/magenta @ c15687eb, trained on E-GMD). Repo `LICENSE`: "Apache License Version 2.0". Checkpoint `e-gmd_checkpoint.zip`
  (SHA-256 09765ae0...2c0, 25.7 MB) from storage.googleapis.com/magentadata, no registration. The zip holds no license file; the README links it without a license; E-GMD's page says CC BY 4.0
  for the dataset. So the checkpoint's own license is unstated: confirm before bundling. Run with magenta's own `transcribe` code (`--config=drums`, default thresholds 0.5) on the Demucs stems,
  because it was trained on isolated drums. Needed a Python 3.10 venv with tensorflow-cpu 2.15.1, tf_slim, tensorflow-probability, librosa 0.8.1, plus two shims in `run_magenta.py`
  (numpy aliases for librosa; TensorFlow 2.15 looks for `tf_keras.legacy_tf_layers`, which tf_keras 2.15.0 ships as `tf_keras.src.legacy_tf_layers`). The magenta package `__init__` is bypassed. Output pitches (logs/12): 36 kick, 38 snare, 46 hi-hat group, 48/49/51/53 others.
  Result 0.908 / 0.7996 / 0.686: fails hi-hat. **ONNX export not attempted**: it did not score well, and the checkpoint is a TensorFlow 1 estimator graph.
- **Omnizart drum model** (github.com/Music-and-Culture-Technology-Lab/omnizart @ bcd8cb44). `LICENSE`: "MIT License / Copyright (c) 2020 MCTLab". Weights: the project's own
  release `checkpoints-20211001`, asset `drum_keras@model.onnx` (31 MB, SHA-256 b6a2fd48...e3f), downloaded without registration; the release carries no separate license, so the repo's MIT is the only stated term.
  It is already ONNX, so no export was needed. It predicts only 3 classes on a beat grid of 8 mini-beats per beat (madmom beat tracking), which caps timing precision. `run_omnizart.py`
  copies omnizart's own feature, model and peak-picking code (spleeter audio loader replaced by librosa, beat jobs run in sequence, omnizart's own numpy monkeypatch for madmom 0.16.1); it was not run through omnizart's command line.
  Result 0.814 / 0.687 / 0.690: fails snare and hi-hat.
- **Separate-and-Detect** (ddman1101/Separate-and-Detect on Hugging Face): card says `license: mit`; checkpoints are 5.4 GB each (diffusion separator, plus a fixed onset detector run in a separate conda environment with madmom).
  Not tested: over the two-candidate limit, and too large and too slow to be a default. Its repository could not be located on GitHub from here (logs/03).
- **Noise-to-Notes** (arXiv 2509.21739): no code or weights link found in the paper's full text or by search. Not tested.
- **MuScriptor**: CC BY-NC 4.0 per the plan; not tested.

## Candidate 4: LarsNet: not run
README.md: pretrained checkpoints (562 MB, Google Drive) "licensed under CC BY NC 4.0"; the repository has no LICENSE file (404). Non-commercial weights could not be a default,
and ADTOF behind it would be non-commercial as well, so the run was not worth the time. License recorded only (logs/10).

## Timing, 4-minute song, processor only, 32 logical processors (logs/14, 15, 16)
| Pipeline | Time | Breakdown |
|---|---|---|
| Demucs, then ADTOF | 77.6 s | Demucs 76.4 s; ADTOF features 0.75 s; ADTOF ONNX 0.44 s; picking 0.004 s |
| Demucs, then Magenta | about 99 s | Demucs 76.4 s plus Magenta 22.9 s (whole process, including loading TensorFlow, on a 240 s tiled stem) |
| Omnizart alone | 91.3 s | beat tracking 73.8 s (three madmom jobs in sequence; omnizart runs them in parallel); CQT 1.2 s; model 16.3 s |
Demucs with the TensorRT for RTX provider took about 2 s for 4 minutes in S6, which would bring the first pipeline near 4 s. Not re-measured here.
Tiled audio tests speed, not accuracy. The 23-track Demucs pass (logs/01) ran at 0.395 s per audio second while other jobs shared the processor.

## Tuned thresholds: TUNED ON TEST, NOT ADMISSIBLE (logs/13)
One class at a time, ADTOF on the Demucs stems: kick best 0.9194 (published 0.22); snare best 0.8538 (at 0.12); hi-hat best 0.7975 (at 0.32, against 0.7967 published).
Tuning does not lift hi-hat to 0.80, so the miss is the jazz tracks, not the threshold.

## Recommendation
- **Default transcriber:** no candidate passes, so nothing is proven. The best default that can be bundled is **Demucs (MIT) then Magenta OaF Drums (Apache-2.0 code)**: it meets kick (0.908), is at the line on snare (0.7996), and misses hi-hat (0.686),
  after Larry confirms the checkpoint's license. It is the better of the open ones on jazz.
- **Optional download for quality:** Demucs then ADTOF (0.919 / 0.844 / 0.797), as already approved.
- Two cheap follow-ups: an ensemble (ADTOF for rock, Magenta where ADTOF finds no hi-hat), and Mel-Band RoFormer drum stems in place of Demucs.

## Decisions for Larry
1. Accept an open default that fails the 0.80 bar on hi-hat, or relax the bar (the plan says the spike "fails only if none reaches 0.80").
2. Whether to ask the Magenta authors, or accept E-GMD's CC BY 4.0 as covering the checkpoint, before bundling it.

## Files
Scripts: `separate.py`, `evaluate_stems.py`, `scorelib.py`, `run_omnizart.py`, `run_magenta.py`, `score_magenta.py`, `tuned_sweep.py`, `time_adtof_pipeline.py`. Logs and per-track JSON: `logs/`.
Downloads and environments (ADTOF stems, venvs, weights): scratchpad `s7\`. Demucs ran on the processor (the Python onnxruntime is the CPU build; the card had 2.4 GB free). Weights were read with `weights_only=True` for ADTOF; the Magenta checkpoint is a TensorFlow graph and was not pickle-loaded.
