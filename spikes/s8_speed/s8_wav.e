note
	description: "[
		Spike S8 WAV writer: 32-bit IEEE float PCM (format tag 3), the layout of
		simple_stretch's test helper STRETCH_WAV. The folder must exist.
	]"
	author: "Larry Rix"

class
	S8_WAV

feature -- Writing

	write (a_source: STRETCH_SOURCE; a_path: READABLE_STRING_GENERAL)
			-- Write `a_source' as a float WAV file at `a_path'.
		require
			path_given: not a_path.is_empty
		local
			l_file: RAW_FILE
			l_header: MANAGED_POINTER
			l_data_bytes: INTEGER
		do
			last_ok := False
			l_data_bytes := a_source.frames * a_source.channels * 4
			create l_header.make (Header_bytes)
			put_text (l_header, "RIFF", 0)
			l_header.put_integer_32_le (Header_bytes - 8 + l_data_bytes, 4)
			put_text (l_header, "WAVE", 8)
			put_text (l_header, "fmt ", 12)
			l_header.put_integer_32_le (18, 16)
			l_header.put_natural_16_le (3, 20)
			l_header.put_natural_16_le (a_source.channels.to_natural_16, 22)
			l_header.put_integer_32_le (a_source.sample_rate, 24)
			l_header.put_integer_32_le (a_source.sample_rate * a_source.channels * 4, 28)
			l_header.put_natural_16_le ((a_source.channels * 4).to_natural_16, 32)
			l_header.put_natural_16_le (32, 34)
			l_header.put_natural_16_le (0, 36)
			put_text (l_header, "fact", 38)
			l_header.put_integer_32_le (4, 42)
			l_header.put_integer_32_le (a_source.frames, 46)
			put_text (l_header, "data", 50)
			l_header.put_integer_32_le (l_data_bytes, 54)
			create l_file.make_with_name (a_path)
			l_file.create_read_write
			l_file.put_managed_pointer (l_header, 0, Header_bytes)
			l_file.put_managed_pointer (a_source.data, 0, l_data_bytes)
			l_file.close
			last_ok := True
		rescue
			last_ok := False
		end

	last_ok: BOOLEAN
			-- Did the last `write' succeed?

feature {NONE} -- Implementation

	Header_bytes: INTEGER = 58
			-- RIFF header, fmt chunk (18), fact chunk, data chunk header.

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

end
