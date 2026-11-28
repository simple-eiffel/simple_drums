# S1 result: pure-Eiffel WSOLA time stretch (2026-11-27)

## Verdict (pass marks fixed before the run)

| Mark | Pass mark | 0.50 | 0.75 | 1.00 | Verdict |
|---|---|---|---|---|---|
| a Length | within 5 ms of input / speed | 0.000 ms | 0.000 ms | 0.000 ms | PASS |
| b Pitch | 440 Hz bar within 1 percent | 439.95 | 439.98 | 440.00 | PASS |
| c Onset count | equals input (129) | 129 | 129 | 129 | PASS |
| d Rise time | at most 1.5 x input (2.156 ms) | 1.311 ms | 1.271 ms | 1.437 ms | PASS |
| e Speed | measured, no mark | real-time factor 0.114 | 0.115 | 0.112 | reported |

Limits of this evidence: one synthetic groove (kick, snare, hats, sine), measured by simple detectors. The plan's real
criterion for S1 (blind A/B against Signalsmith on 3 real songs, listening for doubled or smeared snare hits) is NOT
settled by these numbers. The WAVs in out\ are for Larry to listen to. No first-run tuning round was needed.

## Run output (logs\run.log, F_code from ec.sh test, no audio played)

```
simple_drums S1: WSOLA frame 1024 hop 512 search +-256 stride 2 fade 64 pre-roll 128
input frames 1799280 (40.800 s), rate 44100
input onsets 129, mean rise 1.437 ms
--- speed 0.50 ---
a length: 3598560 frames, error 0.000 ms (limit 5): PASS
b pitch: 439.95 Hz (440 +-1 percent): PASS
c onsets: 129 (input 129): PASS
d rise: 1.311 ms (input 1.437, limit 2.156): PASS
e speed: 9.331 s for 81.600 s of output audio, real-time factor 0.1144 (8.7x faster than real time)
wrote out/speed_050.wav
--- speed 0.75 ---
a length: 2399040 frames, error 0.000 ms (limit 5): PASS
b pitch: 439.98 Hz (440 +-1 percent): PASS
c onsets: 129 (input 129): PASS
d rise: 1.271 ms (input 1.437, limit 2.156): PASS
e speed: 6.249 s for 54.400 s of output audio, real-time factor 0.1149 (8.7x faster than real time)
wrote out/speed_075.wav
--- speed 1.00 ---
a length: 1799280 frames, error 0.000 ms (limit 5): PASS
b pitch: 440.00 Hz (440 +-1 percent): PASS
c onsets: 129 (input 129): PASS
d rise: 1.437 ms (input 1.437, limit 2.156): PASS
e speed: 4.565 s for 40.800 s of output audio, real-time factor 0.1119 (8.9x faster than real time)
wrote out/speed_100.wav
summary: ALL MARKS PASS
```

## Algorithm and parameters

- Onsets: energy-flux detector on the mono mix. Blocks of 256 samples; a block fires when its mean square exceeds 3 times the
  mean of the previous 8 blocks and 0.0001 (root mean square 0.01); 8-block refractory; the position is refined to the steepest
  32-sample energy rise (hop 16) near the block.
- Segments: the input is cut 128 samples (pre-roll) before each onset (cuts closer than 256 samples are skipped).
- WSOLA inside a segment: Hann frame 1024 samples, synthesis hop 512 (50 percent overlap, unity gain), analysis hop 512 x speed,
  search plus or minus 256 samples around the nominal position, similarity = normalized cross-correlation with the natural
  continuation of the previous frame (mono, every 2nd sample), ties prefer the smallest shift.
- Transient rule: the first frame of each segment sits at the exact input position (no search) with a flat window (64-sample
  linear fade-in from the previous segment). The previous segment is cut with a 64-sample fade-out and its input is masked
  (zeroed) 8 samples before the next onset, so an attack is copied exactly once and is never stretched, doubled or
  pre-echoed. Segment output starts are placed at round(input start / speed), so the total length is exact.
- Stereo: one similarity search on the mono mix, the same positions applied to both channels.

## Real-time factor

0.112 to 0.115 (about 8.7x faster than real time), one thread, F_code from `ec.sh test` (contracts kept, so a lean release
build is faster). Whole run, including generating, three stretches, analysis and four WAV writes: 25 s wall clock.

## Files

- s1_stretch.ecf, s1_root.e (generator, orchestration, measurements, WAV in/out through simple_audio AUDIO_BUFFER),
  s1_stretcher.e (WSOLA), s1_analyzer.e (onsets, rise time, zero-crossing pitch), s1_stretch.rc
- logs\run.log
- out\input.wav, out\speed_050.wav, out\speed_075.wav, out\speed_100.wav
- A real song runs with: `s1_stretch.exe path\to\song.wav` (16-bit PCM WAV; the pitch mark is skipped for loaded files).
  Rebuild first (EIFGENs was deleted): `/d/prod/ec.sh test -config s1_stretch.ecf -target s1_stretch`.

simple_audio AUDIO_BUFFER can both read and write WAV (`make_from_wav`, `save_to_wav`), so no RIFF code was written.
No library was modified.

## What I would change next

1. Listen to out\speed_050.wav and out\speed_075.wav, then run 3 real songs (full mix) and compare against Signalsmith, per plan.
2. Real mixes have dense, overlapping onsets; test the detector threshold and the 256-sample minimum cut spacing on them.
3. Add a harder onset test: snare-only with a sustained pad, and ghost notes at low level.
4. Try 75 percent overlap (hop 256) if listening shows roughness in sustained parts; costs about 2x time.
5. Measurements are crude (one detector for both the engine and the marks); a second independent detector would make mark c stronger.
6. Move to simple_stretch with a streaming (block in, block out) interface for the player.
