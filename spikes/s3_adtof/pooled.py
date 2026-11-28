# usage: python pooled.py <repo> <onnx> <class_dir> <cache_dir>   (pooled counts over all tracks, plus the two zero-F hi-hat tracks)
import sys, os, glob, numpy as np, onnxruntime as ort, mir_eval
from common import *
repo, onnx_path, cdir, cache = sys.argv[1:5]
A = load_port(repo); sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
ANN = {"KD": 35, "SD": 38, "HH": 42}; NAME = {35: "kick", 38: "snare", 42: "hihat"}
for kind, suffix in (("full_mix", "_MIX.wav"), ("drum_only", "_Drum.wav")):
    tp = {k: 0 for k in NAME}; ne = dict(tp); nr = dict(tp)
    for f in sorted(glob.glob(os.path.join(cache, "*" + suffix + ".npy"))):
        base = os.path.basename(f)[:-len(suffix) - 4]
        pk = picks(A, sess.run(None, {"features": np.load(f)[None].astype(np.float32)})[0])
        ref = {35: [], 38: [], 42: []}
        for line in open(os.path.join(cdir, base + "_class.txt")):
            p = line.split()
            if len(p) >= 2 and p[1] in ANN: ref[ANN[p[1]]].append(float(p[0]))
        for k in NAME:
            r = np.array(sorted(ref[k])); e = np.array(pk[k]); nr[k] += len(r); ne[k] += len(e)
            if len(r) and len(e):
                tp[k] += len(mir_eval.util.match_events(r, e, 0.05))
        if kind == "full_mix" and base in ("MusicDelta_FreeJazz", "MusicDelta_ModalJazz", "MusicDelta_CoolJazz"):
            print("  %s hihat: reference %d, estimated %d" % (base, len(ref[42]), len(pk[42])))
    print("==", kind, "pooled over all tracks")
    for k in NAME:
        P = tp[k]/max(ne[k], 1); R = tp[k]/max(nr[k], 1); F = 2*P*R/max(P+R, 1e-9)
        print("  %-6s ref %5d est %5d matched %5d  P %.3f R %.3f F %.3f" % (NAME[k], nr[k], ne[k], tp[k], P, R, F))
