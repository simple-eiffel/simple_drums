# Omnizart drum model (MIT, Music-and-Culture-Technology-Lab/omnizart @ bcd8cb44) via the released drum_keras ONNX, on MDB full mixes.
# The pipeline is a copy of omnizart's own code (drum/prediction.py, drum/inference.py, feature/cqt.py, feature/beat_for_drum.py,
# feature/wrapper_func.py) with the spleeter audio loader replaced by librosa.load (omnizart's own documented fallback) and the 3
# beat-tracker jobs run one after another instead of in a process pool. Run with the Python 3.10 venv.
# usage: python run_omnizart.py <onnx> <audio_dir> <class_dir> <out.json> [--tile4min <wav>]
import sys, os, glob, json, time, collections, collections.abc
collections.MutableSequence = collections.abc.MutableSequence   # madmom 0.16.1 on Python 3.10
collections.MutableMapping = collections.abc.MutableMapping
collections.Callable = collections.abc.Callable
import numpy as np
for n, t in (("float", float), ("int", int), ("bool", bool)):
    if not hasattr(np, n): setattr(np, n, t)
import librosa, scipy, scipy.interpolate, onnxruntime as ort
from PIL import Image
from scipy.signal import find_peaks
from madmom.features import DBNDownBeatTrackingProcessor, RNNDownBeatProcessor, DBNBeatTrackingProcessor, RNNBeatProcessor, BeatTrackingProcessor

# Copy of omnizart's own monkeypatch (feature/beat_for_drum.py) for the numpy inhomogeneous-shape error in madmom 0.16.1
import itertools as it, madmom.features.downbeats as _dd
def _patched_process(self, activations, **kwargs):
    first = 0
    if self.threshold:
        idx = np.nonzero(activations >= self.threshold)[0]
        if idx.any():
            first = max(first, np.min(idx)); last = min(len(activations), np.max(idx) + 1)
        else:
            last = first
        activations = activations[first:last]
    if not activations.any(): return np.empty((0, 2))
    results = list(self.map(_dd._process_dbn, zip(self.hmms, it.repeat(activations))))
    best = np.argmax([r[1] for r in results])
    path, _ = results[best]
    st = self.hmms[best].transition_model.state_space; om = self.hmms[best].observation_model
    positions = st.state_positions[path]; beat_numbers = positions.astype(int) + 1
    if self.correct:
        beats = np.empty(0, dtype=int)
        beat_range = om.pointers[path] >= 1
        idx = np.nonzero(np.diff(beat_range.astype(int)))[0] + 1
        if beat_range[0]: idx = np.r_[0, idx]
        if beat_range[-1]: idx = np.r_[idx, beat_range.size]
        if idx.any():
            for left, right in idx.reshape((-1, 2)):
                peak = np.argmax(activations[left:right]) // 2 + left
                beats = np.hstack((beats, peak))
    else:
        beats = np.nonzero(np.diff(beat_numbers))[0] + 1
    return np.vstack(((beats + first) / float(self.fps), beat_numbers[beats])).T
_dd.DBNDownBeatTrackingProcessor.process = _patched_process
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
SR, HOP = 44100, 256

def beats(audio):
    t0 = time.perf_counter()
    def dbd(lo, hi):
        return DBNDownBeatTrackingProcessor(beats_per_bar=[3,4,5,6,7], min_bpm=lo, max_bpm=hi, fps=100)(RNNDownBeatProcessor()(audio))[:, 0]
    b1 = dbd(50, 230)
    act = RNNBeatProcessor()(audio)
    b2 = DBNBeatTrackingProcessor(fps=100)(act); b3 = BeatTrackingProcessor(fps=100)(act)
    def bpm(b):
        d = np.sort(b[1:] - b[:-1])[int(len(b)*0.2):int(len(b)*0.8)]; return 60.0 / np.mean(d)
    avg = np.mean([bpm(b1), bpm(b2), bpm(b3)])
    return dbd(avg / 1.38, avg * 1.38), time.perf_counter() - t0

def mini_beats(beat_arr, length_s, div=32):
    n = int(np.round(div / 4))
    f = scipy.interpolate.interp1d(np.arange(len(beat_arr)) + 1, beat_arr, fill_value="extrapolate")
    pos = np.array([f(x) for x in np.arange(0, beat_arr.shape[0] + 1, 1 / n)])
    pos = pos[pos >= 0]; return pos[pos <= length_s]

def cqt_feat(audio):
    padded = np.concatenate([np.zeros(SR), audio, np.zeros(SR)])
    g = librosa.cqt(padded, sr=SR, hop_length=HOP, fmin=librosa.midi_to_hz(16), n_bins=120)
    g = (librosa.amplitude_to_db(np.abs(g), amin=1e-06, top_db=80.0) + 80.001) * (100.0 / 80.0)
    return librosa.util.normalize(g.T, norm=2.0, axis=1).astype(np.float32)

def patches(cqt, mb):
    out = []
    for t in mb:
        a = int(round((1.0 + t - 0.2) * SR / HOP)); b = int(round((1.0 + t + 0.5) * SR / HOP))
        out.append(np.array(Image.fromarray(cqt[a:b, :]).resize((120, 120), resample=Image.BICUBIC)))
    return np.array(out)

def predict(feat, sess, seg=4, bsize=32):
    if len(feat) < seg: feat = np.concatenate([feat, np.zeros((seg - len(feat), *feat.shape[1:]))])
    hops = [np.transpose(feat[i:i+seg], (1, 2, 0)) for i in range(len(feat) - seg + 1)]
    pred = np.zeros((len(hops) + seg - 1, 13)); cnt = 0
    for s in range(0, len(hops), bsize):
        x = np.array(hops[s:s+bsize], dtype=np.float32)
        y = sess.run(None, {"input_tensor": x})[0]          # (b, 13, 4, 1)
        y = np.transpose(y, (0, 2, 1, 3))[..., 0]           # (b, 4, 13)
        for j in range(len(x)): pred[s + j:s + j + seg] += y[j]
    m = min(seg - 1, len(pred) - seg)
    pred[m:-m] /= m + 1
    for i in range(m): pred[i] /= i + 1; pred[-1 - i] /= i + 1
    return pred

def onsets(pred, mb, kd=0.85, sd=1.2, hh=0.17):
    ins = np.zeros((len(pred), 3)); ins[:, 0] = pred[:, 0]; ins[:, 1] = pred[:, 1]; ins[:, 2] = np.max([pred[:, 4], pred[:, 5], pred[:, 6]], axis=0)
    norm = lambda x: (x - np.mean(x)) / np.std(x)
    r = {}
    for k, th, c in (("kick", kd, 0), ("snare", sd, 1), ("hihat", hh, 2)):
        p, _ = find_peaks(norm(ins[:, c]), height=th, distance=1); r[k] = [float(v) for v in mb[p]]
    return r

def transcribe(sess, audio, **th):
    tb = time.perf_counter()
    b, t_beat = beats(audio)
    mb = mini_beats(b, len(audio) / SR)
    t1 = time.perf_counter(); f = cqt_feat(audio); p = patches(f, mb); t_feat = time.perf_counter() - t1
    t2 = time.perf_counter(); pr = predict(p, sess); t_model = time.perf_counter() - t2
    return onsets(pr, mb, **th), dict(beats=t_beat, cqt_patches=t_feat, model=t_model, total=time.perf_counter() - tb, mini_beats=len(mb))

if __name__ == "__main__":
    from scorelib import score
    onnx_path, adir, cdir, outj = sys.argv[1:5]
    sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])
    if len(sys.argv) > 6 and sys.argv[5] == "--tile4min":
        a, _ = librosa.load(sys.argv[6], sr=SR, mono=True); a = np.tile(a, int(240 * SR / len(a)) + 1)[:240 * SR]
        _, tm = transcribe(sess, a); print("4-minute song timing (s):", {k: round(v, 2) for k, v in tm.items()}); sys.exit()
    est = {}
    for f in sorted(glob.glob(os.path.join(adir, "*_MIX.wav"))):
        base = os.path.basename(f)[:-8]
        a, _ = librosa.load(f, sr=SR, mono=True)
        e, tm = transcribe(sess, a); est[base] = e
        print(base, "audio %.1f s" % (len(a) / SR), {k: round(v, 2) for k, v in tm.items()}, {k: len(v) for k, v in e.items()}, flush=True)
    res = score(cdir, est, "Omnizart drum_keras on full mix (published thresholds 0.85/1.2/0.17)")
    json.dump({"result": res, "onsets": est}, open(outj, "w"))
