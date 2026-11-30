# Test fixtures

- `groove_jazz_fusion_96.mid` (drummer7/session2/114_jazz-fusion_96_beat_4-4.mid) and
  `groove_merengue_5_8.mid` (drummer5/session1/8_latin-venezuelan-merengue_162_beat_5-8.mid)
  come from the Groove MIDI Dataset by Jon Gillick, Adam Roberts, Jesse Engel, Mark Gurevich
  and David Bamman (Google Magenta), https://magenta.tensorflow.org/datasets/groove, under the
  Creative Commons Attribution 4.0 International license
  (https://creativecommons.org/licenses/by/4.0/). Recorded on a Roland TD-11; unchanged.
- `groove_format0.mid` and `smpte25.mid` are simple_midi's own fixtures, built byte by byte by
  its `testing/fixtures/make_fixtures.py` (MIT).
- `musicxml/73a-Percussion.xml` is test 73a of the (unofficial) MusicXML Test Suite by Reinhold
  Kainhofer, as published with LilyPond
  (https://lilypond.org/doc/v2.25/input/regression/musicxml/collated-files), under the MIT
  license; its copyright notice and license are in `musicxml/LICENSE-musicxml-test-suite.txt`.
  Unchanged.
- `musicxml/kit_chart.musicxml` was written by hand for simple_drums from the MusicXML 4.0
  reference, in the layout Finale uses for a drum set (bass clef, X instrument ids, 1-based
  midi-unpitched). Same license as simple_drums.
