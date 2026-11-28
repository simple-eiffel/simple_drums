# simple_drums

A drum-learning practice player: open a song, slow it down without changing its pitch, loop the bars you are learning,
count yourself in, and build back up to full speed. The plan is in `PLAN.md`.

**Version 0.1.0-dev, step 1b of the Phase 1 build.** This step holds the core of the practice player and its tests,
with **no window**. The window (waveform, transport, keys) is step 1c; video in sync is step 1d. Nothing here depends
on simple_gui yet, and nothing here makes a sound a person can hear: the tests write to a memory sink, and the device
test plays digital silence.

## What step 1b holds

| Class | What it does |
|---|---|
| `DRUMS_SONG` | `load (path)` decodes a whole file with `AUDIO_FLOAT_DECODER` at the file's own sample rate into a `STRETCH_SOURCE`, mixes more than two channels down to stereo (six and eight channels in film order; mono stays mono), and analyzes it. `peaks (n)` gives the minimum and maximum of each of `n` buckets of the mono mix, computed in C, for drawing a waveform. A missing file or a file that is not audio leaves `has_error` and `last_error` set; nothing is raised. |
| `PRACTICE_STATE` | The settings, pure logic: speed 25 to 150 percent in steps of 5 (`slower`, `faster`, clamped), the ladder 50/60/70/80/90/100 (`climb_ladder`), an A-B loop in seconds with its rules in contracts (A before B by at least 0.25 seconds, both inside the song), the count-in (beats, each pass), and a tapped tempo (`tap`, `tempo_bpm`: a least-squares line through the steady run of the last 8 taps; a doubled tap is dropped, a missed tap restarts the run, a gap over 2 seconds starts over). |
| `DRUMS_CLICK` | The count-in clicks, synthesized: 20 milliseconds, decaying, a higher louder one on beat 1. Mixed into a float32 block at a frame offset, in C. |
| `DRUMS_PLAYER_CONTROL` | The object the window and the worker share, on its own processor. Commands go in (load, play, pause, toggle, seek, set_speed, set_loop, clear_loop, set_count_in, set_peak_buckets, quit); status comes out (is_loaded, duration, sample_rate, peaks, is_playing, is_counting_in, count_in_beat, the audible position, speed_percent, underrun_count, last_error). Payloads are copied in. |
| `DRUMS_PLAYER_CLIENT` | The window's side: ordinary commands and queries over the separate control. `refresh` copies the whole status in one short call. |
| `DRUMS_AUDIO_WORKER` | The audio worker, on its own SCOOP processor. See below. |
| `DRUMS_KERNELS`, `Clib/drums_audio.h` | The per-sample loops (mix-down, peaks, click, gain ramp, 16-bit conversion with clipping), as static C functions in a header, called by inline C externals. No `.c` files, no mutable statics. |

### The audio worker

`run` loops until a quit command: take the waiting commands and apply them in order, keep the output topped up to a lead
of about 100 milliseconds, publish the status, sleep 5 milliseconds.

- **Topping up.** A block is 512 frames (11.6 milliseconds at 44,100 hertz): render with `STRETCH_PLAYER`, mix the
  count-in clicks, convert to 16 bits with clipping, write.
- **Count-in.** When play starts at the start of a loop, and before each later pass when the count-in is for each pass,
  the worker plays the clicks with no song audio. The beat is 60 / bpm / speed seconds (a slower song gets a slower
  count-in); the tempo is the tapped tempo, or 120 beats per minute when nothing was tapped. The first song frame comes
  exactly one beat after the last click. When each pass is counted in, the worker ends each pass itself (the last
  5 milliseconds fade out) and seeks back; otherwise `STRETCH_PLAYER` loops with its own cross-fade.
- **Pause and resume** fade over 5 milliseconds, so there is no click. The sound stops after what the output already
  holds (the lead).
- **The smoothed clock.** The device reports its position in bursts (up to 43 milliseconds on Windows, 114 on WSL, see
  `tools/logs/clock_*.txt`), and the WSLg device consumes at about 95 percent of real time for its first 5.5 seconds. So
  the published `position_seconds` and the count-in beat are read at a smoothed clock that counts output frames and
  follows the device, not wall time. It runs on the wall clock (the feature `wall_clock`, redefinable like `new_sink`)
  and each poll takes 2 times dt (per second) of the error against the output's reading (phase gain 2.0) and adds
  1.0 times the error in seconds, per second, to a rate trim (trim gain 1.0), limited to plus or minus 6 percent
  (Larry 2026-11-28; it was 1 percent). The two gains make a critically damped loop of 1 radian per second, which
  converges on a 5 percent rate change with an error of about 18 milliseconds and no snap. It never moves backward,
  and snaps to the reading at play start, after a seek, when nothing is queued any more, and when the error passes
  150 milliseconds. Positions and beats are read from the written-block table, so speed changes, loop wraps and the
  count-in need no special case. `raw_position_seconds` keeps the unsmoothed reading.
- **Mark 5 (device clock):** Larry ruled on 2026-11-28 that played_frames is measured over a 10-second window of digital
  silence (plus or minus 10 percent, no underruns, clean stop), not 2 seconds: the window was lengthened from 2 s to 10 s.
- **The audible position (raw reading)** is not where the worker has rendered to (about 100 milliseconds ahead). The worker keeps a
  table of (output frame, song position taken from `timeline_position`) for every piece it wrote, and reads it at the
  output's `played_frames`. An output with no play position is read as written frames minus buffered frames.
- **The output** comes from the feature `new_sink`, a factory: the default is the default output device opened at the
  song's rate. `DRUMS_TEST_WORKER` (in `testing/`) redefines it to give a `DRUMS_MEMORY_SINK`.

### SCOOP rules this code learned the hard way

- Create the worker with no separate arguments, then give it its control from a routine that holds the control
  (`attach_control`), then call `run`. Creating it with separate arguments hung the client.
- A command on a separate object returns at once. Handing it a `POINTER` into a buffer you reuse is a race (the
  supplier copies later, from memory you have overwritten): follow the command with a query on the same object to wait.
- A precondition on a separate object is a wait condition, so the control's commands check only their arguments.

## Layout

```
simple_drums.ecf       targets simple_drums (library) and simple_drums_tests
src/core/              cluster simple_drums_core (room for a GUI cluster beside it in step 1c)
Clib/                  drums_audio.h, drums_timer.h
testing/               tests, the memory sink and probe, the test worker, the fixture writer
PLAN.md, spikes/       the plan and the spikes (untouched by this step)
```

## Building and testing

```bash
/d/prod/ec.sh check -config simple_drums.ecf -target simple_drums_tests
/d/prod/ec.sh run   -config simple_drums.ecf -target simple_drums_tests
# Linux, in WSL:
MSYS_NO_PATHCONV=1 wsl.exe -e bash /mnt/d/prod/ec_linux.sh run -config /mnt/d/prod/simple_drums/simple_drums.ecf -target simple_drums_tests
```

The tests write a temporary folder `testing_tmp` and remove it. macOS has not been built.

## License

MIT, see `LICENSE`.
