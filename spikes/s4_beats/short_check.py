"""S4: short pieces (fewer than 1488 mel frames). The graph has a constant reshape of 1500 x 128 = 192000 values, so it takes
exactly 1500 frames on any provider. This script runs beat_this.onnx on the CPU provider (python onnxruntime) on the OFFICIAL mel
of each short track, filled up to 1500 frames in three ways, and compares the logits and the minimal-peak beats against the
official PyTorch result (which ran the model at the true length).
usage: python short_check.py <onnx> <ref_dir> <pkg_dir> name...
"""
import sys, os
import numpy as np, onnxruntime as ort, torch
onnx, ref_dir, pkg = sys.argv[1:4]
sys.path.insert(0, pkg)
from beat_this.model.postprocessor import Postprocessor
post = Postprocessor(type="minimal")
so = ort.SessionOptions(); so.log_severity_level = 3
sess = ort.InferenceSession(onnx, so, providers=["CPUExecutionProvider"])
def run(x):
    b, d = sess.run(["beat", "downbeat"], {"spect": x[None]})
    return b[0], d[0]
def share(a, b, tol=0.02):
    if len(a) == 0: return 1.0
    if len(b) == 0: return 0.0
    return float((np.abs(a[:, None] - b[None, :]).min(1) <= tol).mean())
print(f"{'track':26s} {'F':>5s} {'fill':>7s} {'max beat logit diff':>20s} {'sign flips':>10s} {'beat recall/prec':>17s} {'down recall/prec':>17s}")
for name in sys.argv[4:]:
    mel = np.fromfile(os.path.join(ref_dir, name + ".ref.mel.bin"), dtype="<f4").reshape(-1, 128)
    refb = np.fromfile(os.path.join(ref_dir, name + ".ref.beatlogit.bin"), dtype="<f4")
    refd = np.fromfile(os.path.join(ref_dir, name + ".ref.downlogit.bin"), dtype="<f4")
    rb = np.loadtxt(os.path.join(ref_dir, name + ".ref.beat.txt"), ndmin=1)
    rd = np.loadtxt(os.path.join(ref_dir, name + ".ref.down.txt"), ndmin=1)
    F = len(mel)
    chunk = np.concatenate([np.zeros((6, 128), "f4"), mel, np.zeros((6, 128), "f4")])
    n = len(chunk)
    fills = {}
    fills["zero"] = np.concatenate([chunk, np.zeros((1500 - n, 128), "f4")])
    reps = int(np.ceil(1500 / n)) + 1
    fills["tile"] = np.tile(mel, (int(np.ceil(1500 / F)) + 1, 1))[:1500 - 12]
    fills["tile"] = np.concatenate([np.zeros((6, 128), "f4"), fills["tile"], np.zeros((6, 128), "f4")])  # 1500
    for k, x in fills.items():
        assert x.shape == (1500, 128), x.shape
        b, d = run(x)
        b = b[6:6 + F]; d = d[6:6 + F]
        pb, pd = post(torch.tensor(b), torch.tensor(d))
        pb = np.asarray(pb); pd = np.asarray(pd)
        flips = int(((b > 0) != (refb > 0)).sum() + ((d > 0) != (refd > 0)).sum())
        print(f"{name:26s} {F:5d} {k:>7s} {np.abs(b-refb).max():20.4f} {flips:10d} {share(rb,pb)*100:7.1f}/{share(pb,rb)*100:5.1f}% {share(rd,pd)*100:7.1f}/{share(pd,rd)*100:5.1f}%")
