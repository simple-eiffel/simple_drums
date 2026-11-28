"""S4 drift test. Ground truth: the official beats and downbeats of the UNSTRETCHED track (official beat_this), mapped through the
known time map written by the driver (piecewise linear between block edges). Tested: the Eiffel pipeline on the drifting file.
usage: python drift_eval.py <ref_dir> <eif_dir> <drift_dir> <orig_name> <drift_name> [also_ref_dir_for_official_on_drift]
Reports beat F-measure (greedy one-to-one match, 70 ms), downbeat F-measure, and the whole-beat shift check:
for each mapped reference downbeat the nearest detected downbeat is found; offsets are given in beats (local beat period).
"""
import sys, os
import numpy as np
ref_dir, eif_dir, drift_dir, orig, drift = sys.argv[1:6]
ref2 = sys.argv[6] if len(sys.argv) > 6 else None
tol = 0.070
lines = open(os.path.join(drift_dir, drift + ".map")).read().split("\n")
rate = int(lines[0].split()[1])
pts = np.array([[float(v) for v in ln.split()[:2]] for ln in lines[1:] if ln.strip()])
in_s, out_s = pts[:, 0] / rate, pts[:, 1] / rate
def mapit(t): return np.interp(t, in_s, out_s)
def load_ref(p): return np.loadtxt(p, ndmin=1)
def load_eif(p): return np.loadtxt(p, ndmin=1, dtype=np.int64) / 1e6
def fmeasure(truth, est, tol):
    truth = np.sort(truth); est = np.sort(est)
    used = np.zeros(len(est), bool); tp = 0
    for t in truth:
        d = np.abs(est - t); d[used] = np.inf
        if len(d) and d.min() <= tol:
            used[d.argmin()] = True; tp += 1
    p = tp / max(len(est), 1); r = tp / max(len(truth), 1)
    return (2 * p * r / (p + r) if p + r else 0.0), p, r, tp
def evaluate(label, est_b, est_d):
    tb = mapit(load_ref(os.path.join(ref_dir, orig + ".ref.beat.txt")))
    td = mapit(load_ref(os.path.join(ref_dir, orig + ".ref.down.txt")))
    fb = fmeasure(tb, est_b, tol); fd = fmeasure(td, est_d, tol)
    print(f"[{label}] truth beats {len(tb)}, found {len(est_b)}; beat F {fb[0]:.3f} (precision {fb[1]:.3f}, recall {fb[2]:.3f}); "
          f"truth downbeats {len(td)}, found {len(est_d)}; downbeat F {fd[0]:.3f} (precision {fd[1]:.3f}, recall {fd[2]:.3f})")
    # whole-beat shift: for each truth downbeat, nearest detected downbeat, in units of the local beat period
    per = np.diff(tb); shifts = []
    for t in td:
        i = int(np.searchsorted(tb, t)); i = min(max(i, 1), len(per)); p = per[i - 1]
        if len(est_d) == 0: continue
        j = np.abs(est_d - t).argmin(); shifts.append((est_d[j] - t) / p)
    shifts = np.array(shifts)
    near = int((np.abs(shifts) <= tol / np.median(per)).sum())
    oneoff = int(((np.abs(shifts) > 0.6) & (np.abs(shifts) < 1.4)).sum())
    print(f"[{label}] truth downbeats with a detected downbeat within 70 ms: {near}/{len(td)}; "
          f"nearest detected downbeat one beat (0.6 to 1.4 beat periods) away: {oneoff}; median offset {np.median(shifts):+.3f} beat, "
          f"largest {np.abs(shifts).max():.2f} beat")
    # phase of the downbeat inside the bar: for each detected downbeat, beat index parity within the detected beats
    return fb, fd, near, oneoff
est_b = load_eif(os.path.join(eif_dir, drift + ".beat.txt")); est_d = load_eif(os.path.join(eif_dir, drift + ".down.txt"))
print(f"{drift}: speed map {len(pts)-1} blocks, input {in_s[-1]:.2f} s -> output {out_s[-1]:.2f} s")
evaluate("Eiffel pipeline on the drifting file", est_b, est_d)
if ref2:
    evaluate("official beat_this on the drifting file", load_ref(os.path.join(ref2, drift + ".ref.beat.txt")), load_ref(os.path.join(ref2, drift + ".ref.down.txt")))
