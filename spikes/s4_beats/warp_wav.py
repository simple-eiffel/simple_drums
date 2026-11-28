"""S4 control: time-warp a WAV by resampling its time axis through the same map file the Eiffel driver wrote
(output sample at map position -> input sample by linear interpolation of the map, then band-limited by scipy resample_poly-free
cubic interpolation). Pitch moves with speed (unlike WSOLA); this isolates 'tempo drift' from 'WSOLA artifacts'.
usage: python warp_wav.py <in.wav> <map> <out.wav>
"""
import sys
import numpy as np, soundfile as sf
from scipy.interpolate import CubicSpline
x, sr = sf.read(sys.argv[1], dtype="float64", always_2d=True)
lines = open(sys.argv[2]).read().split("\n")
pts = np.array([[float(v) for v in ln.split()[:2]] for ln in lines[1:] if ln.strip()])
in_pos, out_pos = pts[:, 0], pts[:, 1]
n_out = int(out_pos[-1])
src = np.interp(np.arange(n_out), out_pos, in_pos)  # input sample position for each output sample
cs = CubicSpline(np.arange(len(x)), x, axis=0)
y = cs(np.clip(src, 0, len(x) - 1))
sf.write(sys.argv[3], np.clip(y, -1, 1), sr, subtype="PCM_16")
print("warped", sys.argv[1], "->", sys.argv[3], len(x), "->", n_out, "samples")
