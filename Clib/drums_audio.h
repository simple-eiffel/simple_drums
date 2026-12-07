/*
 * drums_audio.h - the per-sample loops of simple_drums step 1b. Static functions only,
 * no mutable statics, no .c files. Included from inline C externals of the Eiffel classes.
 *
 * Interleaved float32 frames everywhere: sample (frame f, channel c) is at f * channels + c.
 */
#ifndef DRUMS_AUDIO_H
#define DRUMS_AUDIO_H

#include <stdint.h>
#include <string.h>
#include <math.h>

/* Mix `frames' frames of `src_channels' (more than 2) channels down to stereo. Six and eight
 * channels follow the usual film order (L R C LFE Ls Rs [Lb Rb]): the center and the surrounds
 * go to both sides at 0.7071, the low-frequency channel is dropped, and the sum is scaled so a
 * full-scale input cannot exceed full scale. Any other count: even channels left, odd right,
 * each side averaged. */
static void drums_mixdown (const float *src, int src_channels, int64_t frames, float *dst)
{
	int64_t i;
	int c;
	const double k = 0.70710678118654752;
	for (i = 0; i < frames; i++) {
		const float *f = src + i * src_channels;
		double l, r;
		if (src_channels == 6) {
			l = ((double) f[0] + k * (double) f[2] + k * (double) f[4]) / (1.0 + 2.0 * k);
			r = ((double) f[1] + k * (double) f[2] + k * (double) f[5]) / (1.0 + 2.0 * k);
		} else if (src_channels == 8) {
			l = ((double) f[0] + k * (double) f[2] + k * (double) f[4] + k * (double) f[6]) / (1.0 + 3.0 * k);
			r = ((double) f[1] + k * (double) f[2] + k * (double) f[5] + k * (double) f[7]) / (1.0 + 3.0 * k);
		} else {
			double ls = 0.0, rs = 0.0;
			int nl = 0, nr = 0;
			for (c = 0; c < src_channels; c++) {
				if ((c & 1) == 0) { ls += (double) f[c]; nl++; } else { rs += (double) f[c]; nr++; }
			}
			l = ls / (double) nl;
			r = (nr > 0) ? rs / (double) nr : l;
		}
		dst[i * 2] = (float) l;
		dst[i * 2 + 1] = (float) r;
	}
}

/* Minimum and maximum of `mono' in each of `buckets' buckets: bucket b covers frames
 * [b * frames / buckets, (b + 1) * frames / buckets) (integer division). out has 2 floats per
 * bucket: minimum, maximum. An empty bucket (more buckets than frames) holds 0, 0. */
static void drums_peaks (const float *mono, int64_t frames, int buckets, float *out)
{
	int b;
	for (b = 0; b < buckets; b++) {
		int64_t s = ((int64_t) b * frames) / (int64_t) buckets;
		int64_t e = ((int64_t) (b + 1) * frames) / (int64_t) buckets;
		float lo = 0.0f, hi = 0.0f;
		int64_t i;
		if (e > s) {
			lo = mono[s];
			hi = mono[s];
			for (i = s + 1; i < e; i++) {
				float v = mono[i];
				if (v < lo) lo = v;
				if (v > hi) hi = v;
			}
		}
		out[b * 2] = lo;
		out[b * 2 + 1] = hi;
	}
}

/* One click: amplitude * decay * cosine, starting at full amplitude on its first sample, decaying
 * with a time constant of 4 milliseconds, the last 2 milliseconds tapered to zero. */
static void drums_click_render (float *out, int frames, int rate, double freq, double amp)
{
	int j;
	int taper = rate / 500;
	const double two_pi = 6.283185307179586;
	double tau = 0.004 * (double) rate;
	if (taper < 1) taper = 1;
	for (j = 0; j < frames; j++) {
		double v = amp * exp (-(double) j / tau) * cos (two_pi * freq * (double) j / (double) rate);
		if (j >= frames - taper) {
			v *= (double) (frames - 1 - j) / (double) taper;
		}
		out[j] = (float) v;
	}
}

/* Add the click (mono template) to every channel of `target', its first sample landing on frame
 * `offset' of the target (negative: it began before the target). */
static void drums_click_mix (float *target, int target_frames, int channels, int offset, const float *click, int click_frames)
{
	int j, c;
	for (j = 0; j < click_frames; j++) {
		int f = offset + j;
		if (f >= 0 && f < target_frames) {
			for (c = 0; c < channels; c++) {
				target[f * channels + c] += click[j];
			}
		}
	}
}

/* Linear gain over `frames' frames: frame i is scaled by g0 + (g1 - g0) * i / frames. */
static void drums_gain_ramp (float *buf, int frames, int channels, double g0, double g1)
{
	int i, c;
	double step = (frames > 0) ? (g1 - g0) / (double) frames : 0.0;
	for (i = 0; i < frames; i++) {
		float g = (float) (g0 + step * (double) i);
		for (c = 0; c < channels; c++) {
			buf[i * channels + c] *= g;
		}
	}
}

/* float32 to 16-bit with rounding to nearest and clipping. */
static void drums_float_to_pcm16 (const float *src, int64_t samples, int16_t *dst)
{
	int64_t i;
	for (i = 0; i < samples; i++) {
		float v = src[i] * 32768.0f;
		if (v >= 32767.0f) {
			dst[i] = 32767;
		} else if (v <= -32768.0f) {
			dst[i] = -32768;
		} else {
			dst[i] = (int16_t) (v + (v < 0.0f ? -0.5f : 0.5f));
		}
	}
}

/* First sample index at which two int16 arrays differ, or -1 when they are equal. */
static int64_t drums_first_difference16 (const int16_t *a, const int16_t *b, int64_t samples)
{
	int64_t i;
	for (i = 0; i < samples; i++) {
		if (a[i] != b[i]) return i;
	}
	return -1;
}

/* Largest absolute difference between neighboring samples of one channel of an int16 array. */
static int32_t drums_largest_jump16 (const int16_t *a, int64_t frames, int channels, int channel)
{
	int64_t i;
	int32_t worst = 0;
	for (i = 1; i < frames; i++) {
		int32_t d = (int32_t) a[i * channels + channel] - (int32_t) a[(i - 1) * channels + channel];
		if (d < 0) d = -d;
		if (d > worst) worst = d;
	}
	return worst;
}

/* First frame at or after `from' whose first channel is not zero, or -1. */
static int64_t drums_first_nonzero16 (const int16_t *a, int64_t from, int64_t frames, int channels)
{
	int64_t i;
	int c;
	for (i = from; i < frames; i++) {
		for (c = 0; c < channels; c++) {
			if (a[i * channels + c] != 0) return i;
		}
	}
	return -1;
}

/* Number of nonzero samples in frames [from, to). */
static int64_t drums_count_nonzero16 (const int16_t *a, int64_t from, int64_t to, int channels)
{
	int64_t i, n = 0;
	for (i = from * channels; i < to * channels; i++) {
		if (a[i] != 0) n++;
	}
	return n;
}

/* Add `count' stereo 16-bit frames of `src' into stereo float32 `dst' (`dst_frames' long) from
 * frame `at', times `gain'; the last `fade' of them fade linearly to silence (a choked cymbal).
 * Frames that fall outside `dst' are skipped. */
static void drums_mix_pcm16 (float *dst, int64_t dst_frames, int64_t at, const int16_t *src, int64_t count, double gain, int64_t fade)
{
	int64_t i;
	const double k = gain / 32768.0;
	for (i = 0; i < count; i++) {
		int64_t d = at + i;
		double g = k;
		if (d < 0) continue;
		if (d >= dst_frames) break;
		if (fade > 0 && i >= count - fade) g = k * (double) (count - i) / (double) fade;
		dst[2 * d] += (float) ((double) src[2 * i] * g);
		dst[2 * d + 1] += (float) ((double) src[2 * i + 1] * g);
	}
}

/* Largest absolute sample of `samples' float32 samples. */
static float drums_peak_abs (const float *a, int64_t samples)
{
	int64_t i;
	float p = 0.0f;
	for (i = 0; i < samples; i++) {
		float v = a[i] < 0.0f ? -a[i] : a[i];
		if (v > p) p = v;
	}
	return p;
}

/* Multiply `samples' float32 samples by `gain'. */
static void drums_scale (float *a, int64_t samples, double gain)
{
	int64_t i;
	for (i = 0; i < samples; i++) a[i] = (float) ((double) a[i] * gain);
}

/* Stereo to mono: the mean of the two sides of each frame (a drum stem played beside a mono song). */
static void drums_stereo_to_mono (const float *src, int64_t frames, float *dst)
{
	int64_t i;
	for (i = 0; i < frames; i++) dst[i] = (float) (((double) src[2 * i] + (double) src[2 * i + 1]) * 0.5);
}

#endif
