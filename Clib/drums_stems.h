/*
 * drums_stems.h - the per-sample loops of simple_drums step 3b (drum stems). Static functions only,
 * no mutable statics, no .c files. Included from inline C externals of DRUMS_STEM_KERNELS.
 *
 * Stereo audio here is PLANAR: the left channel's `total' samples, then the right channel's, so
 * sample (frame f, channel c) is at c * total + f. That is the layout HT-Demucs takes and gives.
 *
 * The overlap-add copies infer.py (spike S2) step for step: a trapezoid window whose ramps are
 * numpy linspace (0, 1, T) in float32, float32 accumulation, the weight floored at 1e-8, then the
 * division.
 */
#ifndef DRUMS_STEMS_H
#define DRUMS_STEMS_H

#include <stdint.h>
#include <string.h>
#include <math.h>

/* The window of `n' samples: 1 in the middle, ramps of `t' samples rising at the start and
 * falling at the end, their values those of numpy linspace (0, 1, t) cast to float32. */
static void drums_stem_window (float *win, int64_t n, int64_t t)
{
	int64_t j, k;
	double step = 1.0 / (double) (t - 1);
	for (j = 0; j < n; j++) win[j] = 1.0f;
	for (k = 0; k < t; k++) {
		float f = (k == t - 1) ? 1.0f : (float) ((double) k * step);
		win[k] = f;
		win[n - 1 - k] = f;
	}
}

/* Copy frames `start' .. `start' + `count' - 1 of the planar stereo `src' (`total' frames) into the
 * planar stereo `segment' of `n' frames, zeros after `count'. */
static void drums_stem_cut (float *segment, const float *src, int64_t total, int64_t start, int64_t count, int64_t n)
{
	int ch;
	for (ch = 0; ch < 2; ch++) {
		memcpy (segment + ch * n, src + ch * total + start, (size_t) count * sizeof (float));
		if (count < n) memset (segment + ch * n + count, 0, (size_t) (n - count) * sizeof (float));
	}
}

/* Add the first `count' frames of the planar stereo `stem' (`n' frames a channel) times `win'
 * into `out' (planar, `total' frames) from frame `start', and `win' into `weight'. */
static void drums_stem_add (float *out, float *weight, int64_t total, int64_t start, int64_t count, const float *stem, int64_t n, const float *win)
{
	int64_t j;
	int ch;
	for (ch = 0; ch < 2; ch++) {
		float *o = out + ch * total + start;
		const float *s = stem + ch * n;
		for (j = 0; j < count; j++) o[j] += s[j] * win[j];
	}
	for (j = 0; j < count; j++) weight[start + j] += win[j];
}

/* Divide both channels of `out' (planar, `total' frames) by `weight', floored at 1e-8. */
static void drums_stem_divide (float *out, float *weight, int64_t total)
{
	int64_t j;
	int ch;
	for (j = 0; j < total; j++) { if (weight[j] < 1e-8f) weight[j] = 1e-8f; }
	for (ch = 0; ch < 2; ch++) {
		float *o = out + ch * total;
		for (j = 0; j < total; j++) o[j] /= weight[j];
	}
}

/* Planar stereo from `frames' interleaved frames of `channels': one channel goes to both sides,
 * two are split, more take each side's average (even channels left, odd right). */
static void drums_to_planar (const float *src, int channels, int64_t frames, float *left, float *right)
{
	int64_t f;
	int c;
	if (channels == 1) {
		for (f = 0; f < frames; f++) { left[f] = src[f]; right[f] = src[f]; }
	} else if (channels == 2) {
		for (f = 0; f < frames; f++) { left[f] = src[2 * f]; right[f] = src[2 * f + 1]; }
	} else {
		int nl = (channels + 1) / 2, nr = channels / 2;
		for (f = 0; f < frames; f++) {
			double l = 0.0, r = 0.0;
			for (c = 0; c < channels; c++) {
				if (c % 2 == 0) l += src[f * channels + c]; else r += src[f * channels + c];
			}
			left[f] = (float) (l / nl);
			right[f] = (float) (r / nr);
		}
	}
}

/* Interleaved stereo from the planar `left' and `right'. */
static void drums_to_interleaved (const float *left, const float *right, int64_t frames, float *dst)
{
	int64_t f;
	for (f = 0; f < frames; f++) { dst[2 * f] = left[f]; dst[2 * f + 1] = right[f]; }
}

/* How far `a' is from the reference `b' over `samples' samples: out[0] the largest absolute
 * difference, out[1] the largest absolute value of `b', out[2] the sum of b squared and out[3]
 * the sum of the difference squared (both in double). */
static void drums_compare (const float *a, const float *b, int64_t samples, double *out)
{
	int64_t i;
	double md = 0.0, mb = 0.0, sb = 0.0, sd = 0.0;
	for (i = 0; i < samples; i++) {
		double d = (double) a[i] - (double) b[i];
		double ad = d < 0.0 ? -d : d;
		double ab = b[i] < 0.0f ? -(double) b[i] : (double) b[i];
		if (ad > md) md = ad;
		if (ab > mb) mb = ab;
		sb += (double) b[i] * (double) b[i];
		sd += d * d;
	}
	out[0] = md; out[1] = mb; out[2] = sb; out[3] = sd;
}

#endif
