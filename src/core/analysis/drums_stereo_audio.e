note
	description: "[
		A whole recording as planar float32 stereo (the left channel's samples, then the right's) at one
		rate: what the drum separator takes and gives (step 3b). `read' decodes any file the platform can
		(AUDIO_FLOAT_DECODER, so nothing is rounded to 16 bits), makes it stereo (mono to both sides,
		more channels averaged per side) and resamples it (DSP_RESAMPLER, high quality) to the rate asked
		for; `source_rate' keeps the recording's own rate, and `resample_to' takes a stem back to it, so
		the player can play the stem beside the song (step 3c). `save' writes a float WAV. Recordings longer than Maximum_seconds are refused when read, at
		run time in every build: the separator holds three copies in memory.
	]"
	author: "Larry Rix"

class
	DRUMS_STEREO_AUDIO

inherit
	DRUMS_STEM_KERNELS

create
	make

feature {NONE} -- Initialization

	make (a_frames, a_rate: INTEGER)
			-- Silence of `a_frames' frames at `a_rate'.
		require
			frames_valid: a_frames >= 0 and a_frames <= Maximum_frames
			rate_positive: a_rate > 0
		do
			frames := a_frames
			sample_rate := a_rate
			create samples.make (byte_count (a_frames))
			samples.item.memory_set (0, samples.count)
			create last_error.make_empty
		ensure
			sized: frames = a_frames and sample_rate = a_rate
			no_error: not has_error
		end

feature -- Access

	frames: INTEGER
			-- Frames per channel.

	sample_rate: INTEGER
			-- Frames a second.

	samples: MANAGED_POINTER
			-- The left channel's `frames' float32, then the right's.

	last_error: STRING_32
			-- Why the last `read' or `save' failed; empty when it worked.

	source_rate: INTEGER
			-- The own rate of the recording last given to `read' (0 before any).

	left: POINTER
			-- The left channel's first sample.
		do
			Result := samples.item
		end

	right: POINTER
			-- The right channel's first sample.
		do
			Result := samples.item + frames * 4
		end

	item (a_frame, a_channel: INTEGER): REAL_32
			-- Sample `a_frame' (from 0) of `a_channel' (0 left, 1 right).
		require
			frame_valid: a_frame >= 0 and a_frame < frames
			channel_valid: a_channel = 0 or a_channel = 1
		do
			Result := samples.read_real_32 ((a_channel * frames + a_frame) * 4)
		end

	duration: REAL_64
			-- Seconds.
		do
			Result := frames / sample_rate
		end

	new_mono: DSP_SIGNAL
			-- The mean of the two channels, sample by sample.
		require
			not_empty: frames > 0
		do
			create Result.make (frames, sample_rate)
			c_channel_mean (left, right, frames, Result.data.item)
		ensure
			same_length: Result.count = frames
		end

	peak: REAL_32
			-- The largest absolute sample.
		local
			l_kernels: DRUMS_KERNELS
		do
			create l_kernels
			Result := l_kernels.peak_abs (samples.item, frames.to_integer_64 * 2)
		end

	difference (a_reference: DRUMS_STEREO_AUDIO): TUPLE [percent_of_peak, decibels: REAL_64]
			-- How far this is from `a_reference': the largest difference as a percentage of the reference's
			-- peak, and the reference's energy over the difference's in decibels (signal to difference).
		require
			same_length: a_reference.frames = frames
		local
			l_out: MANAGED_POINTER
			l_percent, l_decibels: REAL_64
		do
			create l_out.make (32)
			compare_samples (samples.item, a_reference.samples.item, frames.to_integer_64 * 2, l_out.item)
			if l_out.read_real_64 (8) > 0.0 then
				l_percent := 100.0 * l_out.read_real_64 (0) / l_out.read_real_64 (8)
			end
			if l_out.read_real_64 (24) > 0.0 and l_out.read_real_64 (16) > 0.0 then
				l_decibels := 10.0 * {DOUBLE_MATH}.log10 (l_out.read_real_64 (16) / l_out.read_real_64 (24))
			else
				l_decibels := 999.0
			end
			Result := [l_percent, l_decibels]
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `read' or `save' fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	read (a_path: PATH; a_rate: INTEGER)
			-- Replace the audio with the recording at `a_path', as stereo at `a_rate'.
		require
			rate_positive: a_rate > 0
		local
			l_decoder: AUDIO_FLOAT_DECODER
			l_left, l_right: MANAGED_POINTER
			l_count, l_limit: INTEGER
			l_done: BOOLEAN
		do
			last_error.wipe_out
			create l_decoder.make
			if not l_decoder.open (a_path.name) then
				last_error := {STRING_32} "This recording cannot be read: " + l_decoder.last_error
			elseif l_decoder.sample_rate > Maximum_rate then
				last_error := {STRING_32} "This recording's rate, " + l_decoder.sample_rate.out + {STRING_32} " frames a second, is higher than the drums can be separated at"
				l_decoder.close
			else
				source_rate := l_decoder.sample_rate
				l_limit := Maximum_seconds * l_decoder.sample_rate
				create l_left.make (Chunk_frames * 4)
				create l_right.make (Chunk_frames * 4)
				from until l_done loop
					if attached l_decoder.read_float_chunk (Chunk_frames) as al_chunk then
						if l_count + al_chunk.frame_count > l_limit then
							last_error := {STRING_32} "This recording is longer than " + (Maximum_seconds // 60).out + {STRING_32} " minutes, the longest the drums can be separated from"
							l_done := True
						else
							if (l_count + al_chunk.frame_count) * 4 > l_left.count then
								l_left.resize (((l_count + al_chunk.frame_count) * 4 * 2).min (l_limit * 4 + Chunk_frames * 4))
								l_right.resize (l_left.count)
							end
							to_planar (al_chunk.data.item, al_chunk.channels, al_chunk.frame_count, l_left.item + l_count * 4, l_right.item + l_count * 4)
							l_count := l_count + al_chunk.frame_count
						end
					else
						l_done := True
						if l_decoder.has_error then
							last_error := {STRING_32} "This recording could not be read to the end: " + l_decoder.last_error
						end
					end
				end
				if not has_error then
					take_at_rate (l_left.item, l_right.item, l_count, l_decoder.sample_rate, a_rate)
				end
				l_decoder.close
			end
		ensure
			rate_set: not has_error implies sample_rate = a_rate
		end

	read_float_wav (a_path: PATH; a_rate: INTEGER)
			-- Replace the audio with the float WAV at `a_path' (a drum stem, as `save' writes them), as stereo
			-- at `a_rate', with plain file reads (DRUMS_FLOAT_WAV_READER): no platform decoder opens the file,
			-- so the player can read it at the same time without waiting (step 3d found a file Media Foundation
			-- had decoded slow to read through another handle).
		require
			rate_positive: a_rate > 0
		local
			l_reader: DRUMS_FLOAT_WAV_READER
			l_data, l_left, l_right: MANAGED_POINTER
			l_count, l_got: INTEGER
			l_done: BOOLEAN
		do
			last_error.wipe_out
			create l_reader.make
			l_reader.open (a_path)
			if l_reader.has_error then
				last_error := {STRING_32} "This drum stem cannot be read: " + l_reader.last_error
			elseif l_reader.sample_rate > Maximum_rate or l_reader.frames > Maximum_seconds * l_reader.sample_rate then
				last_error := {STRING_32} "This drum stem is too long or its rate too high"
				l_reader.close
			else
				source_rate := l_reader.sample_rate
				create l_data.make ((l_reader.frames * l_reader.frame_bytes).max (4))
				from until l_done loop
					l_got := l_reader.read (l_data, l_count * l_reader.frame_bytes, (l_reader.frames - l_count).min (Chunk_frames))
					l_count := l_count + l_got
					l_done := l_got = 0 or l_count >= l_reader.frames
				end
				if l_reader.has_error then
					last_error := {STRING_32} "This drum stem could not be read to the end: " + l_reader.last_error
				else
					create l_left.make ((l_count * 4).max (4))
					create l_right.make ((l_count * 4).max (4))
					to_planar (l_data.item, l_reader.channels, l_count, l_left.item, l_right.item)
					take_at_rate (l_left.item, l_right.item, l_count, l_reader.sample_rate, a_rate)
				end
				l_reader.close
			end
		ensure
			rate_set: not has_error implies sample_rate = a_rate
		end

	resample_to (a_rate: INTEGER)
			-- Make the audio `a_rate' frames a second (DSP_RESAMPLER, high quality, as `read' does).
		require
			rate_valid: a_rate > 0 and a_rate <= Maximum_rate
		local
			l_resampler: DSP_RESAMPLER
			l_left_signal, l_right_signal: DSP_SIGNAL
		do
			if a_rate /= sample_rate and frames > 0 then
				create l_resampler.make (sample_rate, a_rate, {DSP_RESAMPLER}.Quality_high)
				create l_left_signal.make_from_pointer (left, frames, sample_rate)
				create l_right_signal.make_from_pointer (right, frames, sample_rate)
				l_left_signal := l_resampler.resample (l_left_signal)
				l_right_signal := l_resampler.resample (l_right_signal)
				set_from (l_left_signal.data.item, l_right_signal.data.item, l_left_signal.count.min (l_right_signal.count).min (Maximum_frames), a_rate)
			else
				sample_rate := a_rate
			end
		ensure
			rate_set: sample_rate = a_rate
		end

	save (a_path: PATH)
			-- Write the audio as a float WAV at `a_path'.
		local
			l_buffer: AUDIO_FLOAT_BUFFER
		do
			last_error.wipe_out
			create l_buffer.make (frames, 2, sample_rate)
			to_interleaved (left, right, frames, l_buffer.data.item)
			l_buffer.save_to_wav (a_path.name)
			if not l_buffer.is_saved then
				last_error := {STRING_32} "The stem could not be written: " + l_buffer.last_error.to_string_32
			end
		end

feature -- Constants

	Maximum_seconds: INTEGER = 1200
			-- The longest recording `read' accepts (20 minutes).

	Maximum_frames: INTEGER = 230_400_000
			-- 20 minutes at the highest rate (a stem taken back to the song's own rate).

	Maximum_rate: INTEGER = 192_000
			-- The highest rate `read' accepts.

	Chunk_frames: INTEGER = 65_536
			-- Frames decoded at a time.

feature {NONE} -- Implementation

	c_channel_mean (a_left, a_right: POINTER; a_frames: INTEGER; a_target: POINTER)
			-- The mean of the two channels, sample by sample, into `a_target'.
		external
			"C inline"
		alias
			"[
				{
					const float *l_left = (const float *) $a_left;
					const float *l_right = (const float *) $a_right;
					float *l_target = (float *) $a_target;
					EIF_INTEGER i;
					for (i = 0; i < $a_frames; i++) {
						l_target [i] = (float) (((double) l_left [i] + (double) l_right [i]) * 0.5);
					}
				}
			]"
		end

	byte_count (a_frames: INTEGER): INTEGER
			-- Bytes for `a_frames' planar stereo float32 frames (at least 8).
		do
			Result := (a_frames * 8).max (8)
		end

	take_at_rate (a_left, a_right: POINTER; a_frames, a_source_rate, a_rate: INTEGER)
			-- Take `a_frames' of each channel at `a_source_rate' from `a_left' and `a_right', as `a_rate'.
		require
			frames_not_negative: a_frames >= 0
			rates_positive: a_source_rate > 0 and a_rate > 0
		local
			l_resampler: DSP_RESAMPLER
			l_left_signal, l_right_signal: DSP_SIGNAL
		do
			if a_source_rate = a_rate then
				set_from (a_left, a_right, a_frames.min (Maximum_frames), a_rate)
			else
				create l_resampler.make (a_source_rate, a_rate, {DSP_RESAMPLER}.Quality_high)
				create l_left_signal.make_from_pointer (a_left, a_frames, a_source_rate)
				create l_right_signal.make_from_pointer (a_right, a_frames, a_source_rate)
				l_left_signal := l_resampler.resample (l_left_signal)
				l_right_signal := l_resampler.resample (l_right_signal)
				set_from (l_left_signal.data.item, l_right_signal.data.item, l_left_signal.count.min (Maximum_frames), a_rate)
			end
		ensure
			rate_set: sample_rate = a_rate
		end

	set_from (a_left, a_right: POINTER; a_frames, a_rate: INTEGER)
			-- Take `a_frames' of each channel from `a_left' and `a_right'.
		require
			frames_valid: a_frames >= 0 and a_frames <= Maximum_frames
		do
			frames := a_frames
			sample_rate := a_rate
			create samples.make (byte_count (a_frames))
			if a_frames > 0 then
				samples.item.memory_copy (a_left, a_frames * 4)
				(samples.item + a_frames * 4).memory_copy (a_right, a_frames * 4)
			end
		ensure
			set: frames = a_frames and sample_rate = a_rate
		end

invariant
	error_attached: last_error /= Void
	sized: samples.count >= frames * 8
	frames_valid: frames >= 0 and frames <= Maximum_frames
	rate_positive: sample_rate > 0

end
