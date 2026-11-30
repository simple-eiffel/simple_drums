note
	description: "[
		What the recorded kit plays for a score (step 2e): each hit's time in seconds, drum and
		velocity, in time order, the song's length, and the kit's folder. The window writes it to a
		file and hands the file to the audio worker, which mixes it live at the practice speed
		(DRUM_SAMPLER). As text, in UTF-8:

			simple_drums performance 1
			kit <folder>
			duration <seconds>
			hit <seconds> <velocity> <DRUM_VOICE name>
	]"
	author: "Larry Rix"

class
	DRUM_PERFORMANCE

inherit
	DRUM_VOICE

create
	make_from_score,
	make_from_text,
	make_from_file

feature {NONE} -- Initialization

	make_from_score (a_score: DRUM_SCORE; a_kit_folder: READABLE_STRING_GENERAL)
			-- The hits of `a_score', played on the kit in `a_kit_folder'.
		local
			i: INTEGER
		do
			make_empty
			kit_folder := a_kit_folder.to_string_32
			duration := a_score.duration
			from i := 1 until i > a_score.hit_count loop
				extend (a_score.hit (i).seconds, a_score.hit (i).voice, a_score.hit (i).velocity)
				i := i + 1
			end
		ensure
			every_hit: hit_count = a_score.hit_count
			same_length: duration = a_score.duration
			no_error: not has_error
		end

	make_from_text (a_text: READABLE_STRING_8)
			-- Read `a_text' as written by `text'; `has_error' tells whether it worked.
		local
			l_lines, l_words: LIST [STRING_8]
			l_line, l_name: STRING_8
			l_number, l_voice, l_space: INTEGER
		do
			make_empty
			l_lines := a_text.to_string_8.split ('%N')
			across l_lines as ic until has_error loop
				l_line := ic.twin
				l_line.prune_all ('%R')
				l_line.adjust
				l_number := l_number + 1
				if l_number = 1 then
					if not l_line.same_string (Heading) then
						fail ("Not a simple_drums performance (the first line is not %"" + Heading + "%")")
					end
				elseif l_line.is_empty then
						-- Nothing.
				elseif l_line.starts_with ("kit ") then
					kit_folder := {UTF_CONVERTER}.utf_8_string_8_to_string_32 (l_line.substring (5, l_line.count))
				elseif l_line.starts_with ("duration ") then
					if l_line.substring (10, l_line.count).is_double then
						duration := l_line.substring (10, l_line.count).to_double.max (0.0)
					else
						fail ("Line " + l_number.out + ": the duration is not a number")
					end
				elseif l_line.starts_with ("hit ") then
					l_words := l_line.split (' ')
					if l_words.count >= 4 and then l_words [2].is_double and then l_words [3].is_integer then
						l_space := l_line.index_of (' ', 5)
						l_space := l_line.index_of (' ', l_space + 1)
						l_name := l_line.substring (l_space + 1, l_line.count)
						l_voice := voice_named (l_name)
						if l_voice = 0 then
							fail ("Line " + l_number.out + ": no drum called " + l_name)
						elseif l_words [2].to_double < 0.0 or (hit_count > 0 and then l_words [2].to_double < seconds (hit_count)) then
							fail ("Line " + l_number.out + ": hits must be in time order, from 0 seconds")
						elseif l_words [3].to_integer < 1 or l_words [3].to_integer > 127 then
							fail ("Line " + l_number.out + ": the velocity is not 1 to 127")
						else
							extend (l_words [2].to_double, l_voice, l_words [3].to_integer)
						end
					else
						fail ("Line " + l_number.out + ": a hit needs seconds, a velocity and a drum")
					end
				else
					fail ("Line " + l_number.out + ": not understood: " + l_line)
				end
			end
			if not has_error and l_number = 0 then
				fail ("The performance is empty")
			end
		ensure
			message_when_failed: has_error implies not last_error.is_empty
		end

	make_from_file (a_path: READABLE_STRING_GENERAL)
			-- Read the performance file at `a_path'.
		local
			l_file: PLAIN_TEXT_FILE
			l_text: STRING_8
		do
			make_empty
			create l_file.make_with_name (a_path)
			if not l_file.exists or else not l_file.is_readable then
				fail ({STRING_32} "Cannot read " + a_path.to_string_32)
			else
				create l_text.make (l_file.count + 1)
				l_file.open_read
				from until l_file.end_of_file loop
					l_file.read_stream (65536)
					l_text.append (l_file.last_string)
				end
				l_file.close
				make_from_text (l_text)
			end
		ensure
			message_when_failed: has_error implies not last_error.is_empty
		end

	make_empty
			-- No hits, no kit, no error.
		do
			create kit_folder.make_empty
			create last_error.make_empty
			create hits.make (256)
			duration := 0.0
		end

feature -- Access

	kit_folder: STRING_32
			-- The folder of the kit to play it on.

	duration: REAL_64
			-- The song's length in seconds (to the end of its last bar).

	hit_count: INTEGER
			-- Hits.
		do
			Result := hits.count
		end

	seconds (i: INTEGER): REAL_64
			-- When hit `i' sounds.
		require
			valid_index: i >= 1 and i <= hit_count
		do
			Result := hits [i].seconds
		end

	voice (i: INTEGER): INTEGER
			-- The drum hit `i' strikes.
		require
			valid_index: i >= 1 and i <= hit_count
		do
			Result := hits [i].voice
		ensure
			valid: is_valid (Result)
		end

	velocity (i: INTEGER): INTEGER
			-- How hard.
		require
			valid_index: i >= 1 and i <= hit_count
		do
			Result := hits [i].velocity
		ensure
			in_range: Result >= 1 and Result <= 127
		end

	has_error: BOOLEAN
			-- Did reading fail?
		do
			Result := not last_error.is_empty
		end

	last_error: STRING_32
			-- Why reading failed; empty when it did not.

	text: STRING_8
			-- As a file holds it.
		local
			i: INTEGER
		do
			create Result.make (64 + 32 * hit_count)
			Result.append (Heading + "%N")
			Result.append ("kit " + {UTF_CONVERTER}.string_32_to_utf_8_string_8 (kit_folder) + "%N")
			Result.append ("duration " + duration.out + "%N")
			from i := 1 until i > hit_count loop
				Result.append ("hit " + seconds (i).out + " " + velocity (i).out + " " + voice_name (voice (i)) + "%N")
				i := i + 1
			end
		end

feature -- Output

	save (a_path: READABLE_STRING_GENERAL)
			-- Write `text' to `a_path'; `last_error' says why it could not.
		local
			l_file: PLAIN_TEXT_FILE
			l_failed: BOOLEAN
		do
			if l_failed then
				fail ({STRING_32} "Cannot write " + a_path.to_string_32)
			else
				last_error.wipe_out
				create l_file.make_with_name (a_path)
				l_file.open_write
				l_file.put_string (text)
				l_file.close
			end
		rescue
			l_failed := True
			retry
		end

feature {NONE} -- Implementation

	hits: ARRAYED_LIST [TUPLE [seconds: REAL_64; voice, velocity: INTEGER]]
			-- The hits in time order.

	extend (a_seconds: REAL_64; a_voice, a_velocity: INTEGER)
			-- Add a hit at the end.
		require
			valid_voice: is_valid (a_voice)
			valid_velocity: a_velocity >= 1 and a_velocity <= 127
			in_time_order: hit_count > 0 implies a_seconds >= seconds (hit_count)
		do
			hits.extend ([a_seconds, a_voice, a_velocity])
		ensure
			one_more: hit_count = old hit_count + 1
		end

	fail (a_why: READABLE_STRING_GENERAL)
			-- Record why reading failed.
		do
			last_error := a_why.to_string_32
			if last_error.is_empty then
				last_error := "The performance could not be read"
			end
		ensure
			failed: has_error
		end

	Heading: STRING_8 = "simple_drums performance 1"
			-- The first line of a performance file.

invariant
	duration_not_negative: duration >= 0.0

end
