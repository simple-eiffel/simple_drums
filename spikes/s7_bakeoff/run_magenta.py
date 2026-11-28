# Magenta Onsets and Frames Drums (Apache-2.0 code, E-GMD checkpoint) run through magenta's own transcribe script on the Demucs drums stems.
# The magenta package __init__ imports unrelated pipelines; this wrapper registers the source folder as package "magenta" without running that __init__.
# usage: python run_magenta.py <magenta_src_dir_containing_magenta> <model_dir> <stem wavs...>
import sys, types, os, numpy as np
for _n, _t in (("complex", complex), ("float", float), ("int", int), ("bool", bool)):
    setattr(np, _n, _t)  # librosa 0.8.1 expects the removed numpy aliases
import importlib   # TensorFlow 2.15 looks for tf_keras.legacy_tf_layers; tf_keras 2.15.0 ships it as tf_keras.src.legacy_tf_layers
for _sub in ("", ".normalization", ".convolutional", ".core", ".base", ".pooling"):
    sys.modules["tf_keras.legacy_tf_layers" + _sub] = importlib.import_module("tf_keras.src.legacy_tf_layers" + _sub)
src, model_dir, files = sys.argv[1], sys.argv[2], sys.argv[3:]
m = types.ModuleType("magenta"); m.__path__ = [os.path.join(src, "magenta")]; sys.modules["magenta"] = m
sys.path.insert(0, src)
import tensorflow.compat.v1 as tf
tf.disable_v2_behavior()
from magenta.models.onsets_frames_transcription import onsets_frames_transcription_transcribe as T
sys.argv = [sys.argv[0], "--config=drums", "--model_dir=" + model_dir, "--log=WARN"] + files
tf.app.run(T.main)
