"""S4 output parity: Eiffel pipeline against the official beat_this package, same audio.
usage: python compare_beats.py <ref_dir> <eif_dir> [tolerance_ms]
A beat matches when the other list has a time within the tolerance. Recall is the share of reference
times with a match in the Eiffel list; precision is the share of Eiffel times with a match in the reference.
"""
import sys, os, glob
import numpy as np
ref_dir, eif_dir = sys.argv[1:3]
tol = (float(sys.argv[3]) if len(sys.argv) > 3 else 20.0) / 1000.0

def load_ref(p):
    a = np.loadtxt(p, ndmin=1)
    return a
def load_eif(p):
    a = np.loadtxt(p, ndmin=1, dtype=np.int64) if os.path.getsize(p) else np.zeros(0)
    return a / 1e6
def share(a, b):
    if len(a) == 0: return 1.0 if len(b) == 0 else 0.0
    if len(b) == 0: return 0.0
    d = np.abs(a[:, None] - b[None, :]).min(1)
    return float((d <= tol).mean()), int((d <= tol).sum())

rows = []
tot = {"beat": [0, 0, 0, 0], "down": [0, 0, 0, 0]}  # ref n, ref matched, eif n, eif matched
long_tot = {"beat": [0, 0, 0, 0], "down": [0, 0, 0, 0]}  # same, only pieces of at least 1489 mel frames (the graph takes 1500)
print(f"tolerance {tol*1000:.0f} ms")
print(f"{'track':28s} {'frames':>6s} | {'beats ref/eif':>13s} {'recall':>7s} {'prec':>7s} | {'down ref/eif':>12s} {'recall':>7s} {'prec':>7s} | {'max logit diff beat/down':>26s} {'sign flips':>10s}")
worst = 1.0
for p in sorted(glob.glob(os.path.join(ref_dir, "*.ref.beat.txt"))):
    name = os.path.basename(p)[:-len(".ref.beat.txt")]
    if not os.path.exists(os.path.join(eif_dir, name + ".beat.txt")):
        continue
    out = []
    nframes = os.path.getsize(os.path.join(ref_dir, name + ".ref.beatlogit.bin")) // 4
    for kind in ("beat", "down"):
        r = load_ref(os.path.join(ref_dir, f"{name}.ref.{kind}.txt"))
        e = load_eif(os.path.join(eif_dir, f"{name}.{kind}.txt"))
        rec = share(r, e); pre = share(e, r)
        rec_f, rec_n = (rec if isinstance(rec, tuple) else (rec, len(r)))
        pre_f, pre_n = (pre if isinstance(pre, tuple) else (pre, len(e)))
        t = tot[kind] if not name.startswith('long_') else [0, 0, 0, 0]
        t[0] += len(r); t[1] += rec_n; t[2] += len(e); t[3] += pre_n
        if nframes > 1488 and not name.startswith('long_'):
            t = long_tot[kind]; t[0] += len(r); t[1] += rec_n; t[2] += len(e); t[3] += pre_n
        out.append((len(r), len(e), rec_f, pre_f))
        worst = min(worst, rec_f, pre_f)
    lb = np.fromfile(os.path.join(ref_dir, name + ".ref.beatlogit.bin"), dtype="<f4")
    eb = np.fromfile(os.path.join(eif_dir, name + ".beatlogit.bin"), dtype="<f4")
    ld = np.fromfile(os.path.join(ref_dir, name + ".ref.downlogit.bin"), dtype="<f4")
    ed = np.fromfile(os.path.join(eif_dir, name + ".downlogit.bin"), dtype="<f4")
    flips = int(((lb > 0) != (eb > 0)).sum() + ((ld > 0) != (ed > 0)).sum())
    print(f"{name:28s} {len(lb):6d} | {out[0][0]:5d}/{out[0][1]:<5d}  {out[0][2]*100:6.1f}% {out[0][3]*100:6.1f}% | {out[1][0]:4d}/{out[1][1]:<5d}  {out[1][2]*100:6.1f}% {out[1][3]*100:6.1f}% | {np.abs(lb-eb).max():12.4f} {np.abs(ld-ed).max():12.4f} {flips:10d}")
for kind, t in tot.items():
    print(f"POOLED over the 23 MDB mixes, {kind:5s}: reference {t[0]} (matched {t[1]} = {100*t[1]/max(t[0],1):.2f}%), Eiffel {t[2]} (matched {t[3]} = {100*t[3]/max(t[2],1):.2f}%)")
for kind, t in long_tot.items():
    print(f"POOLED over the MDB mixes longer than 1488 frames, {kind:5s}: reference {t[0]} (matched {t[1]} = {100*t[1]/max(t[0],1):.2f}%), Eiffel {t[2]} (matched {t[3]} = {100*t[3]/max(t[2],1):.2f}%)")
print(f"worst single-file share in either direction, either kind: {worst*100:.1f}%")
