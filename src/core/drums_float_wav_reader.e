note
	description: "[
		A 32-bit float WAV read a piece at a time with plain file reads, straight into the caller's memory:
		how the audio worker reads a drum stem (step 3c). The platform decoders (Media Foundation on
		Windows, dr_wav on Linux) stalled for 20 to 55 milliseconds at fixed places in a stem, which a
		worker filling a 100-millisecond output cannot afford; a plain read of a piece from the file takes
		well under a millisecond, the same on every platform.

		The file comes from the disk, so `open' checks its header at run time in every build: RIFF and
		WAVE, a fmt chunk of format 3 (or WAVE_FORMAT_EXTENSIBLE with the float subtype) and 32 bits, 1 to
		Maximum_channels channels, a rate from 1 to Maximum_rate, and a data chunk the file really holds.
		Chunks it does not know (fact, LIST...) are stepped over.
	]"
	author: "Larry Rix"

class
	DRUMS_FLOAT_WAV_READER

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to `open'.
		do
			create last_error.make_empty
			create header.make (Header_bytes)
		ensure
			closed: not is_open
		end

feature -- Access

	sample_rate: INTEGER
			-- Frames a second of the open file.

	channels: INTEGER
			-- Samples a frame.

	frames: INTEGER
			-- Frames in the data chunk.

	position: INTEGER
			-- Frames read so far.

	last_error: STRING_32
			-- Why the last `open' or `read' failed; empty when it worked.

feature -- Status report

	is_open: BOOLEAN
			-- Is a file open for reading?
		do
			Result := attached file as al_file and then al_file.is_open_read
		end

	has_error: BOOLEAN
			-- Did the last `open' or `read' fail?
		do
			Result := not last_error.is_empty
		end

	frame_bytes: INTEGER
			-- Bytes a frame.
		do
			Result := channels * 4
		end

feature -- Basic operations

	open (a_path: PATH)
			-- Open the float WAV at `a_path' and check its header; on any failure the file stays closed and
			-- `last_error' says why.
		require
			closed: not is_open
		local
			l_file: RAW_FILE
			l_size, l_at, l_chunk: INTEGER_64
			l_format, l_bits, l_data_at: INTEGER
			l_have_format, l_have_data, l_stop: BOOLEAN
		do
			last_error.wipe_out
			sample_rate := 0
			channels := 0
			frames := 0
			position := 0
			create l_file.make_with_path (a_path)
			if not l_file.exists or else not l_file.is_readable then
				last_error := {STRING_32} "The file cannot be read: " + a_path.name
			else
				l_file.open_read
				l_size := l_file.count
				if l_size < 12 or not read_header (l_file, 0, 12) or not tag_is (0, "RIFF") or not tag_is (8, "WAVE") then
					last_error := {STRING_32} "Not a WAV file"
				else
					from
						l_at := 12
					until
						l_stop or l_have_data or l_at + 8 > l_size
					loop
						if read_header (l_file, l_at.to_integer_32, 8) then
							l_chunk := header.read_natural_32_le (4).to_integer_64
							if tag_is (0, "fmt ") then
								if l_chunk < 16 or l_at + 8 + l_chunk > l_size or not read_header (l_file, (l_at + 8).to_integer_32, l_chunk.min (Header_bytes).to_integer_32) then
									l_stop := True
								else
									l_format := header.read_natural_16_le (0).to_integer_32
									channels := header.read_natural_16_le (2).to_integer_32
									sample_rate := header.read_natural_32_le (4).to_integer_32
									l_bits := header.read_natural_16_le (14).to_integer_32
									if l_format = Format_extensible and l_chunk >= 40 then
										l_format := header.read_natural_16_le (24).to_integer_32
									end
									l_have_format := True
								end
							elseif tag_is (0, "data") then
								l_data_at := (l_at + 8).to_integer_32
								if l_data_at + l_chunk > l_size then
									last_error := {STRING_32} "The file is shorter than its data says"
									l_stop := True
								else
									l_have_data := True
								end
							end
							l_at := l_at + 8 + l_chunk + (l_chunk \\ 2)
						else
							l_stop := True
						end
					end
					if not last_error.is_empty then
						-- already told
					elseif not l_have_format or not l_have_data then
						last_error := {STRING_32} "The WAV file has no format or no data"
					elseif l_format /= Format_float or l_bits /= 32 then
						last_error := {STRING_32} "Not a 32-bit float WAV"
					elseif channels < 1 or channels > Maximum_channels then
						last_error := {STRING_32} "A WAV with " + channels.out + {STRING_32} " channels"
					elseif sample_rate < 1 or sample_rate > Maximum_rate then
						last_error := {STRING_32} "A WAV at " + sample_rate.out + {STRING_32} " frames a second"
					else
						frames := ((l_size - l_data_at).min (header_data_size (l_file, l_data_at)) // frame_bytes).to_integer_32
						l_file.go (l_data_at)
						file := l_file
					end
				end
				if not last_error.is_empty then
					l_file.close
					channels := 0
					sample_rate := 0
					frames := 0
				end
			end
		ensure
			open_or_explained: is_open xor has_error
			header_checked: is_open implies (channels >= 1 and channels <= Maximum_channels and sample_rate >= 1 and sample_rate <= Maximum_rate)
			at_start: position = 0
		end

	read (a_target: MANAGED_POINTER; a_offset, a_frames: INTEGER): INTEGER
			-- Read up to `a_frames' frames (interleaved REAL_32) into `a_target' from byte `a_offset'; the frames read.
			-- Fewer than asked only at the end of the data; a failed read sets `last_error'.
		require
			open: is_open
			frames_not_negative: a_frames >= 0
			offset_not_negative: a_offset >= 0
			fits: a_offset + a_frames * frame_bytes <= a_target.count
		local
			l_bytes: INTEGER
		do
			last_error.wipe_out
			l_bytes := a_frames.min (frames - position) * frame_bytes
			if l_bytes > 0 and then attached file as al_file then
				al_file.read_to_managed_pointer (a_target, a_offset, l_bytes)
				Result := al_file.bytes_read // frame_bytes
				if al_file.bytes_read < l_bytes then
					last_error := {STRING_32} "The WAV file could not be read to the end"
				end
				position := position + Result
			end
		ensure
			not_more: Result <= a_frames
			advanced: position = old position + Result
		end

	close
			-- Close the file.
		do
			if attached file as al_file and then not al_file.is_closed then
				al_file.close
			end
			file := Void
		ensure
			closed: not is_open
		end

feature -- Constants

	Maximum_channels: INTEGER = 8
			-- The most channels a file may have.

	Maximum_rate: INTEGER = 384_000
			-- The highest rate a file may have.

	Format_float: INTEGER = 3
			-- WAVE_FORMAT_IEEE_FLOAT.

	Format_extensible: INTEGER = 0xFFFE
			-- WAVE_FORMAT_EXTENSIBLE, whose subtype says the format.

feature {NONE} -- Implementation

	file: detachable RAW_FILE
			-- The open file.

	header: MANAGED_POINTER
			-- Room for the bytes of a chunk's header or of the fmt chunk.

	Header_bytes: INTEGER = 64
			-- Bytes `header' holds.

	read_header (a_file: RAW_FILE; a_at, a_count: INTEGER): BOOLEAN
			-- Read `a_count' bytes from byte `a_at' of `a_file' into `header'; did they all come?
		require
			count_fits: a_count >= 0 and a_count <= Header_bytes
			at_not_negative: a_at >= 0
		do
			a_file.go (a_at)
			a_file.read_to_managed_pointer (header, 0, a_count)
			Result := a_file.bytes_read = a_count
		end

	header_data_size (a_file: RAW_FILE; a_data_at: INTEGER): INTEGER_64
			-- The data chunk's own size, read again from its header (just before `a_data_at').
		require
			after_a_header: a_data_at >= 8
		do
			if read_header (a_file, a_data_at - 8, 8) then
				Result := header.read_natural_32_le (4).to_integer_64
			end
		end

	tag_is (a_at: INTEGER; a_tag: STRING_8): BOOLEAN
			-- Do the four bytes of `header' from `a_at' spell `a_tag'?
		require
			four: a_tag.count = 4
			inside: a_at >= 0 and a_at + 4 <= Header_bytes
		local
			i: INTEGER
		do
			Result := True
			from i := 1 until i > 4 or not Result loop
				Result := header.read_natural_8 (a_at + i - 1) = a_tag.item (i).code.to_natural_8
				i := i + 1
			end
		end

invariant
	error_attached: last_error /= Void
	header_room: header.count = Header_bytes
	position_inside: position >= 0 and position <= frames
	frames_not_negative: frames >= 0

end
