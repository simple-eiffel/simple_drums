# usage: python ref_long.py <models_dir> <in_wav> <out_wav>   (infer.py on the processor, the reference stem for the joined test song)
import sys, time, numpy as np, soundfile as sf
sys.path.insert(0, sys.argv[1]); import infer, os
a, sr = sf.read(sys.argv[2], dtype="float32", always_2d=True); a = a.T
t = time.perf_counter()
st = infer.separate(a, sr, onnx_path=os.path.join(sys.argv[1], "htdemucs_ft_drums.onnx"), verbose=False)
print("reference separation on the processor: %.1f s for %.1f s of audio" % (time.perf_counter() - t, a.shape[1] / sr))
sf.write(sys.argv[3], st[0].T, sr, subtype="FLOAT")
