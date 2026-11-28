# Spike S2: whole-song drum stems on the GPU: RESULT (2026-11-28)

**Verdict: PASS on all three marks.** Eiffel separates the drums from a whole song with the HT-Demucs drums model
on the RTX 5070 Ti through the TensorRT-RTX plug-in. A 243.8-second song takes 2.37 to 2.39 seconds
(steady) against a 30-second limit, about 100 times faster than real time. The stem matches infer.py's processor
stem on all 23 MDB Drums mixes (signal-to-difference 50.8 to 70.2 decibels). One track, CoolJazz, misses the
"largest difference at most 1 percent of peak" form of the correctness mark (1.06 percent) and passes the
alternative "at least 40 decibels" form; both numbers are in the table. Segment joins add no clicks.

## Setup
- Card: GeForce RTX 5070 Ti, driver 621.14, 16,303 MiB. Free memory when the runs started: 2,460 MiB
  (batch) and 2,588 MiB (4-minute runs) (logs/00_gpu_free_memory.log, first line of each run log).
  Other programs held about 13.5 GB; both runs fit.
- onnxruntime 1.32.0.20261112.3.fab30a4 (logs/00_ort_version.log), beside the exe.
  Plug-in TensorRT-RTX-EP-ABI v0.5.0 cu13 (S6 pinned it). Model htdemucs_ft_drums.onnx (S6 pinned it).
- Code: `s2_app.e` (driver), `s2_separator.e` (session, segmenting, overlap-add, inline C),
  `s2_pcm.e` (decode with AUDIO_DECODER, write with AUDIO_BUFFER). Built with `ec.sh test` into F_code (logs/00_build.log);
  `ec.sh check` passed first. Void safety all, SCOOP, contracts on.
- Segmenting copies infer.py exactly: segment 343,980 samples, overlap a quarter (85,995), stride 257,985,
  linear fade in and out (numpy `linspace` values), last segment zero-padded, window cut to the real length,
  float32 weighted sum, weight floored at 1e-8, then division.
- Test files:
  - 23 MDB Drums full mixes (44.1 kHz, 16-bit stereo), reference stems from S7 (infer.py, processor).
  - 4-minute song: **joined end to end**, not looped: Disco + CoolJazz + Reggae = 10,751,806 frames =
    243.805 s (logs/00_make_long.log, `make_long.py`). Reference: infer.py on the processor, 74.8 s (logs/11_ref_long.log).
- Time measured inside the program, from decoded audio in memory to the finished stem, before the WAV write.

## Correctness (logs/02_compare_batch.log, `compare.py`)
Largest absolute difference as a percentage of the reference peak, and signal-to-difference ratio in decibels.
The sample counts match the input on every track (compare.py would print LENGTH MISMATCH otherwise).

| Track | Frames | Max diff % of peak | Ratio dB |
|---|---|---|---|
| 80sRock | 1,628,160 | 0.096 | 68.7 |
| Beatles | 1,604,072 | 0.081 | 68.3 |
| BebopJazz | 4,540,496 | 0.191 | 58.7 |
| Britpop | 1,622,389 | 0.179 | 64.5 |
| CoolJazz | 4,478,906 | **1.060** | 50.8 |
| Country1 | 1,532,160 | 0.096 | 69.3 |
| Disco | 5,502,796 | 0.061 | 67.7 |
| FreeJazz | 4,600,605 | 0.266 | 57.0 |
| FunkJazz | 2,177,937 | 0.086 | 64.4 |
| FusionJazz | 4,894,465 | 0.090 | 67.8 |
| Gospel | 3,340,015 | 0.068 | 67.0 |
| Grunge | 1,845,768 | 0.083 | 70.2 |
| Hendrix | 875,118 | 0.081 | 69.7 |
| LatinJazz | 2,953,192 | 0.090 | 62.8 |
| ModalJazz | 4,576,639 | 0.193 | 61.1 |
| Punk | 1,268,428 | 0.063 | 67.0 |
| Reggae | 770,104 | 0.045 | 68.9 |
| Rock | 577,320 | 0.073 | 65.7 |
| Rockabilly | 1,144,358 | 0.077 | 68.3 |
| Shadows | 1,476,953 | 0.113 | 65.7 |
| SpeedMetal | 1,587,968 | 0.071 | 68.5 |
| SwingJazz | 3,947,520 | 0.064 | 63.9 |
| Zeppelin | 770,649 | 0.071 | 68.5 |
| **4-minute joined song** | 10,751,806 | 0.175 | 66.0 |

Summary line: `TRACKS 23 worst maxdiff % of peak 1.0597, worst SDR 50.8 dB, best SDR 70.2 dB`.
Notes:
- The WAV writer (AUDIO_BUFFER) holds 32-bit integers in -1 to 1 and the contract rejects values outside it, so
  the stem is clamped on write. Only Gospel exceeds 1 (peak 1.040, 5 samples clamped); compare.py clamps the
  reference the same way before comparing, so that row compares like with like.
- CoolJazz is a quiet track (reference peak 0.277), so a 2.9e-3 absolute difference reads as 1.06 percent of peak.
  Its ratio of 50.8 dB is well past 40. I read the mark's "or" as met; Larry may judge the first form strictly.

## Join check (logs/02_compare_batch.log, logs/12_compare_long.log)
Largest sample-to-sample jump (largest over both channels) within 64 samples of each overlap-zone edge
(start and end of each of the segment overlaps), against the same measure elsewhere.

| Signal | Joins checked | Jump near joins | Jump elsewhere | Ratio |
|---|---|---|---|---|
| 4-minute stem, Eiffel | 82 | 0.3407 | 0.9532 | 0.36 |
| 4-minute stem, reference | 82 | 0.3408 | 0.9533 | 0.36 |

Across the 23 tracks the near-join jump is below the elsewhere jump on every track (ratios 0.02 to 0.78, the
Eiffel and reference ratios agree to two decimals on every track). So the trapezoid join creates no click. The
join check cannot tell a click from a loud transient that happens to fall at a join; the match with the reference
(which has identical joins) is the stronger evidence.

## Timing
4-minute song, 42 segments each, F_code, GPU only (processor fallback disabled).

| Measure | Seconds | Source |
|---|---|---|
| Steady separation, decode excluded | 2.37, 2.39, 2.38 (3 further runs, same process) | logs/03 |
| First separation in a process | 2.64 (first segment 0.30 against 0.05 for later ones) | logs/03 |
| Decode of the 4-minute file (AUDIO_DECODER) | 0.20 to 0.63 | logs/03 to 10 |
| WAV write (int32 conversion plus save) | 0.07 to 0.09 | logs/03 |
| Processor reference (infer.py) | 74.8 | logs/11 |
| Limit | 30 | plan |

Decode plus steady separation plus write is under 3 seconds. Per-track (23 mixes, one process) the separation took
about 0.9 seconds per 100 seconds of audio (for example BebopJazz, 103.0 s of audio in 0.94 s; logs/01).

First load (session build, which includes the engine build):
- Without a cache: 20.7 s (logs/01), 19.6 (logs/03), 17.2 (logs/07), 16.9 (logs/08). **One launch took 57.4 s (logs/04);
  I did not find the cause** and never reproduced it in four further launches.
- Runtime cache (provider option `nv_runtime_cache_path=<dir>`, found as a string in the plug-in DLL; the zip
  holds no option documentation, only a README with links): first launch with an empty directory 16.7 s
  (logs/05, writes a 11.8 MB file), later launches **9.6 s, 10.4 s, 10.7 s** (logs/06, 09, 10). That is about 7 to 10 seconds
  saved, a cut of roughly 40 percent, not an instant load. The steady run is unchanged (2.2 to 2.4 s).
- I did not try the EPContext route (`ep.context_enable`, `nv_ep_context_file_path`), which the DLL strings suggest
  can store the built engine; it may cut the remaining 10 seconds. Untested.
- Free memory was constant (2,588 MiB) before every launch; the process did not fail for lack of it.

## What simple_onnx and simple_audio need to become library code
simple_onnx:
- The plug-in provider path from S6 (SetDllDirectoryW, register library, list devices, append V2 with provider
  options, strict no-fallback config) as Eiffel features, with `nv_runtime_cache_path` as a named option.
- Session handles that survive across calls, an input tensor from a MANAGED_POINTER of floats, and the output
  as a pointer, so a caller does not need its own C. This spike keeps raw `OrtSession` pointers in a slots array.
- A reported provider name and load time. The segment loop and window then live in a simple_drums class
  (`S2_SEPARATOR` is the start of it) or a generic "chunked run with overlap-add" helper in simple_onnx.
- IO binding or preallocated output tensors would avoid one copy per segment; not needed for the speed mark.

simple_audio:
- AUDIO_DECODER hands out 16-bit integer chunks only; a float output (or a bulk "decode all to planar float")
  would remove my conversion routine. Rate and channel conversion is not offered: this spike refuses anything
  other than 44.1 kHz mono or stereo. A resampler is needed for ordinary songs.
- AUDIO_BUFFER cannot write floats or values beyond 1 (contract), so stems clamp. A float WAV writer
  (32-bit IEEE, format 3) is the fix; S7 wrote float WAV through soundfile.
- `read_chunk` returns Void both at the end and on a decode error; only `last_error` tells them apart.

## Problems hit
1. `separate` is an Eiffel keyword (SCOOP); the first `ec.sh check` failed with a syntax error at `a_sep.separate`. Renamed
   `extract_drums`; recorded with `oracle-cli learn gotcha`.
2. numpy was missing from the default python; the s3 venv was used for scripts, and `python -I` ignored that venv's
   packages, so scripts ran without -I (the scripts are my own, not downloaded code).
3. The 57.4-second first load above is unexplained.
4. After the build, the ONNX Runtime DLLs were copied beside the exe by hand (the known F_code gotcha).
5. Not done: no Linux or macOS run, no longer songs than 4 minutes, no test of 8-bit or compressed inputs
   (the decoder supports MP3 and others; only WAV was tried).

WAV outputs are under the scratchpad's `s2\` folder (out, long\out, longref), not in D:\prod.
