# usage: python time_adtof_pipeline.py <models_dir> <mix.wav> <adtof_repo> <weights> <adtof.onnx>
# Times, on the processor only, a 4-minute song (the mix tiled to 240 s): Demucs drums (ONNX, 31 segments), ADTOF features, ADTOF ONNX, peak picking.
import sys, os, time, numpy as np, soundfile as sf, onnxruntime as ort
sys.path.insert(0, "D:/prod/simple_drums/spikes/s3_adtof")
models, mix, repo, w, onnx_path = sys.argv[1:6]
sys.path.insert(0, models); import infer
from common import load_port, picks
A = load_port(repo)
from adtof_pytorch.audio import create_adtof_processor
a, sr = sf.read(mix, dtype="float32", always_2d=True); a = a.T
a = np.tile(a, (1, int(240 * sr / a.shape[1]) + 1))[:, :240 * sr]
t = time.perf_counter(); st = infer.separate(a, sr, onnx_path=os.path.join(models, "htdemucs_ft_drums.onnx"), verbose=False); t_sep = time.perf_counter() - t
d = st[0]; tmp = os.path.join(os.environ.get("TEMP", "."), "s7_time_stem.wav"); sf.write(tmp, d.T, sr, subtype="FLOAT")
t = time.perf_counter(); feat = create_adtof_processor().process_audio(tmp); t_feat = time.perf_counter() - t
sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
x = feat[None].astype(np.float32); sess.run(None, {"features": x})
t = time.perf_counter(); y = sess.run(None, {"features": x})[0]; t_model = time.perf_counter() - t
t = time.perf_counter(); picks(A, y); t_pick = time.perf_counter() - t
os.remove(tmp)
print("4-minute song, processor only, 32 logical processors")
print("  Demucs drums separation %.2f s | ADTOF features %.2f s | ADTOF ONNX %.2f s | peak picking %.3f s | total %.2f s" % (t_sep, t_feat, t_model, t_pick, t_sep + t_feat + t_model + t_pick))
