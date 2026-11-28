note
	description: "[
		Beat This! input features in Eiffel and inline C: a factor-two decimator from
		44,100 Hz to 22,050 Hz (Kaiser-windowed sinc low-pass, standing in for the
		official soxr resampler), then the log-mel spectrogram: centered frames with
		reflect padding, periodic Hann window of 1024, hop 441, magnitude divided by
		sqrt(1024), projection on the shipped 513 by 128 mel filterbank, log1p of
		1000 times the result. Every value is checked against the official
		torchaudio code by the spike's comparison scripts.
	]"

class
	S4_FEATURES

create
	make

feature {NONE} -- Initialization

	make
			-- Empty; load the filterbank before `log_mel'.
		do
			create filterbank.make (filterbank_bytes)
		ensure
			not_ready: not is_ready
		end

feature -- Constants

	fft_size: INTEGER = 1024

	hop_length: INTEGER = 441

	mel_bins: INTEGER = 128

	filterbank_bytes: INTEGER = 262656
			-- 513 rows of 128 float32 values.

	half_taps: INTEGER = 190
			-- The decimator low-pass has 2 * 190 + 1 taps.

feature -- Access

	is_ready: BOOLEAN
			-- Is the filterbank loaded?

feature -- Operations

	load_filterbank (a_path: STRING_8)
			-- Read the raw row-major float32 [513, 128] matrix shipped as mel-filterbank.bin.
		require
			path_given: not a_path.is_empty
		local
			l_file: RAW_FILE
		do
			create l_file.make_with_name (a_path)
			if l_file.exists and then l_file.count = filterbank_bytes then
				l_file.open_read
				l_file.read_to_managed_pointer (filterbank, 0, filterbank_bytes)
				l_file.close
				is_ready := True
			end
		end

	decimated_count (a_samples: INTEGER): INTEGER
			-- Samples after the factor-two decimation (the official resampler gives the same length).
		require
			positive: a_samples > 0
		do
			Result := (a_samples + 1) // 2
		ensure
			half: Result * 2 >= a_samples and Result * 2 <= a_samples + 1
		end

	frame_count (a_samples: INTEGER): INTEGER
			-- Mel frames of a 22,050 Hz signal of `a_samples' (centered frames).
		require
			positive: a_samples > 0
		do
			Result := 1 + a_samples // hop_length
		end

	decimate (a_in: MANAGED_POINTER; a_samples: INTEGER; a_out: MANAGED_POINTER)
			-- Filter and keep every second sample of the 44,100 Hz mono signal `a_in'.
		require
			input_fits: a_in.count >= a_samples * 4
			output_fits: a_out.count >= decimated_count (a_samples) * 4
		do
			c_decimate (a_in.item, a_samples, a_out.item, decimated_count (a_samples), half_taps)
		end

	log_mel (a_wave: MANAGED_POINTER; a_samples: INTEGER; a_out: MANAGED_POINTER)
			-- Fill `a_out' with `frame_count' rows of 128 floats from the 22,050 Hz mono signal `a_wave'.
		require
			ready: is_ready
			long_enough: a_samples > fft_size // 2
			input_fits: a_wave.count >= a_samples * 4
			output_fits: a_out.count >= frame_count (a_samples) * mel_bins * 4
		do
			c_log_mel (a_wave.item, a_samples, filterbank.item, a_out.item)
		end

feature {NONE} -- Implementation

	filterbank: MANAGED_POINTER
			-- The 513 by 128 matrix.

	c_decimate (a_in: POINTER; a_n: INTEGER; a_out: POINTER; a_m, a_half: INTEGER)
			-- Kaiser low-pass (beta 11.2, centered at 10,550 Hz of 44,100) and every second sample.
		external
			"C inline use <math.h>"
		alias
			"[
				const float* x = (const float*)$a_in;
				float* y = (float*)$a_out;
				long n = (long)$a_n, m = (long)$a_m, k, j, t;
				const int H = (int)$a_half;
				const double fc = 10550.0 / 44100.0;
				const double beta = 11.2;
				const double pi = 3.14159265358979323846;
				double h[320];
				double i0b = 0.0, term, sum;
				int q;

				term = 1.0; i0b = 1.0;
				for (q = 1; q < 60; q++) { term *= (beta / 2.0 / q) * (beta / 2.0 / q); i0b += term; }
				for (j = 0; j <= H; j++) {
					double r = (double)j / (double)H, arg = beta * sqrt(1.0 - r * r), a = arg / 2.0, i0 = 1.0, tt = 1.0;
					double s = (j == 0) ? 2.0 * fc : sin(2.0 * pi * fc * (double)j) / (pi * (double)j);
					for (q = 1; q < 60; q++) { tt *= (a / q) * (a / q); i0 += tt; }
					h[j] = s * (i0 / i0b);
				}
				sum = h[0];
				for (j = 1; j <= H; j++) sum += 2.0 * h[j];
				for (j = 0; j <= H; j++) h[j] /= sum;
				for (k = 0; k < m; k++) {
					long c = 2 * k;
					double acc0, acc1, acc2, acc3;
					if (c - H >= 0 && c + H < n) {
						acc0 = h[0] * (double)x[c]; acc1 = 0.0; acc2 = 0.0; acc3 = 0.0;
						for (j = 1; j + 3 <= H; j += 4) {
							acc0 += h[j] * ((double)x[c - j] + (double)x[c + j]);
							acc1 += h[j + 1] * ((double)x[c - j - 1] + (double)x[c + j + 1]);
							acc2 += h[j + 2] * ((double)x[c - j - 2] + (double)x[c + j + 2]);
							acc3 += h[j + 3] * ((double)x[c - j - 3] + (double)x[c + j + 3]);
						}
						for (; j <= H; j++) acc0 += h[j] * ((double)x[c - j] + (double)x[c + j]);
						y[k] = (float)(acc0 + acc1 + acc2 + acc3);
					} else {
						acc0 = (c < n) ? h[0] * (double)x[c] : 0.0;
						for (j = 1; j <= H; j++) {
							t = c - j; if (t >= 0 && t < n) acc0 += h[j] * (double)x[t];
							t = c + j; if (t >= 0 && t < n) acc0 += h[j] * (double)x[t];
						}
						y[k] = (float)acc0;
					}
				}
			]"
		end

	c_log_mel (a_wave: POINTER; a_n: INTEGER; a_fb: POINTER; a_out: POINTER)
			-- Reflect-padded 1024-point Hann STFT, magnitude over 32, mel projection, log1p (1000 x).
		external
			"C inline use <math.h>, <stdlib.h>"
		alias
			"[
				const float* x = (const float*)$a_wave;
				const float* fb = (const float*)$a_fb;
				float* out = (float*)$a_out;
				const long n = (long)$a_n;
				const long frames = 1 + n / 441;
				const double pi = 3.14159265358979323846;
				double win[1024], cr[512], ci[512], re[1024], im[1024], mag[513];
				int rev[1024], lo[128], hi[128];
				double* fbt = (double*)malloc((size_t)128 * 513 * sizeof(double));
				long t, pos;
				int i, k, m, bits, len, half, step, j, base;

				for (i = 0; i < 1024; i++) win[i] = 0.5 - 0.5 * cos(2.0 * pi * (double)i / 1024.0);
				for (i = 0; i < 512; i++) { cr[i] = cos(2.0 * pi * (double)i / 1024.0); ci[i] = -sin(2.0 * pi * (double)i / 1024.0); }
				for (i = 0; i < 1024; i++) {
					int r = 0, v = i;
					for (bits = 0; bits < 10; bits++) { r = (r << 1) | (v & 1); v >>= 1; }
					rev[i] = r;
				}
				for (m = 0; m < 128; m++) {
					lo[m] = 513; hi[m] = -1;
					for (k = 0; k < 513; k++) {
						double v = (double)fb[k * 128 + m];
						fbt[m * 513 + k] = v;
						if (v != 0.0) { if (k < lo[m]) lo[m] = k; if (k > hi[m]) hi[m] = k; }
					}
				}
				for (t = 0; t < frames; t++) {
					for (i = 0; i < 1024; i++) {
						pos = t * 441 + i - 512;
						if (pos < 0) pos = -pos;
						if (pos >= n) pos = 2 * (n - 1) - pos;
						re[rev[i]] = (double)x[pos] * win[i];
						im[rev[i]] = 0.0;
					}
					for (len = 2; len <= 1024; len <<= 1) {
						half = len / 2; step = 1024 / len;
						for (base = 0; base < 1024; base += len) {
							for (j = 0; j < half; j++) {
								double wr = cr[j * step], wi = ci[j * step];
								int a = base + j, b = base + j + half;
								double tr = re[b] * wr - im[b] * wi;
								double ti = re[b] * wi + im[b] * wr;
								re[b] = re[a] - tr; im[b] = im[a] - ti;
								re[a] += tr; im[a] += ti;
							}
						}
					}
					for (k = 0; k < 513; k++) mag[k] = sqrt(re[k] * re[k] + im[k] * im[k]) / 32.0;
					for (m = 0; m < 128; m++) {
						double s = 0.0;
						for (k = lo[m]; k <= hi[m]; k++) s += mag[k] * fbt[m * 513 + k];
						out[t * 128 + m] = (float)log1p(1000.0 * s);
					}
				}
				free(fbt);
			]"
		end

invariant
	filterbank_sized: filterbank.count = filterbank_bytes

end
