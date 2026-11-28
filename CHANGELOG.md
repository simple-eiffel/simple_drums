# Changelog

## 0.1.0-dev (2026-11-28)

Step 1b of the Phase 1 build in PLAN.md: the practice player's core, headless.

- `DRUMS_SONG`: decodes a whole file (WAV, MP3 and the rest of what simple_audio reads) at its own sample rate into a
  `STRETCH_SOURCE`, mixes more than two channels down to stereo, analyzes it, and gives waveform peaks.
- `PRACTICE_STATE`: speed 25 to 150 percent in steps of 5, the 50/60/70/80/90/100 ladder, an A-B loop in seconds, the
  count-in (beats, each pass), and a tapped tempo.
- `DRUMS_CLICK`: the synthesized count-in clicks, mixed in C.
- `DRUMS_PLAYER_CONTROL`, `DRUMS_PLAYER_CLIENT`: the shared object (commands in, status out) and the window's side of it.
- `DRUMS_AUDIO_WORKER`: the audio worker on its own SCOOP processor: renders with `STRETCH_PLAYER`, counts in, fades on
  pause and resume, keeps the output topped up to a lead of about 100 milliseconds, publishes the audible position.
- `DRUMS_KERNELS` and `Clib/drums_audio.h`: the per-sample loops, as static C functions.
- Tests with a memory sink (`DRUMS_MEMORY_SINK`) and a device test that plays digital silence only.

- Tapped tempo is a least-squares line through the steady run of the last 8 taps (doubled taps dropped, missed taps restart the run).
- The published position and count-in beat come from a smoothed clock (wall clock, phase correction, trim of at most 1 percent);
  `raw_position_seconds` keeps the device reading. Test executable argument `clock` runs a 30-second clock study.

Rulings of Larry, 2026-11-28:
- The smoothed clock follows the device, not wall time (the WSLg device consumes at about 95 percent for 5.5 seconds):
  rate trim limit plus or minus 6 percent, phase gain 2.0 per second, trim gain 1.0; mark S1's window test compares the
  smoothed advance with the raw device advance over each 5-second window.
- Mark 5 measures played_frames over 10 seconds instead of 2.

No window yet (step 1c). Not built on macOS.
