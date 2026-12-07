note
	description: "[
		The per-sample loops of simple_drums step 1b, as inline C over Clib/drums_audio.h. Every
		routine takes plain pointers into interleaved float32 frames (or 16-bit frames) and checks
		its arguments with contracts; the C itself has no checks. A class that needs a loop
		inherits this one, as simple_stretch's classes inherit STRETCH_KERNELS.
	]"
	author: "Larry Rix"

class
	DRUMS_KERNELS

feature -- Conversion

	mix_down (a_source: POINTER; a_channels: INTEGER; a_frames: INTEGER; a_target: POINTER)
			-- Mix `a_frames' frames of `a_channels' (more than 2) channels to stereo float32 at `a_target'.
		require
			source_given: a_source /= default_pointer
			target_given: a_target /= default_pointer
			more_than_stereo: a_channels > 2 and a_channels <= 8
			frames_not_negative: a_frames >= 0
		do
			if a_frames > 0 then
				c_mixdown (a_source, a_channels, a_frames.to_integer_64, a_target)
			end
		end

	stereo_to_mono (a_source: POINTER; a_frames: INTEGER; a_target: POINTER)
			-- The mean of the two sides of `a_frames' interleaved stereo float32 frames, as mono float32 at `a_target'.
		require
			source_given: a_source /= default_pointer
			target_given: a_target /= default_pointer
			frames_not_negative: a_frames >= 0
		do
			if a_frames > 0 then
				c_stereo_to_mono (a_source, a_frames.to_integer_64, a_target)
			end
		end

	float_to_pcm16 (a_source: POINTER; a_samples: INTEGER_64; a_target: POINTER)
			-- Convert `a_samples' float32 samples to 16-bit: round to nearest, clip to the 16-bit range.
		require
			samples_not_negative: a_samples >= 0
			pointers_given: a_samples > 0 implies (a_source /= default_pointer and a_target /= default_pointer)
		do
			if a_samples > 0 then
				c_float_to_pcm16 (a_source, a_samples, a_target)
			end
		end

feature -- Waveform

	compute_peaks (a_mono: POINTER; a_frames: INTEGER; a_buckets: INTEGER; a_target: POINTER)
			-- Minimum and maximum of each of `a_buckets' buckets of the mono samples, 2 float32 per bucket.
			-- Bucket b covers frames from b * frames // buckets to (b + 1) * frames // buckets.
		require
			mono_given: a_mono /= default_pointer
			target_given: a_target /= default_pointer
			frames_positive: a_frames > 0
			buckets_valid: a_buckets >= 1 and a_buckets <= a_frames
		do
			c_peaks (a_mono, a_frames.to_integer_64, a_buckets, a_target)
		end

feature -- Click and gain

	render_click (a_target: POINTER; a_frames, a_rate: INTEGER; a_frequency, a_amplitude: REAL_64)
			-- Synthesize one click of `a_frames' mono frames into `a_target'.
		require
			target_given: a_target /= default_pointer
			frames_positive: a_frames > 0
			rate_positive: a_rate > 0
			frequency_positive: a_frequency > 0.0
			amplitude_valid: a_amplitude > 0.0 and a_amplitude <= 1.0
		do
			c_click_render (a_target, a_frames, a_rate, a_frequency, a_amplitude)
		end

	mix_click (a_target: POINTER; a_target_frames, a_channels, a_offset: INTEGER; a_click: POINTER; a_click_frames: INTEGER)
			-- Add the mono click to every channel of the target, its first sample on target frame `a_offset'
			-- (negative when the click began before the target; frames outside the target are skipped).
		require
			target_given: a_target /= default_pointer
			click_given: a_click /= default_pointer
			sizes_valid: a_target_frames > 0 and a_channels >= 1 and a_click_frames > 0
		do
			c_click_mix (a_target, a_target_frames, a_channels, a_offset, a_click, a_click_frames)
		end

	ramp_gain (a_buffer: POINTER; a_frames, a_channels: INTEGER; a_from, a_to: REAL_64)
			-- Scale frame i of `a_frames' by a_from + (a_to - a_from) * i / a_frames.
		require
			buffer_given: a_buffer /= default_pointer
			sizes_valid: a_frames > 0 and a_channels >= 1
			gains_valid: a_from >= 0.0 and a_to >= 0.0
		do
			c_gain_ramp (a_buffer, a_frames, a_channels, a_from, a_to)
		end

feature -- Measurement (used by the tests and by the worker's checks)

	first_difference (a_one, a_other: POINTER; a_samples: INTEGER_64): INTEGER_64
			-- Index of the first differing 16-bit sample, or -1 when the two arrays are equal.
		require
			pointers_given: a_samples > 0 implies (a_one /= default_pointer and a_other /= default_pointer)
		do
			if a_samples > 0 then
				Result := c_first_difference16 (a_one, a_other, a_samples)
			else
				Result := -1
			end
		ensure
			in_range: Result >= -1 and Result < a_samples
		end

	largest_jump (a_pcm: POINTER; a_frames, a_channels, a_channel: INTEGER): INTEGER
			-- The largest absolute difference between neighboring 16-bit samples of one channel.
		require
			pcm_given: a_pcm /= default_pointer
			frames_positive: a_frames > 0
			channel_valid: a_channel >= 0 and a_channel < a_channels
		do
			Result := c_largest_jump16 (a_pcm, a_frames.to_integer_64, a_channels, a_channel)
		ensure
			not_negative: Result >= 0
		end

	first_nonzero_frame (a_pcm: POINTER; a_from, a_frames, a_channels: INTEGER_64): INTEGER_64
			-- The first frame in `a_from' .. `a_frames' - 1 with a nonzero sample in any channel, or -1.
		require
			pcm_given: a_pcm /= default_pointer
			range_valid: a_from >= 0 and a_frames >= a_from
			channels_positive: a_channels >= 1
		do
			Result := c_first_nonzero16 (a_pcm, a_from, a_frames, a_channels.to_integer_32)
		ensure
			in_range: Result >= -1 and Result < a_frames
		end

	nonzero_count (a_pcm: POINTER; a_from, a_to, a_channels: INTEGER_64): INTEGER_64
			-- How many samples of frames `a_from' .. `a_to' - 1 are not zero.
		require
			pcm_given: a_pcm /= default_pointer
			range_valid: a_from >= 0 and a_to >= a_from
			channels_positive: a_channels >= 1
		do
			Result := c_count_nonzero16 (a_pcm, a_from, a_to, a_channels.to_integer_32)
		ensure
			not_negative: Result >= 0
		end

	now_seconds: REAL_64
			-- A monotonic clock, in seconds.
		do
			Result := c_now_seconds
		end

feature -- Drum samples

	mix_pcm16 (a_target: POINTER; a_target_frames, a_at: INTEGER_64; a_source: POINTER; a_count: INTEGER_64; a_gain: REAL_64; a_fade: INTEGER_64)
			-- Add `a_count' stereo 16-bit frames from `a_source' into the `a_target_frames' stereo float32
			-- frames at `a_target', from frame `a_at', times `a_gain'; the last `a_fade' fade to silence.
			-- Frames outside the target are skipped.
		require
			target_given: a_target /= default_pointer
			target_not_negative: a_target_frames >= 0
			count_not_negative: a_count >= 0
			source_given: a_count > 0 implies a_source /= default_pointer
			fade_in_range: a_fade >= 0 and a_fade <= a_count
			gain_not_negative: a_gain >= 0.0
		do
			if a_count > 0 then
				c_mix_pcm16 (a_target, a_target_frames, a_at, a_source, a_count, a_gain, a_fade)
			end
		end

	peak_abs (a_samples_at: POINTER; a_samples: INTEGER_64): REAL_32
			-- The largest absolute value of `a_samples' float32 samples.
		require
			samples_not_negative: a_samples >= 0
			given: a_samples > 0 implies a_samples_at /= default_pointer
		do
			if a_samples > 0 then
				Result := c_peak_abs (a_samples_at, a_samples)
			end
		ensure
			not_negative: Result >= 0.0
		end

	scale_samples (a_samples_at: POINTER; a_samples: INTEGER_64; a_gain: REAL_64)
			-- Multiply `a_samples' float32 samples by `a_gain'.
		require
			samples_not_negative: a_samples >= 0
			given: a_samples > 0 implies a_samples_at /= default_pointer
		do
			if a_samples > 0 then
				c_scale (a_samples_at, a_samples, a_gain)
			end
		end

feature {NONE} -- C externals

	c_mix_pcm16 (a_target: POINTER; a_target_frames, a_at: INTEGER_64; a_source: POINTER; a_count: INTEGER_64; a_gain: REAL_64; a_fade: INTEGER_64)
		external "C inline use %"drums_audio.h%""
		alias "drums_mix_pcm16 ((float *) $a_target, (int64_t) $a_target_frames, (int64_t) $a_at, (const int16_t *) $a_source, (int64_t) $a_count, (double) $a_gain, (int64_t) $a_fade);"
		end

	c_peak_abs (a_samples_at: POINTER; a_samples: INTEGER_64): REAL_32
		external "C inline use %"drums_audio.h%""
		alias "return (EIF_REAL_32) drums_peak_abs ((const float *) $a_samples_at, (int64_t) $a_samples);"
		end

	c_scale (a_samples_at: POINTER; a_samples: INTEGER_64; a_gain: REAL_64)
		external "C inline use %"drums_audio.h%""
		alias "drums_scale ((float *) $a_samples_at, (int64_t) $a_samples, (double) $a_gain);"
		end

	c_stereo_to_mono (a_src: POINTER; a_frames: INTEGER_64; a_dst: POINTER)
		external "C inline use %"drums_audio.h%""
		alias "drums_stereo_to_mono ((const float *) $a_src, (int64_t) $a_frames, (float *) $a_dst);"
		end

	c_mixdown (a_src: POINTER; a_channels: INTEGER; a_frames: INTEGER_64; a_dst: POINTER)
		external "C inline use %"drums_audio.h%""
		alias "drums_mixdown ((const float *) $a_src, (int) $a_channels, (int64_t) $a_frames, (float *) $a_dst);"
		end

	c_float_to_pcm16 (a_src: POINTER; a_samples: INTEGER_64; a_dst: POINTER)
		external "C inline use %"drums_audio.h%""
		alias "drums_float_to_pcm16 ((const float *) $a_src, (int64_t) $a_samples, (int16_t *) $a_dst);"
		end

	c_peaks (a_mono: POINTER; a_frames: INTEGER_64; a_buckets: INTEGER; a_out: POINTER)
		external "C inline use %"drums_audio.h%""
		alias "drums_peaks ((const float *) $a_mono, (int64_t) $a_frames, (int) $a_buckets, (float *) $a_out);"
		end

	c_click_render (a_out: POINTER; a_frames, a_rate: INTEGER; a_freq, a_amp: REAL_64)
		external "C inline use %"drums_audio.h%""
		alias "drums_click_render ((float *) $a_out, (int) $a_frames, (int) $a_rate, (double) $a_freq, (double) $a_amp);"
		end

	c_click_mix (a_target: POINTER; a_target_frames, a_channels, a_offset: INTEGER; a_click: POINTER; a_click_frames: INTEGER)
		external "C inline use %"drums_audio.h%""
		alias "drums_click_mix ((float *) $a_target, (int) $a_target_frames, (int) $a_channels, (int) $a_offset, (const float *) $a_click, (int) $a_click_frames);"
		end

	c_gain_ramp (a_buffer: POINTER; a_frames, a_channels: INTEGER; a_from, a_to: REAL_64)
		external "C inline use %"drums_audio.h%""
		alias "drums_gain_ramp ((float *) $a_buffer, (int) $a_frames, (int) $a_channels, (double) $a_from, (double) $a_to);"
		end

	c_first_difference16 (a_one, a_other: POINTER; a_samples: INTEGER_64): INTEGER_64
		external "C inline use %"drums_audio.h%""
		alias "return (EIF_INTEGER_64) drums_first_difference16 ((const int16_t *) $a_one, (const int16_t *) $a_other, (int64_t) $a_samples);"
		end

	c_largest_jump16 (a_pcm: POINTER; a_frames: INTEGER_64; a_channels, a_channel: INTEGER): INTEGER
		external "C inline use %"drums_audio.h%""
		alias "return (EIF_INTEGER) drums_largest_jump16 ((const int16_t *) $a_pcm, (int64_t) $a_frames, (int) $a_channels, (int) $a_channel);"
		end

	c_first_nonzero16 (a_pcm: POINTER; a_from, a_frames: INTEGER_64; a_channels: INTEGER): INTEGER_64
		external "C inline use %"drums_audio.h%""
		alias "return (EIF_INTEGER_64) drums_first_nonzero16 ((const int16_t *) $a_pcm, (int64_t) $a_from, (int64_t) $a_frames, (int) $a_channels);"
		end

	c_count_nonzero16 (a_pcm: POINTER; a_from, a_to: INTEGER_64; a_channels: INTEGER): INTEGER_64
		external "C inline use %"drums_audio.h%""
		alias "return (EIF_INTEGER_64) drums_count_nonzero16 ((const int16_t *) $a_pcm, (int64_t) $a_from, (int64_t) $a_to, (int) $a_channels);"
		end

	c_now_seconds: REAL_64
		external "C inline use %"drums_timer.h%""
		alias "return (EIF_REAL_64) drums_now_seconds ();"
		end

end
