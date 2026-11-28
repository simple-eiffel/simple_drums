# usage: python score_magenta.py <stem_dir> <class_dir> <out.json>   (scores the .midi files written by run_magenta.py)
import sys, os, glob, json, collections, pretty_midi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scorelib import score
stems, cdir, outj = sys.argv[1:4]
# 8-hit output pitches (drum_mappings.py HIT_MAPS['8-hit']): kick [36]; snare [38,40,37,39]; hi-hat group [46,26,42,22,44,54,70]
GROUP = {36: "kick", 38: "snare", 40: "snare", 37: "snare", 39: "snare", 46: "hihat", 26: "hihat", 42: "hihat", 22: "hihat", 44: "hihat", 54: "hihat", 70: "hihat"}
est = {}; hist = collections.Counter()
for f in sorted(glob.glob(os.path.join(stems, "*_drumstem.wav.midi"))):
    base = os.path.basename(f)[:-len("_drumstem.wav.midi")]
    e = {"kick": [], "snare": [], "hihat": []}
    for inst in pretty_midi.PrettyMIDI(f).instruments:
        for n in inst.notes:
            hist[n.pitch] += 1
            if n.pitch in GROUP: e[GROUP[n.pitch]].append(n.start)
    est[base] = {k: sorted(v) for k, v in e.items()}
print("output pitch histogram:", dict(sorted(hist.items())))
res = score(cdir, est, "Magenta OaF Drums (E-GMD) on Demucs drums stem, full mix input, default thresholds 0.5")
json.dump({"result": res, "onsets": est}, open(outj, "w"))
