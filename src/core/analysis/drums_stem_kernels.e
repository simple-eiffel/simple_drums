note
	description: "[
		The per-sample loops of step 3b (drum stems), as inline C over Clib/drums_stems.h. Stereo audio
		is planar here (the left channel's samples, then the right's), the layout HT-Demucs takes and
		gives. Every routine checks its arguments with contracts; the C itself has no checks.
	]"
	author: "Larry Rix"

class
	DRUMS_STEM_KERNELS

feature -- Overlap-add

	stem_window (a_window: POINTER; a_count, a_ramp: INTEGER_64)
			-- Fill `a_window' with `a_count' float32: ramps of `a_ramp' samples rising at the start and
			-- falling at the end (numpy linspace (0, 1, a_ramp) in float32), 1 between.
		require
			window_given: a_window /= default_pointer
			ramp_sensible: a_ramp >= 2 and 2 * a_ramp <= a_count
		do
			c_window (a_window, a_count, a_ramp)
		end

	stem_cut (a_segment, a_source: POINTER; a_total, a_start, a_count, a_segment_frames: INTEGER_64)
			-- Copy frames `a_start' to `a_start' + `a_count' - 1 of the planar stereo `a_source' (`a_total'
			-- frames a channel) into the planar stereo `a_segment' of `a_segment_frames', zeros after.
		require
			pointers_given: a_segment /= default_pointer and a_source /= default_pointer
			inside: a_start >= 0 and a_count >= 1 and a_start + a_count <= a_total
			fits: a_count <= a_segment_frames
		do
			c_cut (a_segment, a_source, a_total, a_start, a_count, a_segment_frames)
		end

	stem_add (a_target, a_weight: POINTER; a_total, a_start, a_count: INTEGER_64; a_stem: POINTER; a_stem_frames: INTEGER_64; a_window: POINTER)
			-- Add the first `a_count' frames of the planar stereo `a_stem' (`a_stem_frames' a channel) times
			-- `a_window' into `a_target' (planar, `a_total' frames) from `a_start', and the window into `a_weight'.
		require
			pointers_given: a_target /= default_pointer and a_weight /= default_pointer and a_stem /= default_pointer and a_window /= default_pointer
			inside: a_start >= 0 and a_count >= 1 and a_start + a_count <= a_total
			fits: a_count <= a_stem_frames
		do
			c_add (a_target, a_weight, a_total, a_start, a_count, a_stem, a_stem_frames, a_window)
		end

	stem_divide (a_target, a_weight: POINTER; a_total: INTEGER_64)
			-- Divide both channels of `a_target' by `a_weight' floored at 1e-8.
		require
			pointers_given: a_target /= default_pointer and a_weight /= default_pointer
			positive: a_total >= 1
		do
			c_divide (a_target, a_weight, a_total)
		end

feature -- Layout

	to_planar (a_source: POINTER; a_channels: INTEGER; a_frames: INTEGER_64; a_left, a_right: POINTER)
			-- Planar stereo from `a_frames' interleaved frames of `a_channels': one channel goes to both
			-- sides, two are split, more give each side the average of its channels (even left, odd right).
		require
			pointers_given: a_source /= default_pointer and a_left /= default_pointer and a_right /= default_pointer
			channels_valid: a_channels >= 1 and a_channels <= 32
			frames_not_negative: a_frames >= 0
		do
			if a_frames > 0 then
				c_to_planar (a_source, a_channels, a_frames, a_left, a_right)
			end
		end

	to_interleaved (a_left, a_right: POINTER; a_frames: INTEGER_64; a_target: POINTER)
			-- Interleaved stereo from planar.
		require
			pointers_given: a_target /= default_pointer and a_left /= default_pointer and a_right /= default_pointer
			frames_not_negative: a_frames >= 0
		do
			if a_frames > 0 then
				c_to_interleaved (a_left, a_right, a_frames, a_target)
			end
		end

feature -- Measurement

	compare_samples (a_samples, a_reference: POINTER; a_count: INTEGER_64; a_out: POINTER)
			-- Four doubles at `a_out': the largest absolute difference, the reference's largest absolute
			-- value, the sum of the reference squared and the sum of the difference squared.
		require
			pointers_given: a_samples /= default_pointer and a_reference /= default_pointer and a_out /= default_pointer
			count_not_negative: a_count >= 0
		do
			c_compare (a_samples, a_reference, a_count, a_out)
		end

feature {NONE} -- C externals

	c_window (a_window: POINTER; a_count, a_ramp: INTEGER_64)
		external "C inline use %"drums_stems.h%""
		alias "drums_stem_window ((float *) $a_window, (int64_t) $a_count, (int64_t) $a_ramp);"
		end

	c_cut (a_segment, a_source: POINTER; a_total, a_start, a_count, a_segment_frames: INTEGER_64)
		external "C inline use %"drums_stems.h%""
		alias "drums_stem_cut ((float *) $a_segment, (const float *) $a_source, (int64_t) $a_total, (int64_t) $a_start, (int64_t) $a_count, (int64_t) $a_segment_frames);"
		end

	c_add (a_target, a_weight: POINTER; a_total, a_start, a_count: INTEGER_64; a_stem: POINTER; a_stem_frames: INTEGER_64; a_window: POINTER)
		external "C inline use %"drums_stems.h%""
		alias "drums_stem_add ((float *) $a_target, (float *) $a_weight, (int64_t) $a_total, (int64_t) $a_start, (int64_t) $a_count, (const float *) $a_stem, (int64_t) $a_stem_frames, (const float *) $a_window);"
		end

	c_divide (a_target, a_weight: POINTER; a_total: INTEGER_64)
		external "C inline use %"drums_stems.h%""
		alias "drums_stem_divide ((float *) $a_target, (float *) $a_weight, (int64_t) $a_total);"
		end

	c_to_planar (a_source: POINTER; a_channels: INTEGER; a_frames: INTEGER_64; a_left, a_right: POINTER)
		external "C inline use %"drums_stems.h%""
		alias "drums_to_planar ((const float *) $a_source, (int) $a_channels, (int64_t) $a_frames, (float *) $a_left, (float *) $a_right);"
		end

	c_to_interleaved (a_left, a_right: POINTER; a_frames: INTEGER_64; a_target: POINTER)
		external "C inline use %"drums_stems.h%""
		alias "drums_to_interleaved ((const float *) $a_left, (const float *) $a_right, (int64_t) $a_frames, (float *) $a_target);"
		end

	c_compare (a_samples, a_reference: POINTER; a_count: INTEGER_64; a_out: POINTER)
		external "C inline use %"drums_stems.h%""
		alias "drums_compare ((const float *) $a_samples, (const float *) $a_reference, (int64_t) $a_count, (double *) $a_out);"
		end

end
