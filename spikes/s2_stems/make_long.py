# usage: python make_long.py <mix_dir> <out_wav> name1 name2 ...
# Joins MDB Drums full mixes end to end (16-bit, 44.1 kHz stereo) into one test song.
import sys, os, numpy as np, soundfile as sf
d, out = sys.argv[1], sys.argv[2]
parts = []
for n in sys.argv[3:]:
    a, sr = sf.read(os.path.join(d, n + "_MIX.wav"), dtype="int16", always_2d=True)
    assert sr == 44100 and a.shape[1] == 2
    parts.append(a)
j = np.concatenate(parts)
sf.write(out, j, 44100, subtype="PCM_16")
print("joined", len(parts), "mixes:", j.shape[0], "frames =", j.shape[0] / 44100.0, "s; joins at frames", np.cumsum([len(p) for p in parts])[:-1].tolist())
