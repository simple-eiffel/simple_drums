# TUNED ON TEST, NOT ADMISSIBLE. One-dimensional threshold sweep per class for ADTOF on the Demucs stems, to show headroom only.
# usage: python tuned_sweep.py <adtof_repo> <onnx> <class_dir> <stem_dir>
import sys, os, glob, numpy as np, onnxruntime as ort, io, contextlib
sys.path.insert(0, "D:/prod/simple_drums/spikes/s3_adtof")
from common import load_port
from scorelib import score
repo, onnx_path, cdir, stems = sys.argv[1:5]
A = load_port(repo); sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
from adtof_pytorch.audio import create_adtof_processor
proc = create_adtof_processor(); acts = {}
for f in sorted(glob.glob(os.path.join(stems, "*_drumstem.wav"))):
    acts[os.path.basename(f)[:-len("_drumstem.wav")]] = sess.run(None, {"features": proc.process_audio(f)[None].astype(np.float32)})[0]
base = list(A.FRAME_RNN_THRESHOLDS); print("published thresholds (kick,snare,toms,hihat,cymbals):", base)
LAB = A.LABELS_5; idx = {35: 0, 38: 1, 42: 3}; names = {35: "kick", 38: "snare", 42: "hihat"}
def run(th):
    p = A.PeakPicker(thresholds=th, fps=100); est = {}
    for t, a in acts.items():
        r = p.pick(a, labels=LAB)[0]; est[t] = {names[k]: list(r[k]) for k in names}
    with contextlib.redirect_stdout(io.StringIO()): res = score(cdir, est, "x")
    return res
for k in (35, 38, 42):
    for v in (0.08, 0.12, 0.16, 0.20, 0.22, 0.24, 0.28, 0.32, 0.36, 0.40, 0.50):
        th = list(base); th[idx[k]] = v; r = run(th)
        print("TUNED ON TEST, NOT ADMISSIBLE: %-6s threshold %.2f -> mean F %.4f" % (names[k], v, r[names[k]]["mean"]))
