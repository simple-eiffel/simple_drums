import sys, os, numpy as np
def load_port(repo):
    sys.path.insert(0, os.path.join(repo, "src"))
    import adtof_pytorch as A
    return A
def build_model(A, weights):
    import torch
    m = A.create_frame_rnn_model(A.calculate_n_bins())
    sd = torch.load(weights, map_location="cpu", weights_only=True)
    if "model_weights" in sd: sd = sd["model_weights"]
    r = m.load_state_dict(sd, strict=True)
    m.eval()
    return m, r
def picks(A, act):
    p = A.PeakPicker(thresholds=A.FRAME_RNN_THRESHOLDS, fps=100)
    return p.pick(act, labels=A.LABELS_5)[0]
