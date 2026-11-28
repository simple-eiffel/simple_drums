# usage: python evaluate_stems.py <adtof_repo> <weights> <onnx> <class_dir> <stem_dir> <feat_cache> <out.json>
# ADTOF (published thresholds) on the Demucs drums stems. Also checks PyTorch vs ONNX parity on every stem.
import sys, os, glob, json, numpy as np, torch, onnxruntime as ort
sys.path.insert(0, "D:/prod/simple_drums/spikes/s3_adtof")
from common import load_port, build_model, picks
from scorelib import score
repo, w, onnx_path, cdir, stems, cache, outj = sys.argv[1:8]
os.makedirs(cache, exist_ok=True)
A = load_port(repo); m, _ = build_model(A, w)
sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
from adtof_pytorch.audio import create_adtof_processor
proc = create_adtof_processor()
CL = {35: "kick", 38: "snare", 42: "hihat"}
est = {}; worst = 0.0; same_all = 0; n = 0
for f in sorted(glob.glob(os.path.join(stems, "*_drumstem.wav"))):
    base = os.path.basename(f)[:-len("_drumstem.wav")]
    feat = proc.process_audio(f)
    x = feat[None].astype(np.float32)
    with torch.no_grad(): pt = m(torch.from_numpy(x)).numpy()
    ox = sess.run(None, {"features": x})[0]
    d = 100 * np.abs(pt - ox).max() / np.abs(pt).max(); worst = max(worst, d)
    ppt, pox = picks(A, pt), picks(A, ox)
    same = all(np.array_equal(np.array(ppt[k]), np.array(pox[k])) for k in ppt); same_all += same; n += 1
    est[base] = {CL[k]: list(pox[k]) for k in CL}
    print(base, "frames", feat.shape[0], "parity diff %.4f%% of peak" % d, "same_picks", same, flush=True)
print("parity: worst %.4f%% of peak; identical picks on %d of %d" % (worst, same_all, n))
res = score(cdir, est, "ADTOF on Demucs drums stem, full mix input")
json.dump({"result": res, "onsets": est}, open(outj, "w"))
