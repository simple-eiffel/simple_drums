# S9 named patterns: a first pass (2026-11-29)

Larry asked: can the app find the named patterns in a song's drums, cut them out, and show them by name and by picture, to build muscle memory, naming and sight reading?

## Verdict

**The mechanism works; the naming is right where the drummer plays a stock pattern, and honest where they don't.** This is a first pass, judged by reading the grids. No dataset labels bars with pattern names, so there is no score to report.

## Method

- Input: the MDB Drums hand annotations for 23 songs (every hit labeled by instrument, every beat numbered in its bar), so naming is tested without transcription errors.
- Each bar's hits are snapped to a grid of 12 ticks a beat, which holds both 16ths and triplets. A bar swings when its off-beat notes fall on the third triplet rather than the straight "and". Bars with too few off-beat notes to tell take the song's feel.
- Rules name each bar, with modifiers ("crash on 1", "open hi-hat on 4&", "ghost notes", "fill on beat 4"). Names so far:
  - money beat (8th-note rock beat), 16th-note groove, quarter-note groove
  - four on the floor (and disco), half-time, Motown, punk/polka
  - shuffle, jazz ride, jazz comping, brush pattern, reggae one drop
  - fills (8th, 16th, triplet)
- Bars with the same name merge into sections. Each name gets one card:
  - its most common form
  - the bars where it plays
  - its variations, in counts ("snare adds 2a, 3e; kick drops 1&")
- Each song's PNG sheet has a colored map of the bars and the cards. Each card shows the name, the kick and snare count, one bar of drum notation (hands stems up, feet stems down, beamed by beat, swing written as straight 8ths marked "Swing") and a step grid counted "1 e & a" or "1 trip let".

Files: `s9_patterns.py` (Python with pycairo, a prototype for the Eiffel views), `out/<song>.png`, `out/<song>.txt` (every bar), `out/SUMMARY.txt`, `out/run.log`.

## Results (out/SUMMARY.txt)

| Looks right | Honest "no stock name" | Wrong or doubtful |
|---|---|---|
| Rock, Hendrix, Grunge, Britpop, Shadows: money beat | Beatles: a floor-tom groove | Grunge bars 17 and 19: a build-up (kick 8ths, snare and floor tom together) called four on the floor; that rule should require time-keeping |
| Rockabilly, Country: shuffle | Zeppelin: a syncopated kick | Disco: kick on 1 and 3 with 16th hi-hats. Named correctly, but this recording is not the disco pattern its title suggests |
| Cool Jazz: brush pattern, hi-hat foot on 2 and 4 | Latin Jazz: no Latin rules yet (songo, bossa nova, baião, clave) | Speed Metal: "Motown" (snare on every beat) is the right grid but the wrong word for metal |
| Swing Jazz, Bebop: jazz comping, hi-hat foot on 2 and 4 | Free, Fusion and Modal jazz: mostly free playing | Reggae: four on the floor (that is the reggae "steppers" beat, which needs its own name) |
| Gospel, Punk: quarter-note backbeat groove | | |

## What it shows

1. The pictures work: a name, a count, notation and a grid together, with the variations spelled out, read like a teacher's handout.
2. A name for a pattern needs context: the same grid is "Motown" in soul, a "two-step" in metal and "steppers" in reggae. Names should depend on the style as well as the grid.
3. Many real grooves are signatures without a stock name. They still get a card, and the learner should be able to name one and keep that name, as with stickings.

## Next

- Rules: time-keeping required for four on the floor; Latin (songo, bossa nova, baião, clave), train beat, half-time shuffle, Purdie shuffle, blast beat, steppers; fills by kind and length.
- Run it on transcriptions (ADTOF output) of Larry's songs, where wrong hits will test how robust the names are.
- The Eiffel version belongs with the Phase 2 views: the kit view plays the pattern, the card shows it, and the sticking layer (research/STICKING_RESEARCH.md) adds R and L under the notes.
