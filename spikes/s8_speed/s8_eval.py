# Spike S8: transcription at several playback speeds, scored against MDB Drums.
# usage: python s8_eval.py <port_repo> <onnx> <mdb_root> <stems_dir> <wav_dir> <cache_dir> <out_json>
# <mdb_root> is the "MDB Drums" folder; <wav_dir> holds s8_speed.exe output (<name>__s050.wav ...).
import sys, os, json, glob, time
import numpy as np, onnxruntime as ort, mir_eval, librosa

repo, onnx_path, mdb, stems, wavdir, cache, outj = sys.argv[1:8]
sys.path.insert(0, os.path.join(repo, "src"))
import adtof_pytorch as A
from adtof_pytorch.audio import create_adtof_processor

os.makedirs(cache, exist_ok=True)
proc = create_adtof_processor()
sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
LABELS = list(A.LABELS_5)
THR = list(A.FRAME_RNN_THRESHOLDS)
NAME = {35: "kick", 38: "snare", 42: "hihat", 47: "toms", 49: "cymbals"}
ANN = {"KD": 35, "SD": 38, "HH": 42, "TT": 47, "CY": 49}
SR, HOP = 44100, 441
W_SPEEDS = [0.5, 0.75, 1.0, 1.25, 1.5]
T_SPEEDS = [0.5, 0.75, 1.25, 1.5]
GRID = [round(x, 2) for x in np.arange(0.05, 0.605, 0.01)]

def tag(s): return "%03d" % round(s * 100)
def feats(y): return proc.apply_filterbank(proc.compute_stft(y)).T[:, :, None].astype(np.float32)
def act(f): return sess.run(None, {"features": f[None]})[0][0]
def cached(key, fn):
    p = os.path.join(cache, key + ".npy")
    if os.path.exists(p): return np.load(p)
    a = fn(); np.save(p, a); return a

def pick(a, fps=100, thr=None):
    pp = A.PeakPicker(thresholds=thr if thr is not None else THR, fps=fps)
    r = pp.pick(a, labels=LABELS)[0]
    return {int(k): np.array(sorted(v)) for k, v in r.items()}

def pick_irregular(a, times, fps, thr=None):
    # `a' sampled at the sorted `times' (about `fps' per second); peaks are picked on the
    # sequence as if uniform, then mapped back to the true times.
    r = pick(a, fps, thr)
    out = {}
    for k, v in r.items():
        idx = np.clip(np.round(np.asarray(v) * fps).astype(int), 0, len(times) - 1)
        t = times[idx]
        out[k] = np.array(sorted(t[t >= 0]))
    return out

def ref_of(base):
    d = {v: [] for v in ANN.values()}
    for line in open(os.path.join(mdb, "annotations", "class", base + "_class.txt")):
        p = line.split()
        if len(p) >= 2 and p[1] in ANN: d[ANN[p[1]]].append(float(p[0]))
    return {k: np.array(sorted(v)) for k, v in d.items()}

def f_of(ref, est, win):
    if len(ref) == 0: return None
    if len(est) == 0: return 0.0
    return float(mir_eval.onset.f_measure(ref, np.asarray(est), window=win)[0])

def conditions(base, src, path, wav_stem):
    """Every condition's activations for one input; returns {cond: (est_dict, activation_on_100fps_grid_or_None)}."""
    out, grid_acts = {}, {}
    y = proc.load_audio(path)
    n = len(y)
    aB = cached(f"{src}_{base}_B", lambda: act(feats(y)))
    out["B"] = pick(aB)
    grid_acts["B"] = aB
    tgrid = np.arange(aB.shape[0]) / 100.0
    for s in W_SPEEDS:
        wp = os.path.join(wavdir, f"{wav_stem}__s{tag(s)}.wav")
        a = cached(f"{src}_{base}_W{tag(s)}", lambda: act(feats(proc.load_audio(wp))))
        e = pick(a)
        out[f"W{tag(s)}"] = {k: v * s for k, v in e.items()}
        t_orig = np.arange(a.shape[0]) / 100.0 * s
        grid_acts[f"W{tag(s)}"] = np.stack([np.interp(tgrid, t_orig, a[:, c]) for c in range(a.shape[1])], axis=1)
    for s in T_SPEEDS:
        target = int(round(SR / s))
        a = cached(f"{src}_{base}_T{tag(s)}", lambda: act(feats(librosa.resample(y, orig_sr=SR, target_sr=target).astype(np.float32))))
        e = pick(a)
        out[f"T{tag(s)}"] = {k: v * SR / target for k, v in e.items()}
    # O: frame grid shifted by 0, 1/4, 1/2, 3/4 of a hop, interleaved to 400 per second
    ts, acts = [], []
    for k in range(4):
        d = int(round(k * HOP / 4))
        a = cached(f"{src}_{base}_O{k}", lambda: act(feats(np.concatenate([np.zeros(d, np.float32), y]))))
        ts.append((np.arange(a.shape[0]) * HOP - d) / SR); acts.append(a)
    t_all = np.concatenate(ts); a_all = np.concatenate(acts)
    order = np.argsort(t_all, kind="stable")
    out["O"] = pick_irregular(a_all[order], t_all[order], 400)
    # E: activations of B and every W speed, mapped to the original grid and averaged, picked once
    aE = np.mean([grid_acts["B"]] + [grid_acts[f"W{tag(s)}"] for s in W_SPEEDS if s != 1.0], axis=0)
    out["E"] = pick(aE)
    return out, aB, n

t0 = time.time()
tracks = sorted(os.path.basename(f)[:-8] for f in glob.glob(os.path.join(mdb, "audio", "full_mix", "*_MIX.wav")))
rows = {"mix": {}, "stem": {}}
thr_tables = {"mix": {}, "stem": {}}   # base -> class -> threshold -> F50
close_pairs = {NAME[k]: 0 for k in NAME}
for base in tracks:
    ref = ref_of(base)
    for k in NAME:
        r = ref[k]
        if len(r) > 1: close_pairs[NAME[k]] += int(np.sum(np.diff(r) < 0.040))
    for src, path, wstem in (("mix", os.path.join(mdb, "audio", "full_mix", base + "_MIX.wav"), base + "_MIX"),
                             ("stem", os.path.join(stems, base + "_drumstem.wav"), base + "_drumstem")):
        est, aB, n = conditions(base, src, path, wstem)
        row = {}
        for cond, e in est.items():
            row[cond] = {NAME[k]: {"F50": f_of(ref[k], e[k], 0.05), "F20": f_of(ref[k], e[k], 0.02), "n_est": int(len(e[k]))} for k in NAME}
        rows[src][base] = row
        tbl = {}
        for t in GRID:
            e = pick(aB, thr=[t] * 5)
            for k in NAME: tbl.setdefault(NAME[k], {})[t] = f_of(ref[k], e[k], 0.05)
        thr_tables[src][base] = tbl
        print(f"{src:4s} {base:24s} " + " ".join(f"{c}:{row[c]['kick']['F50'] or 0:.2f}/{row[c]['snare']['F50'] or 0:.2f}/{(row[c]['hihat']['F50'] if row[c]['hihat']['F50'] is not None else float('nan')):.2f}" for c in ("B", "W050", "W100", "W150", "T050", "O", "E")), flush=True)

# L: leave-one-out per-drum threshold on B; M: leave-one-out per-drum best W speed (or B)
for src in rows:
    for base in tracks:
        others = [b for b in tracks if b != base]
        L, M = {}, {}
        for k in NAME.values():
            def mean_at(t):
                v = [thr_tables[src][b][k][t] for b in others if thr_tables[src][b][k][t] is not None]
                return np.mean(v) if v else -1
            best_t = max(GRID, key=mean_at)
            # the held-out track scored at its threshold: rerun picking at that threshold for this class only
            L[k] = best_t
            cands = ["B"] + [f"W{tag(s)}" for s in W_SPEEDS]
            def mean_cond(c):
                v = [rows[src][b][c][k]["F50"] for b in others if rows[src][b][c][k]["F50"] is not None]
                return np.mean(v) if v else -1
            M[k] = max(cands, key=mean_cond)
        rows[src][base]["_L_thr"] = L
        rows[src][base]["_M_choice"] = M
    # score L for each held-out track with its own LOO thresholds
    for base in tracks:
        ref = ref_of(base)
        aB = np.load(os.path.join(cache, f"{src}_{base}_B.npy"))
        thr = [rows[src][base]["_L_thr"][NAME[k]] for k in LABELS]
        e = pick(aB, thr=thr)
        rows[src][base]["L"] = {NAME[k]: {"F50": f_of(ref[k], e[k], 0.05), "F20": f_of(ref[k], e[k], 0.02), "n_est": int(len(e[k]))} for k in NAME}
        rows[src][base]["M"] = {k: rows[src][base][rows[src][base]["_M_choice"][k]][k] for k in NAME.values()}

json.dump({"rows": rows, "close_pairs_under_40ms": close_pairs, "tracks": tracks}, open(outj, "w"), indent=1)

CONDS = ["B"] + [f"W{tag(s)}" for s in W_SPEEDS] + [f"T{tag(s)}" for s in T_SPEEDS] + ["O", "E", "L", "M"]
def summary(src, subset_name, subset):
    print(f"\n== {src}, {subset_name} ({len(subset)} tracks): mean F per track at 50 ms [20 ms]; wins-losses against B at 50 ms")
    print("cond   " + "".join(f"{k:>24s}" for k in ("kick", "snare", "hihat", "toms", "cymbals")))
    for c in CONDS:
        cells = []
        for k in ("kick", "snare", "hihat", "toms", "cymbals"):
            v50 = [rows[src][b][c][k]["F50"] for b in subset if rows[src][b][c][k]["F50"] is not None]
            v20 = [rows[src][b][c][k]["F20"] for b in subset if rows[src][b][c][k]["F20"] is not None]
            w = sum(1 for b in subset if rows[src][b][c][k]["F50"] is not None and rows[src][b][c][k]["F50"] > rows[src][b]["B"][k]["F50"] + 1e-9)
            l = sum(1 for b in subset if rows[src][b][c][k]["F50"] is not None and rows[src][b][c][k]["F50"] < rows[src][b]["B"][k]["F50"] - 1e-9)
            cells.append(f"{np.mean(v50):.3f} [{np.mean(v20):.3f}] {w:2d}-{l:<2d}")
        print(f"{c:6s} " + "".join(f"{x:>24s}" for x in cells))
nonjazz = [b for b in tracks if "Jazz" not in b]
for src in ("mix", "stem"):
    summary(src, "all", tracks)
    summary(src, "non-jazz", nonjazz)
    print("M choices (per drum, how often each source was picked):")
    for k in ("kick", "snare", "hihat", "toms", "cymbals"):
        ch = [rows[src][b]["_M_choice"][k] for b in tracks]
        print(f"  {k:8s} " + ", ".join(f"{c} x{ch.count(c)}" for c in sorted(set(ch))))
    print("L thresholds (median of the 23 leave-one-out choices; published " + ", ".join(f"{NAME[k]} {t}" for k, t in zip(LABELS, THR)) + "):")
    for k in ("kick", "snare", "hihat", "toms", "cymbals"):
        print(f"  {k:8s} {np.median([rows[src][b]['_L_thr'][k] for b in tracks]):.2f}")
print("\nSame-drum reference hit pairs closer than 40 ms, all 23 tracks:", close_pairs)
print(f"elapsed {time.time() - t0:.0f} s")
