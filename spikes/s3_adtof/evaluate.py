# usage: python evaluate.py <repo> <weights> <onnx> <mdb_audio_root> <mdb_class_dir> <cache_dir> <out.json>
import sys, os, json, glob, numpy as np, torch, onnxruntime as ort, mir_eval
from common import *
repo, w, onnx_path, aroot, cdir, cache, outj = sys.argv[1:8]
os.makedirs(cache, exist_ok=True)
A = load_port(repo)
m, _ = build_model(A, w)
sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
proc = A.model.create_adtof_processor() if hasattr(A, "model") else None
from adtof_pytorch.audio import create_adtof_processor
proc = create_adtof_processor()
ANN = {"KD": 35, "SD": 38, "HH": 42, "TT": 47, "CY": 49}
NAME = {35: "kick", 38: "snare", 42: "hihat", 47: "toms", 49: "cymbals"}
def ref(track):
    d = {k: [] for k in ANN}
    for line in open(os.path.join(cdir, track + "_class.txt")):
        p = line.split()
        if len(p) >= 2 and p[1] in d: d[p[1]].append(float(p[0]))
    return {ANN[k]: np.array(sorted(v)) for k, v in d.items()}
res = []
tracks = sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(aroot, "full_mix", "*_MIX.wav")))
for tr in tracks:
    base = tr.replace("_MIX", "")
    r = ref(base)
    for kind, path in (("full_mix", os.path.join(aroot, "full_mix", tr + ".wav")),
                       ("drum_only", os.path.join(aroot, "drum_only", base + "_Drum.wav"))):
        if not os.path.exists(path): continue
        cf = os.path.join(cache, os.path.basename(path) + ".npy")
        if os.path.exists(cf): feat = np.load(cf)
        else:
            feat = proc.process_audio(path); np.save(cf, feat)
        x = feat[None].astype(np.float32)
        with torch.no_grad(): pt = m(torch.from_numpy(x)).numpy()
        ox = sess.run(None, {"features": x})[0]
        peak = float(np.abs(pt).max()); mx = float(np.abs(pt - ox).max())
        ppt, pox = picks(A, pt), picks(A, ox)
        same = all(np.array_equal(np.array(ppt[k]), np.array(pox[k])) for k in ppt)
        row = {"track": base, "kind": kind, "frames": int(feat.shape[0]), "pt_peak": peak, "max_abs_diff": mx,
               "diff_pct_of_peak": 100 * mx / peak, "picks_identical": bool(same),
               "n_ref": {NAME[k]: int(len(v)) for k, v in r.items()}, "n_est": {NAME[k]: len(v) for k, v in pox.items()}}
        for k in NAME:
            est = np.array(pox[k]); rf = r[k]
            if len(rf) == 0: row["F_" + NAME[k]] = None; continue
            row["F_" + NAME[k]] = float(mir_eval.onset.f_measure(rf, est, window=0.05)[0]) if len(est) else 0.0
        res.append(row)
        print(base, kind, "frames", row["frames"], "diff%%=%.4f" % row["diff_pct_of_peak"], "same_picks", same,
              " ".join("%s=%s" % (NAME[k], "n/a" if row["F_" + NAME[k]] is None else "%.3f" % row["F_" + NAME[k]]) for k in NAME), flush=True)
json.dump(res, open(outj, "w"), indent=1)
for kind in ("full_mix", "drum_only"):
    rows = [x for x in res if x["kind"] == kind]
    print("==", kind, "tracks", len(rows))
    for k in NAME.values():
        v = [x["F_" + k] for x in rows if x["F_" + k] is not None]
        print("  mean F %-8s %.4f over %d tracks (min %.3f, max %.3f)" % (k, np.mean(v), len(v), min(v), max(v)))
    print("  worst parity diff %% of peak: %.4f; picks identical on %d of %d" % (max(x["diff_pct_of_peak"] for x in rows), sum(x["picks_identical"] for x in rows), len(rows)))
