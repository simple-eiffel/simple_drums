"""S4: gain curve of soxr (official) and of the Eiffel decimator against the 44,100 Hz input, in 50 Hz bands near Nyquist.
usage: python analyze_resampler.py <wav> <ref_sig22.bin> <eif_sig22.bin>
"""
import sys
import numpy as np, soundfile as sf
wav, rpath, epath = sys.argv[1:4]
x, sr = sf.read(wav, dtype="float64", always_2d=True)
x = x.mean(1)
r = np.fromfile(rpath, dtype="<f4").astype(np.float64)
e = np.fromfile(epath, dtype="<f4").astype(np.float64)
n = 1 << 18
def spec(sig, rate):
    return np.abs(np.fft.rfft(sig[:n] * np.hanning(n))) ** 2, np.fft.rfftfreq(n, 1 / rate)
X, fx = spec(x[::1], 44100.0)
R, fr = spec(r, 22050.0)
E, _ = spec(e, 22050.0)
# smooth by band power; input spectrum interpolated on the 22,050 grid by band sums (same Hz ranges)
print("band (Hz)        soxr gain dB   eiffel gain dB  (power of output band over power of input band)")
for lo in np.arange(9800, 11050, 50):
    mx = (fx >= lo) & (fx < lo + 50)
    mr = (fr >= lo) & (fr < lo + 50)
    xp, rp, ep = X[mx].sum() / mx.sum(), R[mr].sum() / mr.sum(), E[mr].sum() / mr.sum()
    # the two spectra use different bin counts: compare per-bin mean power, window gain is the same (same n)
    # scale: input has n samples over 44.1k, output n samples over 22.05k: per-bin power equal for a flat spectrum
    print(f"{lo:6.0f}-{lo+50:6.0f}   {10*np.log10(rp/xp):8.2f}      {10*np.log10(ep/xp):8.2f}")
