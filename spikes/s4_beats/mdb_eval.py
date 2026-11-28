"""S4 context: Eiffel pipeline output against the human beat annotations that ship with MDB Drums (column 2 = beat number in the bar;
1 = downbeat). F-measure at 70 ms, greedy one-to-one. Also the official beat_this result against the same annotations.
usage: python mdb_eval.py <ann_dir> <ref_dir> <eif_dir>
"""
import sys, os, glob
import numpy as np
ann_dir, ref_dir, eif_dir = sys.argv[1:4]
tol = 0.070
def fmeasure(truth, est):
    truth = np.sort(truth); est = np.sort(est)
    used = np.zeros(len(est), bool); tp = 0
    for t in truth:
        d = np.abs(est - t); d[used] = np.inf
        if len(d) and d.min() <= tol:
            used[d.argmin()] = True; tp += 1
    p = tp / max(len(est), 1); r = tp / max(len(truth), 1)
    return 2 * p * r / (p + r) if p + r else 0.0
def load_eif(p): return np.loadtxt(p, ndmin=1, dtype=np.int64) / 1e6
rows = []
print(f"{'track':26s} {'ann beats':>9s} {'ann down':>8s} | {'Eiffel beat F':>13s} {'down F':>7s} | {'official beat F':>15s} {'down F':>7s}")
for p in sorted(glob.glob(os.path.join(ann_dir, "*_MIX.beats"))):
    name = os.path.basename(p)[:-len(".beats")]
    a = np.loadtxt(p, ndmin=2)
    tb = a[:, 0]; td = a[a[:, 1] == 1, 0]
    eb = load_eif(os.path.join(eif_dir, name + ".beat.txt")); ed = load_eif(os.path.join(eif_dir, name + ".down.txt"))
    rb = np.loadtxt(os.path.join(ref_dir, name + ".ref.beat.txt"), ndmin=1); rd = np.loadtxt(os.path.join(ref_dir, name + ".ref.down.txt"), ndmin=1)
    r = (fmeasure(tb, eb), fmeasure(td, ed), fmeasure(tb, rb), fmeasure(td, rd))
    rows.append(r)
    print(f"{name:26s} {len(tb):9d} {len(td):8d} | {r[0]:13.3f} {r[1]:7.3f} | {r[2]:15.3f} {r[3]:7.3f}")
m = np.mean(rows, axis=0)
print(f"{'MEAN over ' + str(len(rows)) + ' tracks':26s} {'':9s} {'':8s} | {m[0]:13.3f} {m[1]:7.3f} | {m[2]:15.3f} {m[3]:7.3f}")
