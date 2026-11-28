# S5 video: frames held to a slowed audio clock (2026-11-28)

## Verdict

**PASS on the second 50 percent run; the first 50 percent run failed marks 1 and 4 by one stall.**
Media Foundation RGB32 frames, painted through a Cairo surface on the simple_gui canvas and held to
a WASAPI-derived audio clock at 50 percent speed (S1 WSOLA stretch, pitch kept), met all four
pass marks over the whole 150-second source (5 minutes of real time) in `run50b`. The first run
(`run50`) had one 378 millisecond stall with 4 skipped frames (900 to 903). The same code ran again
with only a log column added and had no stall. The cause of the stall is not found (see Problems).
So the mechanism works; a guard against an occasional multi-hundred-millisecond stop of the GUI
thread is still an open item for `simple_video`.

## Setup (all files in `D:\prod\simple_drums\spikes\s5_video\`)

- Test video: `make_video.sh` (ffmpeg): 150 s, 30 fps, 640x360, H.264 with B-frames plus AAC at 48,000 Hz,
  MP4. Top row: 14 blocks of 16x16 pixels hold the frame number, most significant bit first, white = 1.
  Audio: 440 Hz tone plus a 2 kHz click each second. Media is in the scratchpad (`...\scratchpad\s5\s5_test.mp4`).
  Frame 4499 was extracted and its bars read by eye against 4499 = binary 01000110010011: they match.
- Video decode: spike-local `s5_video.h` (inline C through `external "C inline"`, no .c files): Media Foundation
  source reader with video processing on, RGB32, rows flipped when the buffer is bottom-up.
- Audio: `AUDIO_DECODER` (simple_audio) into memory, S1 `S1_STRETCHER`/`S1_ANALYZER` in 5-second blocks before
  playback, `AUDIO_STREAM_SINK` for output. **Clock used: derived**, not reported by the sink: frames submitted minus
  `buffered_frames` (buffer size minus available), mapped back to source time through the block map.
- Paint: `CAIRO_SURFACE` (ARGB32, 948x564 device pixels), `data` written by a nearest-neighbor blit, `mark_dirty`,
  `GUI_CANVAS.present`. The frame number is read back from that surface (`surface.data`, after `flush`) at the block
  centers, not from the decoded buffer.
- Loop: own loop on the main thread, `GUI_APPLICATION.process_events (1)` each turn (not `every`); the timer was not used.
- Window: one window, `GUI_WINDOW` 656x400 logical (1006x656 pixels at scale 1.5), moved with `SetWindowPos`
  (`SWP_NOSIZE|SWP_NOZORDER|SWP_NOACTIVATE`) after `show`, closed by `window.close` when the audio finished.
- Build: `ec.sh check`, then `ec.sh test`, one compile at a time (`logs/build_test2.log`: "Built: EIFGENs/s5_video/F_code/s5_video.exe").
  Run from F_code by `run.sh` (copies the seven simple_cairo runtime DLLs beside the exe). Analysis: `analyze.py`.

## Window behavior (from `logs/run50b_stdout.log`)

```
S5: window found True, rect 40,60 to 1046,716, foreground False
S5: canvas 632x376 logical, scale 1.5, pixels 948x564
S5: playback ended at wall 300.00736450008117 s, 4500 paints, finished True
S5: window at end 40,60 to 1046,716, foreground False
S5: window closed True
```
Left edge 40, right edge 1046, inside the left half (x below 1,280). It was not the foreground window at the start or
the end of any run (`GetForegroundWindow`). It closed itself every time. Not measured: where the window sat for the
instant between `show` and the move.

## Results at 50 percent (150 s source, 300 s of real time)

| Mark | `run50b` (`logs/run50b_analysis.log`) | `run50` (first run) |
|---|---|---|
| 1. Frames 0 to 4499 painted at least once | 4500 of 4500, skipped 0 | 4496 of 4500, skipped 4 (frames 900 to 903) |
| 2. Painted minus expected | `+0: 4500`; worst 0; none more than 1 away | `+0: 4496`; worst 0 |
| 3. Drift slope of (painted frame time minus audio clock) | -1.0e-07 s per s = -0.03 ms over 299.9 s (limit 33.3 ms) | -4.4e-08 s per s = -0.01 ms |
| 4. Paint intervals | median 69.18 ms, p99 74.18 ms, max 87.24 ms, 0 stalls over 100 ms | median 69.05, p99 73.46, max 378.26, **1 stall: 378.3 ms after the paint at wall 59.958 s** |

Other figures, `run50b`: painted frame time minus clock, mean -1.72 ms, min -8.33 ms, max 0.00 ms. Audio clock rate 0.49997 source
seconds per wall second over 26,121 samples; clock sample gaps median 11.0 ms, p99 19.8 ms, max 37.8 ms; no backward steps.
Barcode unreadable 0; barcode differed from the timestamp-derived frame index 0 times. Present call: median 3.19 ms, p99 14.09 ms.
Each source frame lasts 66.7 ms of real time at 50 percent, so the canvas is painted 15 times per real second (30 frames per
second of source time), which is what the median interval shows.

`run50` around the stall (`logs/run50_paint.csv`, `run50_clock.csv`): paint at 59.958 s (frame 899), next paint at 60.336 s
(frame 904); the clock log has no sample between 60.008 s and 60.336 s, so the whole loop stopped while the audio kept playing
(the clock then read 30.16 s, frames 900 to 903 were due and passed).

## Sanity run, 100 percent, 30 s (`logs/run100_analysis.log`)

```
1. frames 0..899 painted at least once: 900 of 900; skipped 0
2. painted minus expected histogram: +0: 900     worst case: +0 frames
3. slope 7.570e-06 s per s; over the 30.0 s run 0.23 ms
4. paint intervals: median 30.83 ms, p99 43.35 ms, max 52.96 ms; stalls over 100 ms: 0
```
Audio clock rate 0.99971. Decode per frame: mean 1.56 ms, p99 7.57 ms, max 20.19 ms.

## Timing

- Video decode per frame (`run50b`, 4,500 frames): mean 1.50 ms, median 1.16, p99 6.94, max 16.11. First frame about 23 ms (smoke run).
  That is 4.5 percent of a 33 ms frame budget at 100 percent speed on one thread.
- Audio decode, 150 s: 3.2 to 3.5 s. S1 stretch plus buffer fill at 0.5, 150 s: **39.5 s and 40.9 s** (about 3.7 times faster than
  real time, not S1's 8.7 times: this includes the analyzer and 14.4 million `set_sample` calls). A 5-second block takes about 1.3 s,
  so stretching cannot share the paint loop: it needs its own thread or processor. Here it was done before playback.
- `present`: median about 3 ms; the canvas draws on the next pump, so "painted" means presented, not seen on the glass.

## Gaps

**simple_gui**
- No window position or show-without-activating call (`GUI_WINDOW` has `show`, `set_size`, `monitor_index` only); done with spike-local `SetWindowPos`.
- A canvas is stretched to the window: asked for 640x360 logical, got 632x376 at scale 1.5. A video view needs letterboxing inside the canvas.
- The public pixel path exists and worked: `CAIRO_SURFACE.make_with_format`, `data`, `stride`, `mark_dirty`, then `GUI_CANVAS.present` (`gui_canvas.e`).
  No inline C was needed to paint, only for the blit. No present-time or vertical-sync callback, so on-glass time is unknown.
- Timers: `GUI_APPLICATION.every` was not tried; my own loop with `process_events (1)` gave 11 ms clock granularity.

**simple_audio**
- `AUDIO_DECODER` opens the audio stream only; no video, no sample time for each chunk beyond `position_seconds`.
- `AUDIO_STREAM_SINK` has no playback position. Derived clock steps every about 11 ms and excludes the device's own latency.
- WASAPI shared mode is opened with flags 0 (`audio_bridge.h`, `audio_stream_create`): only the device's mix rate works. The first
  video (44,100 Hz) failed with "cannot open the output stream"; the device took 48,000 Hz. A resampler or `AUTOCONVERTPCM` is needed.

**What `simple_video` needs**: a reader for audio plus video with frame times relative to the first frame (Media Foundation ignores the MP4
edit list: with B-frames frame 0 arrived at 0.0667 s, seen in `logs/smoke1_old_build_paint.csv`, where decoded index 2 carried barcode 0);
RGB32 flip; frame queue with a pool; seek by time to a keyframe; decode and stretch on a worker, handing frames to the GUI thread through the
mailbox; a clock interface (audio-derived, with a position the sink reports); letterboxed scaling; stall accounting; variable frame rate.

## Problems hit

1. `MFGetAttributeSize` is C++ only: LNK2019. Read `MF_MT_FRAME_SIZE` with `GetUINT64` (recorded in the oracle).
2. A header-only change was not rebuilt (stale link error): remove EIFGENs or touch a class (recorded).
3. 44,100 Hz output refused (above); the test video was rebuilt at 48,000 Hz (recorded).
4. Edit list ignored by Media Foundation (above; recorded).
5. My clock mapping overflowed INTEGER_32 (`a * b / c`): clock read 0.054 s at the end of the first smoke run (`logs/smoke1_old_build_stdout.log`).
   Fixed with `.to_double` before the second smoke run (recorded).
6. **The 378 ms stall in `run50` is unexplained.** Not Eiffel garbage collection: in `run50b` the collector counters (`gc_full_cycles`,
   `gc_incremental_cycles` in `run50b_clock.csv`) rose 34 times and the longest clock gap at a change was 20.5 ms. Not the simple_gui
   service poll (it is skipped unless the program asks). One run in two is too little to say more; a longer or repeated run would tell.
7. Not done: checking the 1-per-second clicks in the played audio. The clock was checked by its rate (0.49997 and 0.99971) and by the barcode only.
8. Not measured: the AAC priming delay (about 21 ms, under one frame) against the video; the marks compare the picture's barcode with the derived audio clock only.
