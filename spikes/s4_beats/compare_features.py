"""S4 feature parity: Eiffel log-mel against the official torchaudio output.
usage: python compare_features.py <ref_dir> <eif_dir> name...
Three comparisons per track:
  A: Eiffel mel computed from the OFFICIAL soxr 22,050 Hz signal (isolates the STFT and mel code; no resampler involved)
  B: Eiffel mel from the Eiffel decimator (the whole Eiffel front end)
  C: the two 22,050 Hz signals against each other (resampler difference alone)
Max absolute difference is also given as a percent of the reference mel peak.
"""
import sys, os
import numpy as np
ref_dir, eif_dir = sys.argv[1:3]
print(f"{'track':28s} {'frames':>6s} {'ref peak':>9s} | {'A maxdiff':>10s} {'A %peak':>8s} | {'B maxdiff':>10s} {'B %peak':>8s} {'B mean':>9s} | {'sig22 max':>10s} {'sig len ref/eif':>16s}")
for name in sys.argv[3:]:
    ref = np.fromfile(os.path.join(ref_dir, name + ".ref.mel.bin"), dtype="<f4").reshape(-1, 128)
    a = np.fromfile(os.path.join(eif_dir, name + ".melraw.bin"), dtype="<f4").reshape(-1, 128)
    b = np.fromfile(os.path.join(eif_dir, name + ".mel.bin"), dtype="<f4").reshape(-1, 128)
    s_ref = np.fromfile(os.path.join(ref_dir, name + ".ref.sig22.bin"), dtype="<f4")
    s_eif = np.fromfile(os.path.join(eif_dir, name + ".sig22.bin"), dtype="<f4")
    if ref.shape != a.shape or ref.shape != b.shape:
        print(name, "SHAPE MISMATCH", ref.shape, a.shape, b.shape); continue
    peak = float(np.abs(ref).max())
    da = float(np.abs(ref - a).max()); db = float(np.abs(ref - b).max())
    n = min(len(s_ref), len(s_eif))
    ds = float(np.abs(s_ref[:n] - s_eif[:n]).max())
    # where is the worst B difference
    wb = np.unravel_index(np.abs(ref - b).argmax(), ref.shape)
    print(f"{name:28s} {ref.shape[0]:6d} {peak:9.4f} | {da:10.6f} {100*da/peak:8.4f} | {db:10.6f} {100*db/peak:8.4f} {float(np.abs(ref-b).mean()):9.6f} | {ds:10.6f} {len(s_ref)}/{len(s_eif)}  worstB frame {wb[0]} bin {wb[1]}")
