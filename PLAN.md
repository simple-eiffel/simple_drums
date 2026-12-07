# simple_drums: plan (2026-11-27)

**Goal.** Learn to play a song's drums. Open an audio or video file, or drum sheet music. See what
to play: notation with a moving cursor, a drum kit lighting up with each hand and foot, and a lane
view. Slow it down in steps without changing pitch, loop any bars, and build back up to full speed.

Order (Larry 2026-11-29, asked whether to jump ahead to the kit): **keep the plan's order**: Phase 1 (1d video next), then Phase 2 (MIDI/MusicXML with the notation, kit and lane views), then Phase 3 (transcription drives the same views).

Sticking (Larry 2026-11-29): a research project first (research/STICKING_RESEARCH.md: conventions, rudiments, fills, feet, existing automatic-sticking work, notation, datasets, ergonomic costs), then a rule system where **the best-choice sticking is the default, alternates are suggested, and the user can change any sticking and keep it**. Feeds the kit view (Phase 2).

Status (2026-11-28): Phase 0 spikes done; Phase 1 build started (see "Phase 1 build" under Phases). Earlier: SPIKES STARTED 2026-11-27 (Larry: electronic kit, all three platforms, start the spikes). Earlier next step: the spikes in Phase 0, then `/eiffel.research` and `/eiffel.debate` on
whichever fork a spike does not settle.

---

## 1. What the user gets

| Feature | What it means |
|---|---|
| Open anything | MP3, M4A/AAC, WAV, WMA, FLAC; MP4/MKV/MOV video; MIDI drum files; MusicXML (MuseScore exports it); later PDF or photographed sheet music |
| Speed without pitch | 25 to 150 percent in 5-percent steps; the song keeps its pitch and key |
| Stepwise ladder | One key or button moves 50 → 60 → 70 → … → 100 percent; optional auto-advance after N clean passes |
| Loop bars | A-B loop snapped to bar lines (from beat tracking or the score); one bar of count-in clicks before each pass |
| Video in sync | The picture follows the slowed audio, frame for frame |
| Drums solo / drums muted | Hear only the drummer to learn it, or mute the drummer and play the part yourself |
| See the part | Three views of one score: standard drum notation, a drawn kit that plays along (**Larry 2026-11-29: cartoon style, two sticks and two feet that move to each drum as it is hit, the drum flashing; hands assigned by rule, since a recording does not say which hand played**), and scrolling lanes |
| Sticking | Suggested R/L for each hit (rule-based, editable) |
| Click | A metronome built from the song's own beats, so it follows a human drummer's drift |
| Edit and export | Fix any wrong hit; export MIDI or MusicXML to open in MuseScore |
| Play-along scoring (later) | Your electronic kit's MIDI, or a microphone on an acoustic kit, is graded hit by hit: early, late, missed |

## 2. How it works

```
 audio/video file ──► decode (AUDIO_DECODER, Media Foundation)
                        │
                        ├─► drum stem separation (HT-Demucs, ONNX via simple_onnx)
                        │       drums.wav + no_drums.wav
                        ├─► beats and downbeats (Beat This!, ONNX)      → bar grid, tempo map
                        └─► drum transcription (ADTOF, ONNX)            → hits: time, drum, strength
                                     │
                         quantize hits onto the bar grid → DRUM_SCORE ◄── MIDI / MusicXML import
                                                               │              (sheet music path)
                                  ┌────────────────────────────┼────────────────────┐
                            notation view                  kit view            lane view
                                  └──────────── one clock: the audio player ─────────┘
 playback: mix (full / drums solo / drums muted) ─► time stretch (pitch kept) ─► AUDIO_SINK
           video frames shown by the same clock
           score-only songs: drum samples triggered from DRUM_SCORE (slowing is exact, no stretch)
```

Analysis runs once per song and is cached in SQLite (simple_sql), keyed by the file's hash. Opening
the song again is instant.

## 3. What the fleet already has (checked 2026-11-27)

| Need | Library | State |
|---|---|---|
| Decode MP3/AAC/WMA/WAV, chunked, seek | simple_audio `AUDIO_DECODER` (Media Foundation source reader; dr_mp3/dr_wav in Clib) | Have it |
| Play with a position clock, pause, seek, volume | simple_audio `AUDIO_FILE_PLAYER`, `AUDIO_SINK`, `AUDIO_STREAM_SINK` | Have it; the stretch must sit between decoder and sink |
| Record a microphone | simple_audio `AUDIO_RECORDER` | Have it (Phase 4) |
| Run ONNX models | simple_onnx (onnxruntime 1.32.0 on branch deps/onnxruntime-1.32.0, PR #3 not yet merged) | Have it |
| Probe files, pull audio out of odd containers | simple_ffmpeg (CLI mode) | Have it; fallback when Media Foundation refuses a file |
| Window, canvas, controls on all three platforms | simple_gui (simple_widgets on Windows, AppKit, GTK 4) with a Cairo canvas | Have it |
| Draw notation and the kit | simple_cairo, simple_shaping (text) | Have it |
| Cache and practice history | simple_sql | Have it |
| Parse MusicXML | simple_xml | Have it (MusicXML is well-formed XML) |
| Settings | simple_json / simple_toml | Have it |

## 4. What has to be built

| New piece | Where | Size | Notes |
|---|---|---|---|
| **Time stretch, pitch kept** | new library `simple_stretch` | Medium | The heart of the slow-down. See D-001 |
| **Video playback** | new library `simple_video` | Medium-large | No video player exists in the fleet. Frames from Media Foundation's source reader (RGB32) or an ffmpeg pipe, painted on the simple_gui canvas, timed by the audio clock |
| **MIDI** | new library `simple_midi` | Small-medium | Standard MIDI file read/write (General MIDI drum map, channel 10); device input for an electronic kit (WinMM on Windows, CoreMIDI, ALSA) |
| **Drum score model** | `simple_drums` (or a `simple_music` library if a second instrument ever comes) | Medium | `DRUM_SCORE`, `DRUM_HIT`, `BAR`, `TEMPO_MAP`, `DRUM_VOICE` (kick, snare, hi-hat closed/open/pedal, toms, ride, crash); contracts: hits sorted, inside their bar, voices on the kit |
| **MusicXML percussion import/export** | `simple_drums` | Small-medium | Unpitched notes mapped by staff position and notehead (W3C MusicXML 4.0 percussion tutorial) |
| **Analysis pipeline** | `simple_drums` | Medium | Stem separation, beats, transcription, quantize; model files downloaded on first use, checked by hash |
| **Notation, kit and lane views** | `simple_drums` | Medium-large | Drawn in Eiffel on Cairo: five-line percussion staff, x and normal noteheads, stems, beams, rests, repeat bars; cursor follows the clock |
| **Sample player** | `simple_drums` | Small | One-shot WAV drum samples (a CC0 kit) mixed into the sink for score-only songs and for the click |
| **Practice engine** | `simple_drums` | Small-medium | Loop, count-in, speed ladder, auto-advance; history in SQLite |
| **Play-along grading** | `simple_drums` (Phase 4) | Medium | MIDI hits matched to the score within a window; microphone onsets for an acoustic kit, with latency calibration |

## 5. Outside pieces found (to verify in the spikes; none is adopted yet)

| Piece | Source | License | Note |
|---|---|---|---|
| Drum stem separation: HT-Demucs drums model, ONNX | [huggingface.co/StemSplitio/htdemucs-ft-drums-onnx](https://huggingface.co/StemSplitio/htdemucs-ft-drums-onnx), [pypi demucs-onnx](https://pypi.org/project/demucs-onnx/) | Demucs is MIT (to confirm) | About 316 MB; some exports need the short-time Fourier transform and overlap-add done outside the model ([kickvn note](https://huggingface.co/kickvn/htdemucs-onnx)) |
| Beats and downbeats: Beat This! (ISMIR 2024) | [pypi beat-this](https://pypi.org/project/beat-this/), [ONNX port](https://huggingface.co/musetric/beat-this-onnx) | MIT per the project | Gives the bar grid and tempo map |
| Drum transcription: ADTOF | [github.com/MZehren/ADTOF](https://github.com/MZehren/ADTOF), [paper](https://arxiv.org/pdf/2111.11737) | To confirm | 5 classes only: kick, snare, hi-hat, toms, cymbals. Open vs closed hi-hat and ride vs crash need more ([Riley and Dixon 2024](https://webspace.eecs.qmul.ac.uk/s.e.dixon/pub/2024/482_lbd.pdf); [drum-stem ADT 2025](https://arxiv.org/html/2509.24853v1)) |
| Time stretch: Signalsmith Stretch | [Qt attribution page](https://doc.qt.io/QT-6/qtmultimedia-attribution-signalsmith-stretch.html), [npm](https://npmjs.com/package/signalsmith-stretch) | MIT | C++11 header-only; would need a C++ external or a small C shim |
| Sheet music recognition: Audiveris, oemer | [Audiveris](https://en.wikipedia.org/wiki/Audiveris) | Audiveris AGPL (to confirm) | No drum-specific open tool found; percussion staves are the weak spot. Phase 5 only |
| Percussion in MusicXML | [W3C MusicXML 4.0 percussion tutorial](https://www.w3.org/2021/06/musicxml40/tutorial/percussion) | Spec | Staff positions and noteheads for a kit |

## 5a. GPU model stack for the RTX 5070 Ti (Larry, 2026-11-27: "be sure to use NVIDIA RTX 5070 Ti friendly AI models")

**The card (read 2026-11-27 with nvidia-smi):** GeForce RTX 5070 Ti, compute capability 12.0
(Blackwell), 16,303 MB of memory, driver 621.14. CUDA toolkit 13.0 is installed.

**The gap:** simple_onnx runs on the processor only today. `create_provider_list` adds only
`CPUExecutionProvider` (`simple_onnx/src/onnx_environment.e:69-74`), and
`lib/onnxruntime/bin` holds only `onnxruntime.dll` and `onnxruntime_providers_shared.dll`.

**How the GPU gets in: an execution provider plugged into the same `onnxruntime.dll`**
| Order | Provider | Why |
|---|---|---|
| 1 | **NVIDIA TensorRT for RTX** (`NvTensorRtRtxExecutionProvider`) | Built by NVIDIA for GeForce RTX, Ampere and later ([ONNX Runtime docs](https://onnxruntime.ai/docs/execution-providers/TensorRTRTX-ExecutionProvider.html)). It loads as a separate library (`onnxruntime_providers_nv_tensorrt_rtx.dll`), registered at run time ([NVIDIA on Windows ML](https://developer.nvidia.com/blog/deploy-ai-models-faster-with-windows-ml-on-rtx-pcs)). The fleet keeps its one `onnxruntime.dll` 1.32.0, so it fits the one-version-per-DLL rule. Microsoft also ships it as a Windows component ([KB5103216](https://support.microsoft.com/en-us/servicing/os/windows/ai-components/2026/06/kb5103216-nvidia-tensorrt-rtx-execution-provider-update-version-2-2606-3-0)) |
| 2 | CUDA execution provider | Fallback. Needs the GPU build of onnxruntime with CUDA and cuDNN. That build has its own `onnxruntime.dll` of the same name, which breaks the one-version rule unless the whole fleet moves to it |
| 3 | Processor | Always works, slower |

simple_onnx gets `use_gpu` with a contract that says which provider actually ran. Every model run
records its provider in the song's analysis cache, so a slow result shows why.

**The models, all run on the card one at a time (16 GB is plenty for any one of them)**
| Job | First choice | Stronger option to test | License (to confirm before shipping) |
|---|---|---|---|
| Separate the drums from the song | HT-Demucs fine-tuned drums, ONNX (about 316 MB) | Mel-Band RoFormer or BS-RoFormer: the Mel-RoFormer paper reports it beats BS-RoFormer on drums ([arXiv 2310.01809](https://arxiv.org/pdf/2310.01809)); a 4-stem BS-RoFormer ONNX exists ([silverdaw](https://huggingface.co/silverdaw/bs-roformer-rhythm-onnx)) | Demucs MIT; some RoFormer weights are labeled non-commercial |
| Split the drum kit into its pieces | **LarsNet**: kick, snare, toms, hi-hat, cymbals as 5 stems, faster than real time ([paper](https://arxiv.org/html/2312.09663v1), [project](https://polimi-ispl.github.io/larsnet)) | | To confirm. Lets you solo the hi-hat alone, and feeds transcription |
| Beats, downbeats, bars | Beat This! ([pypi](https://pypi.org/project/beat-this/), [ONNX](https://huggingface.co/musetric/beat-this-onnx)) | | MIT per the project |
| Drum hits into notes ("beat-music") | ADTOF on the separated drums (5 classes); stem separation before transcription improves it and adds strengths ([arXiv 2509.24853](https://arxiv.org/html/2509.24853v1)) | **D-Composer** (2026): a language model that writes each hit as onset, General MIDI drum note and the isolated sound, beyond 5 classes ([arXiv 2610.22535](https://arxiv.org/pdf/2610.22535), code at d-composer.github.io). YourMT3+ ([arXiv 2407.04822](https://arxiv.org/html/2407.04822v2)) and MuScriptor ([model card](https://huggingface.co/MuScriptor/muscriptor-large/blob/main/README.md)) transcribe whole bands but score lower on drums | MuScriptor is CC BY-NC 4.0: fine for your own practice, not for an MIT library's default |

**Rules for the card**
- One model on the card at a time; the pipeline frees each before loading the next.
- Before a run, check free memory. Ollama (native, port 11435) and ComfyUI hold the card; tell the user rather than fail.
- Models download on first use, checked by SHA-256, stored outside the repository.
- A song is analyzed once and cached, so the card works only when a new song comes in.

## 6. Phases

### Phase 0: Spikes (each settles a claim by running it)
| Spike | Question | Fails if |
|---|---|---|
| S1 stretch | Does a pure-Eiffel WSOLA stretch sound good on drums at 50 and 75 percent, against Signalsmith? | Audible doubled or smeared snare hits at 75 percent in a blind A/B on 3 songs | **Synthetic stage PASS 2026-11-27** (spikes/s1_stretch/RESULT.md: Eiffel WSOLA with onset cuts; length, pitch, onset count, rise time all within marks; 8.7x faster than real time). Real-song listening still open
| S2 stems | Does the HT-Demucs drums ONNX run in simple_onnx 1.32 on this PC, and how long for a 4-minute song? | Wrong output against the reference, or over 30 seconds on the 5070 Ti (S6) | **PASS 2026-11-28** (spikes/s2_stems/RESULT.md): Eiffel segment, GPU, overlap-add; 23 MDB mixes against the Python reference: 50.8 to 70.2 decibels, worst 1.06 percent of peak (CoolJazz, quiet; passes on the decibel form), joins clean; 4-minute song 2.4 seconds steady (Python processor reference 74.8); engine build 17 to 21 seconds, 10 with `nv_runtime_cache_path`. Gaps found: simple_audio float decode, resampler, float WAV writer, end-versus-error on read_chunk; simple_onnx plug-in provider, persistent sessions, tensor from pointer, cache option |
| S3 transcription | ADTOF exported to ONNX: F-measure on 3 songs rendered from known MIDI | Below 0.80 on kick/snare/hi-hat | **FAIL on hi-hat 2026-11-28** (spikes/s3_adtof/RESULT.md): export and parity PASS (0.0031 percent of peak, identical onsets on 46 files, dynamic frames); test set changed to MDB Drums real recordings (23 tracks). Full mix mean F: kick 0.854, snare 0.800, hi-hat 0.719 (jazz tracks find almost no hi-hat); drum-only: 0.954, 0.866, 0.791. 0.75 seconds for a 4-minute song on the processor. Weights CC BY-NC-SA, port unlicensed. **Larry 2026-11-28: ADTOF is an optional download only; the default is chosen in S7** |
| S4 beats | Beat This! ONNX bar lines on 5 songs, including one with tempo drift | Downbeats off by a beat on more than one song | **PASS 2026-11-28** (spikes/s4_beats/RESULT.md): Eiffel decimator, FFT and mel features within 0.83 percent of the official (all resampler); against official beat_this on 23 MDB mixes, pooled within 20 milliseconds: beats 99.25/99.50 percent, downbeats 99.16/98.93 (100 percent on mixes over 30 seconds). Defect: the ONNX has a fixed 1500-frame reshape, so pieces under 29.8 seconds are padded and 5 short mixes fall to 76.9 to 97.9 percent. Drift 0.85 to 1.15: rock beat F 0.992, downbeat 1.000; jazz beat 0.952, downbeat 0.776 (bars fragment), no whole-beat shift. 4 minutes: 0.66 seconds steady, first load 6 seconds (3.7 with cache). Fleet has no FFT and no proper resampler |
| S5 video | Media Foundation RGB32 frames painted on the simple_gui canvas at 30 frames per second, held by an audio clock at 50 percent | Dropped or drifting frames over 5 minutes | **Mixed 2026-11-28** (spikes/s5_video/RESULT.md): two 5-minute runs at 50 percent, frame numbers read back from the painted Cairo surface. Sync perfect in both (every painted frame exactly on the expected one, drift under 0.05 milliseconds). Run 1: one 378-millisecond freeze of the whole loop at 59.96 seconds, frames 900 to 903 skipped (fail on the mark as written); run 2: zero skipped, no stall over 100 milliseconds. Cause not found. Becomes a simple_video acceptance test (repeated 5-minute runs, zero stalls) with decode and stretch on a worker. Gaps: simple_gui window position and show-inactive; AUDIO_STREAM_SINK has no play position and opens only at the device rate; Media Foundation ignores the MP4 edit list |
| S6 GPU provider | Register the TensorRT for RTX provider in simple_onnx's ORT 1.32 and run S2's model on the 5070 Ti; compare against the processor | Provider will not load beside our `onnxruntime.dll`, outputs differ from the processor's beyond tolerance, or no speed-up | **PASS 2026-11-27** (spikes/s6_gpu_provider/RESULT.md: Beat This! 30.3x, Demucs drums 29.2x, 0.13 percent difference)
| S7 transcription bake-off | ADTOF, ADTOF on LarsNet stems, and D-Composer on the same 3 MIDI-rendered songs plus 2 real ones (checked by ear) | Picks the default; fails only if none reaches 0.80 on kick/snare/hi-hat | **FAIL by 0.003 on hi-hat 2026-11-28** (spikes/s7_bakeoff/RESULT.md, MDB Drums 23 full mixes): Demucs drums stem then ADTOF 0.919 / 0.844 / 0.797 (best; non-jazz tracks, a split chosen after the run: 0.975 / 0.909 / 0.937); Demucs then Magenta Onsets and Frames Drums 0.908 / 0.800 / 0.686 (Apache-2.0 code, checkpoint unlicensed); Omnizart 0.814 / 0.687 / 0.690 (MIT). D-Composer: no weights released. Processor 77.6 seconds per 4-minute song, Demucs 76.4 of it (GPU about 2, S6). Real songs by ear still open. **Default (recommended 2026-11-28, Larry: "recommend and keep going"): Demucs stem then ADTOF, downloaded on first use after the user accepts its non-commercial license, never bundled; Magenta as the fallback if the license is refused; every transcription stays editable** |
| S9 named patterns | Name each bar of a song's drums (money beat, shuffle, jazz ride, one drop, fills ...) and draw the patterns as cards: name, notation, step grid, where it plays, variations (Larry 2026-11-29) | Names right where the drummer plays a stock pattern; no labeled data, judged by reading | **First pass 2026-11-29** (spikes/s9_patterns/RESULT.md): 23 MDB Drums songs from hand annotations. Right: money beat (Rock, Hendrix, Grunge, Britpop, Shadows), shuffle (Rockabilly, Country), brushes (Cool Jazz), jazz comping (Swing, Bebop). Honest 'no stock name' for signature grooves. Wrong: build-ups called four on the floor. Names need the style as well as the grid; learners should be able to name a groove themselves |

### Phase 1: Practice player (useful on day one, no machine learning)
Open audio or video; waveform; speed 25 to 150 percent with pitch kept; stepwise ladder; A-B loop
with a 4-beat count-in; video in sync; keyboard control (space, [ ], −/+, L). Manual tempo tap if
there are no beats yet.

**Phase 1 build (started 2026-11-28; Larry: "start the simple_drums app itself").** Libraries under it:
simple_audio 1.2.0 (float decode, play position, stream at the song's rate), simple_dsp 0.1.0, simple_stretch
(new, from S1: random-access WSOLA player in C kernels, loop and seek built in), simple_gui. Steps, in order:

| Step | What | Where |
|---|---|---|
| 1a | simple_stretch 0.1.0: STRETCH_SOURCE (song in memory, onsets), STRETCH_PLAYER (render, speed, seek, loop, position) | new library |
| 1b | Core, no GUI, tested headless: DRUMS_SONG (decode to a STRETCH_SOURCE, waveform peaks), PRACTICE_STATE (speed 25 to 150 in 5s, ladder 50/60/.../100, A-B loop, count-in beats, tapped tempo), CLICK (synthesized), DRUMS_AUDIO_WORKER (separate: renders, mixes the count-in, converts to 16-bit, keeps the device topped up, publishes the position) talking through a separate DRUMS_PLAYER_CONTROL (commands in, status out). **Built 2026-11-28 (0.1.0-dev, not committed):** all 31 pass marks PASS on Windows (`ec.sh run`: 20 seconds of output bit-identical to STRETCH_PLAYER, audible position within 2e-12 ms at 50 checkpoints, count-in clicks exact to the frame, 240-second load 1.07 seconds, 0.022 ms per 10 ms block); WSL 30 of 31 (the device clock under WSLg jumps by up to 15 percent over 2 seconds, so mark 5 fails there; the worker had 0 underruns); macOS not built | simple_drums |
| 1c | Window: waveform canvas with cursor and loop band, transport and speed controls, keys (space, [ and ] for A and B, minus and plus, L, Escape), opened files by dialog or drop; a 30-millisecond GUI timer reads the status **Built 2026-11-29** (`src/app`, target `simple_drums_app`; also Home, Left/Right 5 seconds, Up the next rung, T tap tempo, C count-in 0/2/4/8, click to seek, drag to loop). Snapshot self-check (`--snapshot <png> <song> [seconds [loop_seconds [speed]]]`): loop, count-in and play, 0 underruns. Needed simple_audio 1.2.2 (#8) so simple_audio and the file dialog build together. Run it with simple_cairo's `runtime/windows/*.dll` beside the exe. Awaits Larry's hands-on try | simple_drums |
| 1d | Video in sync: simple_video (S5 approach: Media Foundation RGB32 frames, decode on a worker, painted at the audio clock), plus the other two platforms' frame sources | new library. **Built 2026-11-29**: simple_video 0.1.0 (github.com/simple-eiffel/simple_video), 12/0 on Windows, Linux and macOS. The window shows the picture above a waveform strip, held to the audible position; a loop's start is a return point, so the jump back shows at once. An MP4's sound: simple_audio 1.3.0 decodes it on Linux through FFmpeg, and Windows now honors the MP4 edit list (Media Foundation kept AAC's priming, 1,024 frames, 23 milliseconds late); 33/0 on all three, simple_drums 10/0 on Windows and Linux |

Why a worker for audio: S5 saw one 378-millisecond stall of a single loop that painted and fed audio. The feed runs on its own SCOOP
processor, and the GUI only exchanges short calls with the control object. simple_gui's GUI_MEDIA_PLAYER (port/1z-b, not merged) plays its
own audio, so it cannot give pitch-kept slowing; it is not used.

### Phase 2: Sheet music in
MIDI and MusicXML import → `DRUM_SCORE`; notation, kit and lane views with the cursor; sample
playback (exact at any speed); loops snap to bars; sticking suggestions; export.

**Phase 2 build (started 2026-11-29; Larry: "yes start phase 2").** Steps, in order:

| Step | What | Where |
|---|---|---|
| 2a | simple_midi 0.1.0: Standard MIDI File read and write (formats 0 and 1, running status, tempo and time-signature meta events, ticks to seconds through the tempo map), General MIDI percussion names. Fixtures built byte by byte and checked against an independent reader. Device input waits for Phase 4. **Built 2026-11-29**: D:\prod\simple_midi 0.1.0, 11/0 on Windows, Linux and macOS (MACMINI); public at github.com/simple-eiffel/simple_midi (b56413d); the Groove MIDI Dataset (1,150 files, 446,312 notes, in test_media/groove) reads note for note the same as mido. | new library |
| 2b | The score model: DRUM_VOICE (kick, snare, hi-hat closed/open/pedal, toms, ride, crash...; General MIDI keys map onto them), DRUM_HIT, TEMPO_MAP, METER, BAR, DRUM_SCORE (contracts: hits sorted, each inside its bar, voices on the kit); built from a MIDI file. **Built 2026-11-29** (`src/core/score`): DRUM_VOICE (18 voices in lane order), DRUM_KEY_MAP (General MIDI, and Roland V-Drums: hi-hat edges 22/26, floor-tom rim 58, crash edges 55/52, per the Groove dataset page; any key can be reassigned), DRUM_TIME_MAP (points of tick and seconds: tempo changes from MIDI now, beats from beat tracking in Phase 3), DRUM_HIT, DRUM_BAR, DRUM_SCORE, DRUM_MIDI_IMPORT. 6 new tests (two real TD-11 performances, one in 5/8; expected counts from mido): 16/0 and 35 marks on Windows and Linux | simple_drums core |
| 2c | MusicXML in and out (simple_xml): unpitched notes by instrument, display step and notehead (W3C MusicXML 4.0 percussion); MuseScore's exports as fixtures. **Import built 2026-11-30** (export came with 2h): DRUM_MUSICXML_IMPORT and DRUM_MUSICXML_MEASURE name each note's drum by its instrument's MIDI key, then the instrument's name, then the part's name, then its staff place read against the clef (Finale's bass-clef drum layout); repeats with endings and measure repeats are played out; ties, grace-note flams, ghosts, accents, dynamics and tempo changes are read; the chart's R and L marks become the song's sticking unless the user has saved choices. The exporter writes each note's dynamics, so a round trip keeps velocities. The window opens .musicxml and .xml files alone or beside a song. Fixtures: LilyPond's MusicXML test suite 73a (MIT, credited) and a hand-written kit chart; no MuseScore drum-kit export with a clear license was found (Larry's own exports would make the best next fixtures). Not yet read: compressed .mxl, D.S. and D.C. jumps. Larry: "commit and push". 40/0 and 35 marks on Windows, Linux and macOS (MACMINI, 1761103; the app also builds there) | simple_drums core |
| 2d | Lane view: one lane per voice, hits scrolling toward a play line, held to the audible position. **Built 2026-11-29** (DRUMS_LANE_VIEW): a MIDI file of the same name beside the song shows as lanes above the waveform (below the picture for a video); opening the MIDI opens the song; the Roland map is picked when the file uses the hi-hat edge keys (test_map_guess). 17/0 and 35 marks on Windows and Linux; the window builds on Linux and a hidden Xvfb snapshot matches Windows. Larry: "looks fine" | simple_drums app |
| 2e | Sample playback for score-only songs: real recorded drums, never the system's General MIDI synth (Larry 2026-11-29: those sound "toyish"). A multi-sampled kit (several velocity layers and round robins per drum, open license) mixed by the worker, exact at any speed (no stretch). **Kit chosen 2026-11-29 (Larry: "pick the best for me"): Big Rusty Drums** (Karoryfer Samples, CC0): four toms (22, 18, 15, 14 inch) like Larry's kit, a hi-hat that follows the pedal (controller 4), sticks/brushes/mallets. Spike S10 (spikes/s10_kits/render_compare.py) rendered a TD-11 performance through Virtuosity (CC0), Big Rusty (CC0) and Muldjord (CC BY 4.0) with sfizz, loudness-matched beside the TD-11 audio (test_media/kit_compare). A converter turns any SFZ kit into the app's own compact format, so the kit can change later. **Built 2026-11-29:** tools/kit_builder (sfizz renders 14 voices x 6 velocities x 3 round robins of Big Rusty in e-kit mode, 251 samples (the open hi-hat's velocity-70 layer has 2 round robins, not 3), 111 MB, in test_media/kits_built, not in git); DRUM_KIT and DRUM_SCORE_RENDER (layer by velocity, round robins per voice, an open hi-hat choked by the next hi-hat hit, C kernel drums_mix_pcm16); a MIDI file with no song beside it is rendered to a WAV and played with its lanes. Four toms throughout (Larry's kit: 2 rack, 2 floor). 20/0 and 35 marks on Windows. **Exact speed built 2026-11-30:** the window writes the score as a performance file (DRUM_PERFORMANCE: each hit's seconds, velocity and drum, the length, the kit folder) and the audio worker plays it with DRUM_SAMPLER, which mixes the kit's samples live at the practice speed: slower spaces the hits further apart, each hit still its own recorded sample at its own pitch and length (no stretch). The worker reads the kit (the window no longer does, so it does not freeze) and keeps it for the next part; DRUM_SCORE_RENDER is the same sampler in one block. The worker plays from DRUMS_BLOCK_PLAYER: DRUMS_STRETCHED_PLAYER (a recording, through simple_stretch) or DRUM_SAMPLER. Tests: the sampler in 512-frame blocks equals the one-block render sample for sample; at half speed hits land at twice their frames and keep their length; loops and seeks; the worker at 50 percent gives the sampler's output bit for bit. Mark 6c: 10 ms of a real part from Big Rusty costs 0.02 ms at half speed, 0.06 to 0.08 ms at 150 percent (limit 0.2 ms). Reading the 111 MB kit took 11.5 s once from a cold disk on Windows (0.09 s warm; 1.1 s on Linux). 45/0 and 37 marks on Windows and Linux (3d87a72); macOS (MACMINI) 45/0 and 37 marks, and the app builds; the kit came from release kit-big-rusty-1 (big_rusty_kit_1.zip, 34 MB, published 2026-11-30 for the Mac and the download to come). Mac 6c: median 0.013 ms at half speed, 0.046 ms at 150 percent (worst blocks 0.035 and 0.128 ms); kit read 0.11 s cold. **Kit download on first use built 2026-11-30:** DRUM_KIT_DOWNLOAD fetches release kit-big-rusty-1 over HTTPS (simple_winhttp; WinHTTP on Windows, libcurl elsewhere), follows GitHub's redirect (https only, at most 5), checks the SHA-256 (simple_hash) and unpacks it (SIMPLE_ZIP) into the user's data folder (%LOCALAPPDATA%\simple_drums\kits\big_rusty; ~/Library/Application Support/... on macOS; $XDG_DATA_HOME or ~/.local/share/... on Linux), kit.txt last so an interrupted install is fetched again. Entry names and redirect addresses are checked at run time in every build. The window looks for a kit in SIMPLE_DRUMS_KIT, kits/big_rusty beside the program, the data folder and test_media; with none, it names the data folder and the worker downloads there first, the window saying "Downloading the drum kit ... only this once". Tests: a zip of the tiny kit installs byte for byte; a wrong hash, an entry outside the folder (../) or no kit.txt installs nothing. Mark 6d downloads the real kit (skipped with no network): Windows 4.4 s download, 5.7 s with the check and unpacking; Linux 4.7 s and 5.4 s. 48/0 and 38 marks on Windows and Linux (0562a09); both apps build. macOS (MACMINI, 0562a09): 48/0 and 38 marks, 6d 2.5 s download and 3.1 s with the check and unpacking, the app builds with no warnings. The Windows app, run with no kit anywhere, downloaded the kit (252 files) and played a Groove MIDI part at 50 percent. | simple_drums core |
| 2f | Notation view: five-line percussion staff, x and normal noteheads, stems, beams, rests, bar lines, a cursor. **Built 2026-11-29:** DRUM_NOTATION (core) splits each bar into beats (quarters; dotted quarters in x/8, 5/8 as 3+2), snaps hits to sixteenths or, where clearly closer, eighth-note triplets, and writes two voices (hands up, feet down) as notes and rests. DRUMS_NOTATION_VIEW draws it black on cream: drum-set staff positions, x heads for cymbals, an o for open hi-hat, ghost notes (drums) and accents, beams, flags, dots, triplet 3s, two lines of two bars at a time (Larry: "a little smaller"), a cursor, struck heads red, the loop band. V cycles kit + lanes, kit + notation, notation, lanes, kit; SIMPLE_DRUMS_VIEW picks the start. 29/0 and 35 marks on Windows and Linux | simple_drums app |
| 2g | Kit view (cartoon kit, two sticks and two feet moving to each drum, the drum flashing) and sticking: best choice by rule (research/STICKING_RESEARCH.md), alternates suggested, the user's changes kept. **Larry 2026-11-29: offer a "family" of similar stickings to pick from** (for example the single-stroke, paradiddle and double-stroke versions of the same fill). **Part 1 built 2026-11-29:** DRUMS_KIT_VIEW draws Larry's Alesis Nitro Max (his photo: light gray mesh pads in black rims, black rubber cymbals, two crashes and a ride, four toms, the module, the throne), no maker's marks, seen from above; sticks (green left, blue right, red on the strike) swing to each hit, the feet work the kick and hi-hat pedals, pads glow. DRUM_STICKING gives each hit a limb by the research's default rules (feet; crossed hi-hat and snare; ride over hi-hat; fills alternate leading right; fast time alternates; no hand twice within 55 ms). The Nitro Max key map (its guide, 5.2) and a Crash 2 voice; the window opens at 88 percent of the screen (Larry: "this needs proper appropriate room"); V switches kit and lanes, kit, lanes. 25/0 on Windows (mark 6a, the 3-second load budget, fails when the machine is busy right after a build; it passes at 0.9 to 1.3 seconds otherwise). **Part 2 built 2026-11-30:** each fill (four or more single strokes on the snare and toms) gets a family of stickings (singles, doubles, paradiddles, paradiddle-diddles, either hand leading) ranked by the research's ergonomic costs (crossed arms, one hand too fast, travel, the hand reaching for the next cymbal; the weights are unsourced defaults); a fill's default is the cheapest when it beats the rules. R and L letters on the lanes and above the notation; a click on one flips its hit; the Sticking button (S) opens the family for the fill at the cursor; the user's choices are saved per score in the settings folder. Larry: "that's pretty darn good!" 33/0 and 35 marks on Windows and Linux | simple_drums |
| 2h | Loops snap to bar lines; export MIDI and MusicXML. **Built 2026-11-30:** a dragged loop, A and B snap to the nearest bar lines (a short drag loops its bar; Shift drags freely); Export (E) saves MusicXML 4.0 (meters, tempo, triplets, beams, x heads, ghosts, accents, the open hi-hat, R and L as fingering and lyric) or MIDI (format 0, General MIDI keys; read back it gives the same hits). Larry: "looks great". 37/0 and 35 marks on Windows and Linux. Not yet read by a third-party notation program (MuseScore is not installed here) | simple_drums |

**Later idea (Larry 2026-11-29): variations with flair.** Start from the song's own part and its sticking, and let a local
model suggest variations that groove harder: syncopation, ghost notes, fills, other stickings. Heard through the
recorded kit (2e), so the suggestion sounds like a real drummer. Needs a research step first (drum-pattern generation
models that run locally, such as the Groove MIDI Dataset's GrooVAE work, and how to keep a variation in the song's style).

### Phase 3: Audio to drum part
Stem separation (drums solo / drums muted), beats and bars, transcription, quantize, editable score,
cache. The views from Phase 2 now work on any recording.

**Phase 3 steps (2026-12-01; Larry: "go", and yes to the models as a public release).** The spikes' library gaps are already filled: simple_dsp 0.1.0
(FFT, windows, STFT, filterbanks, resampler), simple_onnx 1.3.0 (plug-in execution providers, so TensorRT for RTX on the
5070 Ti), simple_audio's AUDIO_FLOAT_DECODER. Each step lands with tests and pass marks on Windows, Linux and macOS.

| Step | What | Where |
|---|---|---|
| 3a | Models on first use. DRUM_KIT_DOWNLOAD becomes a general download with a manifest (name, address, SHA-256, size, license). The three models are mirrored as assets of one simple_drums release (models-1), the way the kit is, so the addresses never move: HT-Demucs drums (about 316 MB, Demucs is MIT; the ONNX export's license to confirm first), Beat This! (MIT), ADTOF (our ONNX export; weights CC BY-NC-SA, fetched only after the user accepts that license, with the attribution shown). **Built 2026-12-01:** release [models-1](https://github.com/simple-eiffel/simple_drums/releases/tag/models-1) holds the three files (GitHub's SHA-256 digests match the pinned ones) and MODELS_NOTICE.txt (sources, commits, licenses, attribution; the Demucs ONNX card says MIT). DRUMS_FILE_DOWNLOAD fetches any file in HTTP range pieces (8 MiB), so it reports progress, holds one piece in memory and resumes from a .part file; redirects https only; the SHA-256 is checked before the file takes its name. DRUMS_DATA_FOLDER holds the data folder; DRUM_MODELS is the manifest (file, size, hash, address, license acceptance kept as a file); the kit download now goes through DRUMS_FILE_DOWNLOAD and the window shows its percent. Tests: the manifest, license acceptance, a wrong-size file is not installed, http and bad hashes refused before anything is written. Mark 6e (real network): the transcriber in 256 KiB pieces stops after 3, resumes in 4 with 4 progress calls, matches its hash; a wrong hash keeps nothing; the server gives all three sizes as the manifest has them. It caught one bug before it shipped: the redirect address was reused for a different file. 51/0 and 39 marks on Windows and Linux; both apps build with no warnings. macOS (MACMINI, 03b1018): 51/0 and 39 marks, 6e the same as Windows, 6d 2.7 s download and 2.9 s with the check and unpacking, the app builds with no warnings. The two large models are not downloaded by the tests; 3b downloads them in the app. | simple_drums core, a GitHub release |
| 3b | Stems. DRUMS_ANALYZER runs in the worker's processor: decode to float, resample to 44.1 kHz (simple_dsp), Demucs drums in segments with overlap-add (S2's S2_SEPARATOR made into library code), on the GPU where the provider loads and on the processor elsewhere. Marks: the stem matches the S2 reference; time for a 4-minute song. **Built 2026-12-03.** One change from the line above: DRUMS_ANALYZER runs on a processor of its own, not the audio worker's, so a separation (73 s on the processor) never stalls playback; the window talks to it through DRUMS_ANALYSIS_CONTROL and DRUMS_ANALYSIS_CLIENT, as it does to the worker. DRUMS_STEREO_AUDIO reads any song as planar float stereo (AUDIO_FLOAT_DECODER, then DSP_RESAMPLER to 44.1 kHz; mono to both sides; more channels averaged per side; 20 minutes at most, checked at run time) and writes float WAVs. DRUMS_STEM_SEPARATOR runs the model through simple_onnx in 7.8-second segments with infer.py's overlap-add (C loops in Clib/drums_stems.h), on the card through NVIDIA's TensorRT for RTX plug-in when it loads (strict, no processor fallback) and on the processor otherwise; it unregisters the plug-in when closed. DRUMS_GPU_PLUGIN fetches the plug-in on first use from NVIDIA's own release (v0.5.0 cu13, 113 MB, Apache-2.0, SHA-256 pinned) on Windows with NVIDIA's driver, keeping the card's engines in a cache folder beside it. DRUMS_ZIP_FOLDER now unpacks both the kit and the plug-in (entry names checked at run time). The analyzer writes each stem as <song SHA-256>.drums.wav in the data folder's stems folder (a .part file renamed when whole) and answers again from it at once; the window asks for the drums of every recording it loads and shows the analyzer's notes ("Downloading the drum separation model (317 MB, only this once): N percent", "Separating the drums: N percent", "Drums separated in 0.5 seconds on the graphics card."). Tests: the overlap-add gives the song back when each segment's stem is the segment; float WAVs read back exactly and resample to the right length; the plug-in's manifest. Marks (Windows, RTX 5070 Ti): 7a MusicDelta Rock against infer.py's stem: processor 122.6 dB, card 65.7 dB (largest difference 0.07 percent of peak); 7b the 4-minute song: processor 72.7 s (limit 240), card 2.33 s (limit 30), 66.0 dB; 7c the analyzer on its own processor, asked as the window asks: answered in 9.6 s on the card (engine build from the cache included, separation 0.47 s), and again from the stem file in 0.045 s. First real downloads: the separation model 38.3 s (317 MB), the plug-in 13.5 s. 56/0 and 44 marks on Windows; the app builds with no warnings. Linux (WSL): 55/0 and 41 marks with 7a 122.4 dB and 7b 76.1 s on the processor, the card skipped; it ran only with LD_LIBRARY_PATH set, because simple_onnx's Linux linker flag lacked the run path, and simple_onnx's tensor code drew four C warnings: both fixed in simple_onnx 1.3.1 (24/0 on Windows and Linux; PR #5 merged 2026-12-04). | simple_drums core |
| 3c | Drums solo and drums muted. The player plays the stem, or the song minus the stem, through the same stretch path, switched without a gap. **Built 2026-12-06.** simple_stretch 0.2.0 gives STRETCH_PLAYER a companion: a second track as long as the song, stretched with the same positions, windows and fades, so the two never drift apart, and mixed by `set_mix (song gain, companion gain)`, reached over 10 ms (all 1 and 0, solo 0 and 1, muted 1 and -1; at 1 and 0 the output is the song's bit for bit). Its marks 10a to 10f: the song less a copy of itself is exact silence; a switch ramps linearly over 441 frames (2.5e-9 from the ideal); 19/0, 86 PASS, 4 ACCEPTED on Windows and Linux. The window hands the worker the stem with the song's serial (a stem for a song since replaced is ignored); the worker reads it one decoder read per turn beside playback, checks its rate and channels against the song's, folds it to mono for a mono song, and attaches it when whole. The Drums button and the D key go all, solo, muted. Two changes to 3b: the analyzer now saves the stem at the song's own rate (3e resamples to 44.1 kHz for ADTOF itself), and a stem kept from 3b at another rate is made again; 5.1 and 7.1 songs fold to stereo for the separator the way the player folds them. One bug found on the way: DRUMS_COMMAND limited command kinds to 1 to 11, so the new command failed silently on the control's processor (recorded in the oracle). Marks (Windows): 8a a 240-second song's stem read in 2,400 pieces, opening 10.9 ms, longest piece 35.9 ms (limit 50, half the output's 100 ms lead); 8b a 10 ms block with the stem 0.026 ms median (limit 0.2); 8c all, solo, muted, all while playing at 75 percent, switched at output frames 44,544, 124,416 and 204,800: 280,000 frames bit-identical to the stretched player switched at the same frames, 0 underruns; 8d drums muted against the rest of the song stretched alone: largest difference 3.0e-8. 59/0 and 48 marks on Windows; Linux (WSL) 59/0, 46 marks and the card skipped (8a 323 pieces, longest 13.5 ms); both apps build with no warnings on both. macOS (MACMINI, 9278cdd): 59/0, 43 marks and 2 skipped (7 and 7c: the test songs are not on the Mac yet), 8a to 8d pass (8a longest piece 0.08 ms), simple_stretch 0.2.0 19/0 with the same marks, and both builds have no warnings. | worker, window |
| 3d | Beats and bars. Beat This! features from simple_dsp, peak picking, and the beats become DRUM_TIME_MAP points; bar lines in the lane and waveform views; loops snap to them. Pieces under 29.8 seconds are padded the way S4 found they must be. Marks: S4's MDB beat and downbeat figures. | simple_drums core |
| 3e | Transcription. ADTOF on the drum stem (S7's best order), hits with time, drum and strength, quantized to the beat grid into a DRUM_SCORE, so the notation, kit and lane views work on any recording. Without the ADTOF license, the steps before still work and the score stays empty. Marks: S7's MDB F-measures (0.919 / 0.844 / 0.797). | simple_drums core |
| 3f | Editing. Click a hit to change its drum or strength, add or remove hits, undo; weak hits shown faintly; save through the Phase 2 exports. | window |
| 3g | Cache. Each song's stem, beats and hits are kept in the data folder under the song's hash, so a song opens instantly the second time. | simple_drums core |

### Phase 4: Play along and get graded
Electronic kit over MIDI first (exact), then a microphone on an acoustic kit. Per-hit timing,
per-loop score, auto-advance on the speed ladder, practice history.

### Phase 5: Paper and polish
PDF or photo of drum sheet music via an optical music recognition spike; installer; Mac and Linux
checks.

## 7. Decisions for Larry

| ID | Question | Options | Lean |
|---|---|---|---|
| D-001 | Stretch engine | (a) pure Eiffel (WSOLA, with transient handling); (b) Signalsmith via a C shim | Spike S1 decides; Eiffel if it is good enough |
| D-002 | Platforms | All three from the start, or Windows first | **DECIDED 2026-11-27 (Larry): all three** |
| D-003 | Your kit | Electronic kit with MIDI out, acoustic kit, or both | **DECIDED 2026-11-27 (Larry): electronic kit.** Phase 4 is MIDI input; microphone grading drops to optional |
| D-004 | Library split | `simple_stretch`, `simple_video`, `simple_midi` as their own libraries | Yes: each is reusable (Prompter, Reel and Bible audio could use the stretch) |
| D-005 | Where songs come from | Local files you own; system-audio capture of what plays on the PC (personal practice) | Local files first |

## 8. Risks
| Risk | Mitigation |
|---|---|
| Transcription misses or confuses hits (open hi-hat, ghost notes, fills) | Show strength; easy edit; listen to drums solo; the score is a draft, the stem is the truth |
| Stretching smears drum attacks at slow speeds | Spike S1; transient-preserving method; for score songs, samples avoid stretching entirely |
| Model sizes (about 400 MB in all) and CPU time | Download on first use; analyze once and cache; GPU provider later |
| Video breadth (codecs) | Media Foundation first; ffmpeg pipe as the fallback |
| Model licenses | Confirm each before shipping; MIT preferred |
