# Shared scoring: same rule as S3 (mir_eval.onset.f_measure, window 0.05 s, per track; tracks with no reference of a class are left out).
import os, json, numpy as np, mir_eval
ANN = {"KD": "kick", "SD": "snare", "HH": "hihat"}
JAZZ = ("CoolJazz", "ModalJazz", "FreeJazz", "SwingJazz")
def ref(cdir, base):
    d = {v: [] for v in ANN.values()}
    for line in open(os.path.join(cdir, base + "_class.txt")):
        p = line.split()
        if len(p) >= 2 and p[1] in ANN: d[ANN[p[1]]].append(float(p[0]))
    return {k: np.array(sorted(v)) for k, v in d.items()}
def score(cdir, est_by_track, label):
    """est_by_track: {base: {class: array of onset seconds}}. Prints mean per-track F, pooled F, jazz."""
    per = {}; tp = {k: 0 for k in ANN.values()}; ne = dict(tp); nr = dict(tp)
    for base, est in sorted(est_by_track.items()):
        r = ref(cdir, base); row = {}
        for k in ANN.values():
            e = np.array(est[k]); rf = r[k]
            nr[k] += len(rf); ne[k] += len(e)
            if len(rf) and len(e): tp[k] += len(mir_eval.util.match_events(rf, e, 0.05))
            row[k] = None if len(rf) == 0 else (float(mir_eval.onset.f_measure(rf, e, window=0.05)[0]) if len(e) else 0.0)
        per[base] = row
    print("== %s: %d tracks" % (label, len(per)))
    out = {"label": label, "per_track": per}
    for k in ANN.values():
        v = [x[k] for x in per.values() if x[k] is not None]
        P = tp[k] / max(ne[k], 1); R = tp[k] / max(nr[k], 1); F = 2 * P * R / max(P + R, 1e-9)
        jz = [per[b][k] for b in per if b.split("_")[-1] in JAZZ and per[b][k] is not None]
        print("  %-6s mean per-track F %.4f (n=%d) | pooled P %.3f R %.3f F %.3f | jazz mean F %.3f (n=%d) | ref %d est %d" %
              (k, np.mean(v), len(v), P, R, F, np.mean(jz) if jz else float("nan"), len(jz), nr[k], ne[k]))
        out[k] = {"mean": float(np.mean(v)), "pooled_F": F, "jazz": float(np.mean(jz)) if jz else None}
    for b, row in per.items():
        print("   ", b, " ".join("%s=%s" % (k, "n/a" if v is None else "%.2f" % v) for k, v in row.items()))
    return out
