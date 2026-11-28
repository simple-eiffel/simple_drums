"""S4 reference: official beat_this (CPJKU, pinned commit) on WAV files.
usage: python ref_beats.py <pkg_dir> <ckpt> <out_dir> <dump_features_for|none> wav...
Writes per file: <name>.ref.beat.txt, <name>.ref.down.txt (seconds), <name>.ref.beatlogit.bin,
<name>.ref.downlogit.bin (float32 frame logits). For names listed in argv[4] (comma separated)
also <name>.ref.mel.bin (float32 [frames,128]) and <name>.ref.sig22.bin (float32 mono 22050 Hz,
the soxr output the official code feeds to the mel stage).
"""
import sys, os, time
pkg, ckpt, out_dir, dump = sys.argv[1:5]
sys.path.insert(0, pkg)
import numpy as np, torch, soxr
from beat_this.inference import Audio2Frames
from beat_this.model.postprocessor import Postprocessor
from beat_this.preprocessing import load_audio

dumpset = set(dump.split(",")) if dump != "none" else set()
os.makedirs(out_dir, exist_ok=True)
dev = "cpu"
a2f = Audio2Frames(checkpoint_path=ckpt, device=dev)
post = Postprocessor(type="minimal")
print("torch", torch.__version__, "soxr", soxr.__version__, "device", dev)
for path in sys.argv[5:]:
    name = os.path.basename(path)
    name = name[:-4] if name.endswith(".wav") else name
    t0 = time.perf_counter()
    signal, sr = load_audio(path)
    if signal.ndim == 2:
        signal = signal.mean(1)
    sig22 = soxr.resample(signal, in_rate=sr, out_rate=22050) if sr != 22050 else signal
    t1 = time.perf_counter()
    sig_t = torch.tensor(sig22, dtype=torch.float32, device=dev)
    spect = a2f.spect(sig_t)
    t2 = time.perf_counter()
    b, d = a2f.spect2frames(spect)
    t3 = time.perf_counter()
    beats, downs = post(b, d)
    t4 = time.perf_counter()
    base = os.path.join(out_dir, name)
    np.savetxt(base + ".ref.beat.txt", beats, fmt="%.6f")
    np.savetxt(base + ".ref.down.txt", downs, fmt="%.6f")
    b.numpy().astype("<f4").tofile(base + ".ref.beatlogit.bin")
    d.numpy().astype("<f4").tofile(base + ".ref.downlogit.bin")
    if name in dumpset:
        spect.numpy().astype("<f4").tofile(base + ".ref.mel.bin")
        sig22.astype("<f4").tofile(base + ".ref.sig22.bin")
    print(f"{name}: sr {sr} samples {len(signal)} -> {len(sig22)} at 22050, mel frames {spect.shape[0]}, "
          f"beats {len(beats)} downbeats {len(downs)}; load+resample {t1-t0:.3f}s mel {t2-t1:.3f}s model {t3-t2:.3f}s post {t4-t3:.3f}s")
