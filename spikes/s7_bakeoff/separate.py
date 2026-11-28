# usage: python separate.py <models_dir> <mdb_audio_root> <stem_out_dir>
# Runs every MDB full mix through htdemucs_ft_drums.onnx (CPU) and saves the drums stem as 16-bit-free float WAV.
import sys, os, glob, time, numpy as np, soundfile as sf, librosa
models, aroot, out = sys.argv[1:4]
sys.path.insert(0, models)
import infer
os.makedirs(out, exist_ok=True)
onnx_path = os.path.join(models, "htdemucs_ft_drums.onnx")
tot_audio = tot_time = 0.0
for f in sorted(glob.glob(os.path.join(aroot, "full_mix", "*_MIX.wav"))):
    name = os.path.basename(f)[:-8]
    a, sr = sf.read(f, dtype="float32", always_2d=True); a = a.T
    if sr != 44100: a = librosa.resample(a, orig_sr=sr, target_sr=44100)
    if a.shape[0] == 1: a = np.tile(a, (2, 1))
    t = time.perf_counter()
    st = infer.separate(a, 44100, onnx_path=onnx_path, verbose=False)
    dt = time.perf_counter() - t
    d = st[infer.SOURCES.index("drums")]
    sf.write(os.path.join(out, name + "_drumstem.wav"), d.T, 44100, subtype="FLOAT")
    secs = a.shape[1] / 44100; tot_audio += secs; tot_time += dt
    print("%s sr_in %d audio %.1f s separate %.1f s (%.3f x realtime) peak_mix %.3f peak_stem %.3f" % (name, sr, secs, dt, dt / secs, np.abs(a).max(), np.abs(d).max()), flush=True)
print("TOTAL audio %.1f s, separation %.1f s, %.3f s per audio second; 240 s song -> %.1f s" % (tot_audio, tot_time, tot_time / tot_audio, 240 * tot_time / tot_audio))
