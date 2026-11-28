# usage: python compare.py <eiffel_wav_dir> <reference_wav_dir> [name_suffix_in_eiffel_file] [ref_name_for_long]
# Compares the Eiffel GPU drum stems with infer.py's processor stems: largest difference against the
# reference peak, signal-to-difference ratio, sample count, and the join check (largest sample-to-sample
# jump within 64 samples of each segment join, against the same measure elsewhere).
import sys, os, glob, numpy as np, soundfile as sf
N = 343980; T = N // 4; STRIDE = N - T

def jumps(x):
    return np.abs(np.diff(x, axis=0)).max(axis=1)  # largest over channels, per step

def join_stats(x):
    total = x.shape[0]; j = jumps(x); near = np.zeros(len(j), bool); joins = 0
    i = 1
    while i * STRIDE < total:
        for p in (i * STRIDE, i * STRIDE + T):   # start and end of the overlap zone
            if p < total:
                near[max(0, p - 64):min(len(j), p + 64)] = True; joins += 1
        i += 1
    return joins, (j[near].max() if near.any() else 0.0), (j[~near].max() if (~near).any() else 0.0)

def main():
    edir, rdir = sys.argv[1], sys.argv[2]
    rows = []
    for f in sorted(glob.glob(os.path.join(edir, "*_drumstem.wav"))):
        base = os.path.basename(f)[:-len("_drumstem.wav")]
        name = base[:-4] if base.endswith("_MIX") else base
        r = os.path.join(rdir, name + "_drumstem.wav")
        if not os.path.exists(r):
            print("%-28s no reference" % name, "; join check on Eiffel stem only:", join_stats(sf.read(f, dtype="float64", always_2d=True)[0])); continue
        e, _ = sf.read(f, dtype="float64", always_2d=True)
        g, _ = sf.read(r, dtype="float64", always_2d=True)
        if e.shape != g.shape:
            print("%-28s LENGTH MISMATCH eiffel %s reference %s" % (name, e.shape, g.shape)); continue
        gc = np.clip(g, -1.0, 1.0)  # the Eiffel writer clamps to -1..1 (AUDIO_BUFFER cannot hold more)
        peak = np.abs(g).max(); d = np.abs(e - gc).max()
        sdr = 10 * np.log10((gc ** 2).sum() / max(((e - gc) ** 2).sum(), 1e-30))
        je = join_stats(e); jr = join_stats(g)
        rows.append((name, e.shape[0], d, peak, 100 * d / peak, sdr, je, jr))
        print("%-26s frames %8d  maxdiff %.3e  ref peak %.4f  = %.4f %% of peak  SDR %.1f dB | joins %d: eiffel near %.4f vs elsewhere %.4f (ratio %.2f); ref near %.4f vs elsewhere %.4f (ratio %.2f)" %
              (name, e.shape[0], d, peak, 100 * d / peak, sdr, je[0], je[1], je[2], je[1] / je[2], jr[1], jr[2], jr[1] / jr[2]))
    if rows:
        print("TRACKS", len(rows), "worst maxdiff %% of peak %.4f, worst SDR %.1f dB, best SDR %.1f dB" % (max(r[4] for r in rows), min(r[5] for r in rows), max(r[5] for r in rows)))
main()
