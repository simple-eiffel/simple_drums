"""S4: beats per bar (downbeat to downbeat) in the official output on the original and on the drifting file.
usage: python bar_lengths.py <beat.txt> <down.txt> label
"""
import sys, collections
import numpy as np
b = np.loadtxt(sys.argv[1], ndmin=1); d = np.loadtxt(sys.argv[2], ndmin=1)
idx = np.searchsorted(b, d - 1e-6)
print(sys.argv[3], "beats per bar:", dict(sorted(collections.Counter(np.diff(idx).tolist()).items())), "bars", len(d) - 1)
