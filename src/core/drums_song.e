note
	description: "[
		A song loaded for practice: the whole file decoded (AUDIO_FLOAT_DECODER, at the file's own
		sample rate) into a STRETCH_SOURCE and analyzed once. Mono stays mono, stereo stays stereo,
		more than two channels are mixed down to stereo (DRUMS_KERNELS.mix_down). A missing file or
		a file that is not audio leaves the song not loaded with `has_error' and a message; nothing
		is raised. `peaks' gives the minimum and maximum of each bucket of the mono mix for drawing
		the waveform.
	]"
	author: "Larry Rix"

class
	DRUMS_SONG

inherit
	DRUMS_KERNELS

create
	make

feature {NONE} -- Initialization

	make
			-- A song with nothing loaded.
		do
			create path.make_empty
			create title.make_empty
			create last_error.make_empty
		ensure
			not_loaded: not is_loaded
			no_error: not has_error
		end

feature -- Access

	path: STRING_32
			-- The file last given to `load'.

	title: STRING_32
			-- The file's name, with its folder taken off.

	is_loaded: BOOLEAN
			-- Is a song held, decoded and analyzed?

	has_error: BOOLEAN
			-- Did the last `load' fail?

	last_error: STRING_32
			-- Why the last `load' failed; empty when it did not.

	source: STRETCH_SOURCE
			-- The decoded, analyzed song.
		require
			loaded: is_loaded
		do
			check attached internal_source as al_source then
				Result := al_source
			end
		ensure
			analyzed: Result.is_analyzed
			same_rate: Result.sample_rate = sample_rate
			same_channels: Result.channels = channels
		end

	sample_rate: INTEGER
			-- The file's own frames per second.

	channels: INTEGER
			-- 1 for a mono file, 2 for anything else (more than 2 are mixed down).

	file_channels: INTEGER
			-- Channels the file has.

	frame_count: INTEGER
			-- Frames held.
		do
			if attached internal_source as al_source then
				Result := al_source.frames
			end
		end

	duration: REAL_64
			-- Length in seconds.
		do
			if attached internal_source as al_source then
				Result := al_source.duration
			end
		ensure
			not_negative: Result >= 0.0
		end

feature -- Waveform

	peaks (a_bucket_count: INTEGER): MANAGED_POINTER
			-- Minimum and maximum of each of `a_bucket_count' buckets of the mono mix, as 2 float32 per bucket
			-- (minimum, maximum), in order. Bucket b covers frames from b * frames // buckets to (b + 1) * frames // buckets.
		require
			loaded: is_loaded
			buckets_valid: a_bucket_count >= 1 and a_bucket_count <= frame_count
		do
			create Result.make (a_bucket_count * 8)
			compute_peaks (source.mono.item, source.frames, a_bucket_count, Result.item)
		ensure
			sized: Result.count = a_bucket_count * 8
		end

feature -- Operations

	load (a_path: READABLE_STRING_GENERAL)
			-- Decode the whole file, mix it down when it has more than 2 channels, and analyze it.
			-- On failure `is_loaded' is False, `has_error' is True and `last_error' says why.
		require
			path_given: not a_path.is_empty
		local
			l_decoder: AUDIO_FLOAT_DECODER
			l_chunks: ARRAYED_LIST [AUDIO_FLOAT_BUFFER]
			l_total: INTEGER_64
			l_source: STRETCH_SOURCE
			l_chunk: detachable AUDIO_FLOAT_BUFFER
			l_done: BOOLEAN
			l_frame: INTEGER
			l_bytes_in, l_bytes_out: INTEGER
			l_out_channels: INTEGER
			i: INTEGER
			l_failed: BOOLEAN
		do
			internal_source := Void
			is_loaded := False
			has_error := False
			last_error.wipe_out
			path := a_path.to_string_32
			title := file_name_of (path)
			create l_decoder.make
			if not l_decoder.open (a_path) then
				fail (l_decoder.last_error)
			else
				create l_chunks.make (64)
				from
				until
					l_done
				loop
					l_chunk := l_decoder.read_float_chunk (Chunk_frames)
					if attached l_chunk as al_chunk then
						l_chunks.extend (al_chunk)
						l_total := l_total + al_chunk.frame_count
						if l_total * l_decoder.channels > Maximum_samples then
							l_done := True
							l_failed := True
							fail ({STRING_32} "The file is too long to hold in memory")
						end
					else
						l_done := True
						if l_decoder.has_error then
							l_failed := True
							fail (l_decoder.last_error)
						end
					end
				end
				sample_rate := l_decoder.sample_rate
				file_channels := l_decoder.channels
				l_decoder.close
				if not l_failed then
					if l_total = 0 then
						fail ({STRING_32} "The file holds no audio")
					elseif sample_rate < 8000 or sample_rate > 192000 then
						fail ({STRING_32} "Unsupported sample rate " + sample_rate.out.to_string_32)
					else
						if file_channels > 2 then
							l_out_channels := 2
						else
							l_out_channels := file_channels
						end
						channels := l_out_channels
						create l_source.make (l_out_channels, sample_rate, l_total.to_integer_32)
						l_bytes_in := file_channels * 4
						l_bytes_out := l_out_channels * 4
						from
							i := 1
							l_frame := 0
						until
							i > l_chunks.count
						loop
							if attached l_chunks.i_th (i) as al_c then
								if file_channels > 2 then
									mix_down (al_c.data.item, file_channels, al_c.frame_count, l_source.data.item + l_frame * l_bytes_out)
								else
									(l_source.data.item + l_frame * l_bytes_out).memory_copy (al_c.data.item, al_c.frame_count * l_bytes_in)
								end
								l_frame := l_frame + al_c.frame_count
							end
							i := i + 1
						end
						l_source.analyze
						internal_source := l_source
						is_loaded := True
					end
				end
			end
		ensure
			outcome_is_one_of_two: is_loaded = not has_error
			message_when_failed: has_error implies not last_error.is_empty
			clean_when_loaded: is_loaded implies last_error.is_empty
			format_when_loaded: is_loaded implies (sample_rate > 0 and channels >= 1 and channels <= 2 and frame_count > 0)
		end

	load_buffer (a_buffer: AUDIO_FLOAT_BUFFER; a_title: READABLE_STRING_GENERAL)
			-- Hold `a_buffer' (a drum part rendered from a recorded kit) as the song called `a_title', and analyze it.
		require
			title_given: not a_title.is_empty
			has_frames: a_buffer.frame_count > 0
			channels_valid: a_buffer.channels >= 1 and a_buffer.channels <= 2
			rate_valid: a_buffer.sample_rate >= 8000 and a_buffer.sample_rate <= 192000
		local
			l_source: STRETCH_SOURCE
		do
			has_error := False
			last_error.wipe_out
			path := a_title.to_string_32
			title := path.twin
			sample_rate := a_buffer.sample_rate
			file_channels := a_buffer.channels
			channels := a_buffer.channels
			create l_source.make_from_pointer (a_buffer.data.item, channels, sample_rate, a_buffer.frame_count)
			l_source.analyze
			internal_source := l_source
			is_loaded := True
		ensure
			loaded: is_loaded and not has_error
			same_frames: frame_count = a_buffer.frame_count
			same_format: sample_rate = a_buffer.sample_rate and channels = a_buffer.channels
		end

	reject (a_why: READABLE_STRING_GENERAL)
			-- Let go of the song held: `a_why' says why there is none.
		require
			reason_given: not a_why.is_empty
		do
			path := ""
			title := ""
			fail (a_why)
		ensure
			failed: has_error and not is_loaded
		end

feature {NONE} -- Implementation

	internal_source: detachable STRETCH_SOURCE
			-- The decoded song.

	Chunk_frames: INTEGER = 65536
			-- Frames asked of the decoder at a time.

	Maximum_samples: INTEGER_64 = 536000000
			-- Most samples a STRETCH_SOURCE can hold, with a little to spare.

	fail (a_message: READABLE_STRING_GENERAL)
			-- Record a failed load.
		do
			is_loaded := False
			has_error := True
			internal_source := Void
			last_error.wipe_out
			last_error.append_string_general (a_message)
			if last_error.is_empty then
				last_error.append_string_general ("The file could not be decoded")
			end
		ensure
			error_recorded: has_error and not is_loaded and not last_error.is_empty
		end

	file_name_of (a_path: STRING_32): STRING_32
			-- The part of `a_path' after the last slash or backslash.
		local
			i, l_start: INTEGER
		do
			l_start := 1
			from i := 1 until i > a_path.count loop
				if a_path.item (i) = '/' or a_path.item (i) = '%/92/' then
					l_start := i + 1
				end
				i := i + 1
			end
			Result := a_path.substring (l_start, a_path.count)
		end

invariant
	path_attached: path /= Void
	loaded_has_source: is_loaded = (internal_source /= Void)
	not_both: not (is_loaded and has_error)

end
