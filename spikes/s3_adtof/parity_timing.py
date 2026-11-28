# usage: python parity_timing.py <repo> <weights> <onnx> <audio.wav for features> <cache_dir>
import sys, os, time, numpy as np, torch, onnxruntime as ort, librosa
from common import *
repo, w, onnx_path, wav, cache = sys.argv[1:6]
A = load_port(repo); m, _ = build_model(A, w)
from adtof_pytorch.audio import create_adtof_processor
proc = create_adtof_processor()
sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
print("onnxruntime", ort.__version__, "providers", sess.get_providers(), "torch", torch.__version__, "threads(torch)", torch.get_num_threads())
feat = np.load(os.path.join(cache, os.path.basename(wav) + ".npy"))
print("source features", feat.shape)
print("%8s %10s %10s %9s %s" % ("frames", "max|diff|", "PT peak", "diff/peak", "picks identical (counts per class)"))
for n in [1, 2, 7, 50, 100, 777, 1310]:
    if n > feat.shape[0]: continue
    x = feat[:n][None].astype(np.float32)
    try:
        with torch.no_grad(): pt = m(torch.from_numpy(x)).numpy()
        ox = sess.run(None, {"features": x})[0]
    except Exception as e:
        print("%8d FAILED: %s" % (n, str(e)[:200])); continue
    d = float(np.abs(pt - ox).max()); pk = float(np.abs(pt).max())
    a, b = picks(A, pt), picks(A, ox)
    same = all(np.array_equal(np.array(a[k]), np.array(b[k])) for k in a)
    print("%8d %10.2e %10.4f %8.4f%% %s %s out=%s" % (n, d, pk, 100*d/pk, same, [len(a[k]) for k in a], ox.shape))
# 4-minute song timing: tile the Rock mix audio to 240 s
y, sr = librosa.load(wav, sr=44100, mono=True)
print("source audio seconds", len(y)/sr)
reps = int(np.ceil(240*sr/len(y))); y4 = np.tile(y, reps)[:240*sr]
import soundfile as sf
tmp = os.path.join(cache, "four_minutes.wav"); sf.write(tmp, y4, sr)
t = time.perf_counter(); f4 = proc.process_audio(tmp); t_feat = time.perf_counter() - t
print("4-minute audio: features %s in %.3f s (includes wav load and resample)" % (f4.shape, t_feat))
x = f4[None].astype(np.float32)
ts = []
for i in range(5):
    t = time.perf_counter(); o = sess.run(None, {"features": x})[0]; ts.append(time.perf_counter() - t)
print("ORT CPU model run, 4 minutes, 5 runs (s):", ["%.3f" % v for v in ts], "first %.3f, median %.3f" % (ts[0], sorted(ts)[2]))
t = time.perf_counter()
with torch.no_grad(): p = m(torch.from_numpy(x)).numpy()
print("PyTorch CPU model run, 4 minutes: %.3f s" % (time.perf_counter() - t))
print("4-minute parity: max|diff| %.2e of peak %.4f = %.4f%%" % (np.abs(p-o).max(), np.abs(p).max(), 100*np.abs(p-o).max()/np.abs(p).max()))
t = time.perf_counter(); pk = picks(A, o); print("peak picking (Python) %.3f s" % (time.perf_counter() - t))
# fixed thread counts
for th in (1, 4, 8):
    so = ort.SessionOptions(); so.intra_op_num_threads = th
    s2 = ort.InferenceSession(onnx_path, so, providers=["CPUExecutionProvider"]); s2.run(None, {"features": x})
    t = time.perf_counter(); s2.run(None, {"features": x}); print("ORT CPU, %d intra-op threads: %.3f s" % (th, time.perf_counter() - t))
