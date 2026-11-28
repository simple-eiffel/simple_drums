"""Spike S5 analysis: python analyze.py <log_prefix> <frames_expected>

Reads <prefix>_paint.csv, <prefix>_clock.csv and <prefix>_decode.csv (written by s5_video.exe)
and prints the four pass-mark figures. Pure standard library."""
import csv
import statistics
import sys
from collections import Counter


def read(path):
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def percentile(sorted_values, p):
    if not sorted_values:
        return float("nan")
    k = (len(sorted_values) - 1) * p / 100.0
    lo = int(k)
    hi = min(lo + 1, len(sorted_values) - 1)
    return sorted_values[lo] + (sorted_values[hi] - sorted_values[lo]) * (k - lo)


def slope(xs, ys):
    n = len(xs)
    mx = sum(xs) / n
    my = sum(ys) / n
    sxx = sum((x - mx) ** 2 for x in xs)
    sxy = sum((x - mx) * (y - my) for x, y in zip(xs, ys))
    return sxy / sxx, my - sxy / sxx * mx


def main():
    prefix = sys.argv[1]
    total = int(sys.argv[2])
    paints = read(prefix + "_paint.csv")
    clock = read(prefix + "_clock.csv")
    decode = read(prefix + "_decode.csv")
    wall = [float(r["wall_s"]) for r in paints]
    src = [float(r["clock_src_s"]) for r in paints]
    expected = [int(r["expected"]) for r in paints]
    barcode = [int(r["barcode"]) for r in paints]
    decoded = [int(r["decoded_index"]) for r in paints]
    paint_ms = [float(r["paint_ms"]) for r in paints]

    print("paints: %d, wall %.3f s to %.3f s" % (len(paints), wall[0], wall[-1]))
    unreadable = sum(1 for b in barcode if b < 0)
    print("barcode unreadable: %d; barcode differs from decoded index: %d"
          % (unreadable, sum(1 for b, d in zip(barcode, decoded) if b != d)))

    # 1. every frame painted at least once
    painted = set(b for b in barcode if b >= 0)
    missing = [i for i in range(total) if i not in painted]
    print("1. frames 0..%d painted at least once: %d of %d; skipped %d"
          % (total - 1, total - len(missing), total, len(missing)))
    if missing:
        runs = []
        start = prev = missing[0]
        for m in missing[1:]:
            if m != prev + 1:
                runs.append((start, prev))
                start = m
            prev = m
        runs.append((start, prev))
        print("   skipped runs (first, last): " + ", ".join("%d-%d" % r for r in runs[:40]))
    repeats = Counter(barcode)
    print("   frames painted more than once: %d" % sum(1 for v in repeats.values() if v > 1))

    # 2. painted versus expected
    diffs = [b - e for b, e in zip(barcode, expected)]
    hist = Counter(diffs)
    print("2. painted minus expected histogram: " + ", ".join("%+d: %d" % (k, hist[k]) for k in sorted(hist)))
    worst = max(diffs, key=abs)
    print("   worst case: %+d frames; paints more than 1 frame away: %d" % (worst, sum(1 for d in diffs if abs(d) > 1)))

    # 3. drift: (painted frame time - audio clock) against wall time
    off = [b / 30.0 - s for b, s in zip(barcode, src)]
    m, c = slope(wall, off)
    span = wall[-1] - wall[0]
    print("3. fit of (painted frame time - audio clock) vs wall: slope %.3e s per s = %.3f ms per minute;"
          " over the %.1f s run %.2f ms (one frame is 33.33 ms)" % (m, m * 60000.0, span, m * span * 1000.0))
    print("   offset mean %.2f ms, min %.2f ms, max %.2f ms" % (statistics.mean(off) * 1000, min(off) * 1000, max(off) * 1000))
    cw = [float(r["wall_s"]) for r in clock]
    cs = [float(r["clock_src_s"]) for r in clock]
    cm, cc = slope(cw, cs)
    print("   audio clock rate (source seconds per wall second): %.5f over %d clock samples" % (cm, len(cw)))
    cgaps = sorted(b - a for a, b in zip(cw, cw[1:]))
    print("   clock sample gaps: median %.1f ms, p99 %.1f ms, max %.1f ms" % (
        percentile(cgaps, 50) * 1000, percentile(cgaps, 99) * 1000, cgaps[-1] * 1000))
    back = sum(1 for a, b in zip(cs, cs[1:]) if b < a)
    print("   clock steps backward: %d" % back)

    # 4. paint intervals
    gaps = [b - a for a, b in zip(wall, wall[1:])]
    sg = sorted(gaps)
    print("4. paint intervals: median %.2f ms, p99 %.2f ms, max %.2f ms"
          % (percentile(sg, 50) * 1000, percentile(sg, 99) * 1000, sg[-1] * 1000))
    stalls = [(wall[i], g) for i, g in enumerate(gaps) if g > 0.1]
    print("   stalls over 100 ms: %d" % len(stalls))
    for w, g in stalls:
        print("   stall: after paint at wall %.3f s, gap %.1f ms" % (w, g * 1000))
    sp = sorted(paint_ms)
    print("   canvas present call: median %.2f ms, p99 %.2f ms, max %.2f ms"
          % (percentile(sp, 50), percentile(sp, 99), sp[-1]))

    # timing: decode
    dm = sorted(float(r["decode_ms"]) for r in decode)
    print("decode per frame (%d frames): mean %.2f ms, median %.2f ms, p99 %.2f ms, max %.2f ms"
          % (len(dm), statistics.mean(dm), percentile(dm, 50), percentile(dm, 99), dm[-1]))


main()
