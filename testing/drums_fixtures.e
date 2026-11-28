note
	description: "[
		Test songs, made here and written to a temporary folder that `remove' deletes: a groove of
		kick, snare and hi-hat at 100 beats per minute (four bars, repeated) under a quiet 440 hertz
		tone, as float32 frames; writers for 16-bit and float WAV files.
	]"
	author: "Larry Rix"

class
	DRUMS_FIXTURES

create
	make

feature {NONE} -- Initialization

	make (a_folder: READABLE_STRING_GENERAL)
			-- Fixtures under the folder `a_folder' (made now, removed by `remove').
		require
			folder_given: not a_folder.is_empty
		local
			l_directory: DIRECTORY
		do
			folder := a_folder.to_string_8
			create l_directory.make_with_name (folder)
			if not l_directory.exists then
				l_directory.create_dir
			end
			seed := 12345
		ensure
			folder_set: folder.same_string (a_folder.to_string_8)
		end

feature -- Access

	folder: STRING
			-- Where the files go.

	beats_per_minute: INTEGER = 100
			-- The groove's tempo.

	path_of (a_name: READABLE_STRING_GENERAL): STRING
			-- The path of the file `a_name' in the folder.
		do
			Result := folder + "/" + a_name.to_string_8
		end

feature -- Songs

	groove (a_rate, a_channels, a_frames: INTEGER): AUDIO_FLOAT_BUFFER
			-- `a_frames' frames of the groove: 9.6 seconds (four bars) repeated, a quiet 440 hertz tone under it all.
			-- Stereo has the right channel at 0.8 of the left.
		require
			rate_valid: a_rate >= 8000
			channels_valid: a_channels >= 1 and a_channels <= 2
			frames_positive: a_frames > 0
		local
			l_tile: MANAGED_POINTER
			l_tile_frames, l_done, l_chunk, i, c: INTEGER
			l_value: REAL_32
		do
			l_tile_frames := (a_rate * 96 // 10)
			l_tile := tile (a_rate, l_tile_frames)
			create Result.make (a_frames, a_channels, a_rate)
			from
				l_done := 0
			until
				l_done >= a_frames
			loop
				l_chunk := (a_frames - l_done).min (l_tile_frames)
				from i := 0 until i >= l_chunk loop
					l_value := l_tile.read_real_32 (i * 4)
					from c := 0 until c >= a_channels loop
						if c = 0 then
							Result.data.put_real_32 (l_value, ((l_done + i) * a_channels + c) * 4)
						else
							Result.data.put_real_32 (l_value * 0.8, ((l_done + i) * a_channels + c) * 4)
						end
						c := c + 1
					end
					i := i + 1
				end
				l_done := l_done + l_chunk
			end
		ensure
			sized: Result.frame_count = a_frames and Result.channels = a_channels and Result.sample_rate = a_rate
		end

	silence (a_rate, a_channels, a_frames: INTEGER): AUDIO_FLOAT_BUFFER
			-- Digital silence.
		require
			frames_positive: a_frames > 0
		do
			create Result.make (a_frames, a_channels, a_rate)
		end

feature -- Files

	write_float (a_buffer: AUDIO_FLOAT_BUFFER; a_name: READABLE_STRING_GENERAL): STRING
			-- Write `a_buffer' as a float WAV file; the path.
		do
			Result := path_of (a_name)
			a_buffer.save_to_wav (Result)
		ensure
			saved: a_buffer.is_saved
		end

	write_pcm16 (a_buffer: AUDIO_FLOAT_BUFFER; a_name: READABLE_STRING_GENERAL): STRING
			-- Write `a_buffer' as a 16-bit WAV file, each sample rounded to the nearest step of 1/32768 (this writer
			-- exists because AUDIO_BUFFER's quantizer truncates and scales by 32767, which is up to 1.76 steps off);
			-- the path.
		require
			stereo_at_most: a_buffer.channels <= 2
		local
			l_header, l_data: MANAGED_POINTER
			l_file: RAW_FILE
			l_bytes, i, l_value: INTEGER
			l_x: REAL_64
		do
			Result := path_of (a_name)
			l_bytes := a_buffer.sample_count * 2
			create l_header.make (44)
			put_text (l_header, "RIFF", 0)
			l_header.put_integer_32_le (36 + l_bytes, 4)
			put_text (l_header, "WAVE", 8)
			put_text (l_header, "fmt ", 12)
			l_header.put_integer_32_le (16, 16)
			l_header.put_natural_16_le (1, 20)
			l_header.put_natural_16_le (a_buffer.channels.to_natural_16, 22)
			l_header.put_integer_32_le (a_buffer.sample_rate, 24)
			l_header.put_integer_32_le (a_buffer.sample_rate * a_buffer.channels * 2, 28)
			l_header.put_natural_16_le ((a_buffer.channels * 2).to_natural_16, 32)
			l_header.put_natural_16_le (16, 34)
			put_text (l_header, "data", 36)
			l_header.put_integer_32_le (l_bytes, 40)
			create l_data.make (l_bytes.max (2))
			from i := 0 until i >= a_buffer.sample_count loop
				l_x := a_buffer.data.read_real_32 (i * 4) * 32768.0
				l_value := (l_x + 0.5).floor.max (-32768).min (32767)
				l_data.put_integer_16_le (l_value.to_integer_16, i * 2)
				i := i + 1
			end
			create l_file.make_create_read_write (Result)
			l_file.put_managed_pointer (l_header, 0, 44)
			l_file.put_managed_pointer (l_data, 0, l_bytes)
			l_file.close
		end

	write_text (a_name, a_text: READABLE_STRING_GENERAL): STRING
			-- Write a plain text file (not audio); the path.
		local
			l_file: PLAIN_TEXT_FILE
		do
			Result := path_of (a_name)
			create l_file.make_create_read_write (Result)
			l_file.put_string (a_text.to_string_8)
			l_file.close
		end

	remove
			-- Delete the folder and everything in it.
		local
			l_directory: DIRECTORY
		do
			create l_directory.make_with_name (folder)
			if l_directory.exists then
				l_directory.recursive_delete
			end
		end

feature {NONE} -- Implementation

	put_text (a_target: MANAGED_POINTER; a_text: STRING; a_at: INTEGER)
			-- Write the four characters of `a_text' at byte `a_at'.
		require
			four_characters: a_text.count = 4
			room: a_at >= 0 and a_at + 4 <= a_target.count
		local
			i: INTEGER
		do
			from i := 1 until i > 4 loop
				a_target.put_natural_8 (a_text.item (i).code.to_natural_8, a_at + i - 1)
				i := i + 1
			end
		end

	seed: NATURAL_64
			-- State of the noise.

	noise: REAL_64
			-- The next noise sample, in -1 .. 1.
		do
			seed := (seed * {NATURAL_64} 1103515245 + {NATURAL_64} 12345) \\ {NATURAL_64} 2147483648
			Result := seed.to_real_64 / 1073741824.0 - 1.0
		ensure
			in_range: Result >= -1.0 and Result <= 1.0
		end

	tile (a_rate, a_frames: INTEGER): MANAGED_POINTER
			-- Four bars of the groove as mono float32.
		local
			l_beat, l_bar, l_event, i, l_length, l_start: INTEGER
			l_beat_frames: REAL_64
			l_value: REAL_32
			l_t, l_phase: REAL_64
			l_math: DOUBLE_MATH
		do
			create l_math
			create Result.make (a_frames * 4)
			Result.item.memory_set (0, Result.count)
			l_beat_frames := a_rate * 60.0 / beats_per_minute
			from l_bar := 0 until l_bar >= 4 loop
				from l_beat := 0 until l_beat >= 4 loop
					-- kick on beats 1 and 3, snare on 2 and 4
					l_start := ((l_bar * 4 + l_beat) * l_beat_frames).floor
					l_length := (a_rate * 0.12).floor
					from i := 0 until i >= l_length or l_start + i >= a_frames loop
						l_t := i / a_rate
						if l_beat \\ 2 = 0 then
							l_phase := 2.0 * 3.14159265358979 * (50.0 * l_t + 600.0 * (1.0 - l_math.exp (-l_t * 40.0)) / 40.0 * 0.1)
							l_value := (0.7 * l_math.exp (-l_t * 30.0) * l_math.sine (l_phase)).truncated_to_real
						else
							l_value := (0.5 * l_math.exp (-l_t * 35.0) * noise).truncated_to_real
						end
						Result.put_real_32 (Result.read_real_32 ((l_start + i) * 4) + l_value, (l_start + i) * 4)
						i := i + 1
					end
					-- hi-hat on both eighths of the beat
					from l_event := 0 until l_event >= 2 loop
						l_start := ((l_bar * 4 + l_beat) * l_beat_frames + l_event * l_beat_frames / 2.0).floor
						l_length := (a_rate * 0.03).floor
						from i := 0 until i >= l_length or l_start + i >= a_frames loop
							l_t := i / a_rate
							l_value := (0.2 * l_math.exp (-l_t * 150.0) * noise).truncated_to_real
							Result.put_real_32 (Result.read_real_32 ((l_start + i) * 4) + l_value, (l_start + i) * 4)
							i := i + 1
						end
						l_event := l_event + 1
					end
					l_beat := l_beat + 1
				end
				l_bar := l_bar + 1
			end
			-- a quiet 440 hertz tone under every bar
			from i := 0 until i >= a_frames loop
				l_value := (0.03 * l_math.sine (2.0 * 3.14159265358979 * 440.0 * i / a_rate)).truncated_to_real
				Result.put_real_32 (Result.read_real_32 (i * 4) + l_value, i * 4)
				i := i + 1
			end
		end

end
