note
	description: "[
		What was found in a song, kept beside its drum stem (step 3g), so the song opens at once the
		second time: its beats and downbeats, its drum hits, and the hits as the user changed them by
		hand; and (step 4a) the passes played along with it. The stem is "<the song's SHA-256>.drums.wav"
		in the stems folder; these are text files of the same name ending ".beats.txt", ".hits.txt",
		".hand.txt" and ".history.txt" (a line "pass <seconds since 1970> <from> <to> <speed> <score>
		<good> <fair> <missed> <extra>"):

			simple_drums beats 1			simple_drums hits 1
			beat 0.52					hit 0.52 16 127
			downbeat 0.52				hit 0.77 8 40
			beat 1.02					(seconds, drum, strength)

		A downbeat line follows the beat it is. Times are written as decimal text, which can come back
		different in the last binary digit (a ten-quadrillionth of a second). A file is written under a .part name and renamed when
		whole. Files come from the disk, so `load_beats' and `load_hits' check every line at run time in
		every build, and refuse the whole file for one bad line (a heading they do not know, a number
		that is not one, times that go backward, a drum or a strength out of range, a downbeat that is
		no beat) or for a size over Maximum_bytes; what is refused is found again from the song.
	]"
	author: "Larry Rix"

class
	DRUMS_ANALYSIS_CACHE

create
	make

feature {NONE} -- Initialization

	make
			-- Nothing loaded.
		do
			create last_beats.make (0)
			create last_downbeats.make (0)
			create last_hits.make (0)
			create last_passes.make (0)
		ensure
			nothing: not is_loaded
		end

feature -- Access

	last_beats: ARRAYED_LIST [REAL_64]
			-- The beats the last `load_beats' read; empty when it read none.

	last_downbeats: ARRAYED_LIST [REAL_64]
			-- Their downbeats.

	last_hits: DRUMS_HIT_LIST
			-- The hits the last `load_hits' or `load_hand_hits' read; empty when it read none.

	last_passes: ARRAYED_LIST [DRUMS_PASS_RECORD]
			-- The passes the last `load_history' read, oldest first; empty when it read none.

	is_loaded: BOOLEAN
			-- Did the last load read a whole, valid file with something in it?

	beats_path (a_stem: PATH): PATH
			-- Where the beats of the song whose stem is `a_stem' are kept.
		do
			Result := sibling (a_stem, Beats_extension)
		end

	hits_path (a_stem: PATH): PATH
			-- Where its hits are kept.
		do
			Result := sibling (a_stem, Hits_extension)
		end

	hand_path (a_stem: PATH): PATH
			-- Where its hits as changed by hand are kept.
		do
			Result := sibling (a_stem, Hand_extension)
		end

	history_path (a_stem: PATH): PATH
			-- Where the passes played along with it are kept.
		do
			Result := sibling (a_stem, History_extension)
		end

feature -- Status report

	has_hand_hits (a_stem: PATH): BOOLEAN
			-- Is there a file of hits changed by hand for the song whose stem is `a_stem'?
		do
			Result := (create {RAW_FILE}.make_with_path (hand_path (a_stem))).exists
		end

feature -- Reading

	load_beats (a_stem: PATH)
			-- Read the kept beats of the song whose stem is `a_stem' into `last_beats' and `last_downbeats'.
		local
			l_lines: detachable LIST [STRING_8]
			l_parts: LIST [STRING_8]
			l_ok: BOOLEAN
			l_time: REAL_64
			i: INTEGER
		do
			create last_beats.make (256)
			create last_downbeats.make (64)
			is_loaded := False
			l_lines := lines_of (beats_path (a_stem), Beats_heading)
			if attached l_lines as al_lines then
				l_ok := True
				from i := 2 until i > al_lines.count or not l_ok loop
					if not al_lines [i].is_empty then
						l_parts := al_lines [i].split (' ')
						if l_parts.count = 2 and then is_time (l_parts [2]) then
							l_time := l_parts [2].to_real_64
							if l_parts [1].same_string ("beat") then
								l_ok := last_beats.is_empty or else l_time > last_beats.last
								if l_ok then
									last_beats.extend (l_time)
								end
							elseif l_parts [1].same_string ("downbeat") then
								l_ok := not last_beats.is_empty and then last_beats.last = l_time
									and then (last_downbeats.is_empty or else l_time > last_downbeats.last)
								if l_ok then
									last_downbeats.extend (l_time)
								end
							else
								l_ok := False
							end
						else
							l_ok := False
						end
					end
					i := i + 1
				end
				is_loaded := l_ok and not last_beats.is_empty
			end
			if not is_loaded then
				create last_beats.make (0)
				create last_downbeats.make (0)
			end
		ensure
			loaded_has_beats: is_loaded = not last_beats.is_empty
			downbeats_are_beats: last_downbeats.count <= last_beats.count
		end

	load_hits (a_stem: PATH)
			-- Read the kept hits of the song whose stem is `a_stem' into `last_hits'.
		do
			read_hits (hits_path (a_stem))
		ensure
			loaded_has_hits: is_loaded = (last_hits.count > 0)
		end

	load_hand_hits (a_stem: PATH)
			-- Read its hits as changed by hand into `last_hits'.
		do
			read_hits (hand_path (a_stem))
		ensure
			loaded_has_hits: is_loaded = (last_hits.count > 0)
		end

	load_history (a_stem: PATH)
			-- Read the passes played along with the song whose stem is `a_stem' into `last_passes'.
		local
			l_parts: LIST [STRING_8]
			l_ok: BOOLEAN
			i, j: INTEGER
			l_counts: ARRAY [INTEGER]
		do
			create last_passes.make (64)
			is_loaded := False
			if attached lines_of (history_path (a_stem), History_heading) as al_lines then
				l_ok := True
				create l_counts.make_filled (0, 1, 6)
				from i := 2 until i > al_lines.count or not l_ok loop
					if not al_lines [i].is_empty then
						l_parts := al_lines [i].split (' ')
						l_ok := l_parts.count = 10 and then l_parts [1].same_string ("pass")
							and then (l_parts [2].count <= 18 and l_parts [2].is_integer_64)
							and then is_time (l_parts [3]) and then is_time (l_parts [4])
						from j := 5 until j > 10 or not l_ok loop
							l_ok := l_parts [j].count <= 7 and l_parts [j].is_integer
							if l_ok then
								l_counts [j - 4] := l_parts [j].to_integer
							end
							j := j + 1
						end
						l_ok := l_ok and then (create {DRUMS_PASS_RECORD}.make (0, 0.0, 1.0, 100, 0, 0, 0, 0, 0)).is_valid (l_parts [2].to_integer_64,
							l_parts [3].to_real_64, l_parts [4].to_real_64, l_counts [1], l_counts [2], l_counts [3], l_counts [4], l_counts [5], l_counts [6])
						if l_ok then
							last_passes.extend (create {DRUMS_PASS_RECORD}.make (l_parts [2].to_integer_64, l_parts [3].to_real_64, l_parts [4].to_real_64,
								l_counts [1], l_counts [2], l_counts [3], l_counts [4], l_counts [5], l_counts [6]))
						end
					end
					i := i + 1
				end
				is_loaded := l_ok and not last_passes.is_empty
			end
			if not is_loaded then
				create last_passes.make (0)
			end
		ensure
			loaded_has_passes: is_loaded = not last_passes.is_empty
		end

feature -- Writing

	save_beats (a_stem: PATH; a_beats, a_downbeats: ARRAYED_LIST [REAL_64])
			-- Keep the beats of the song whose stem is `a_stem' (each downbeat one of the beats).
		local
			l_text: STRING_8
			l_next: INTEGER
		do
			create l_text.make (a_beats.count * 24 + 32)
			l_text.append (Beats_heading)
			l_text.append_character ('%N')
			l_next := 1
			across a_beats as ic loop
				l_text.append ("beat " + ic.out + "%N")
				if l_next <= a_downbeats.count and then a_downbeats [l_next] = ic then
					l_text.append ("downbeat " + ic.out + "%N")
					l_next := l_next + 1
				end
			end
			write (beats_path (a_stem), l_text)
		end

	save_hits (a_stem: PATH; a_hits: DRUMS_HIT_LIST)
			-- Keep the hits of the song whose stem is `a_stem'.
		do
			write (hits_path (a_stem), hits_text (a_hits))
		end

	save_hand_hits (a_stem: PATH; a_hits: DRUMS_HIT_LIST)
			-- Keep its hits as changed by hand.
		do
			write (hand_path (a_stem), hits_text (a_hits))
		end

	add_pass (a_stem: PATH; a_pass: DRUMS_PASS_RECORD)
			-- Keep `a_pass' after the passes already kept for the song whose stem is `a_stem' (the whole
			-- file is written again, so a failure leaves the old one whole).
		local
			l_text: STRING_8
		do
			load_history (a_stem)
			last_passes.extend (a_pass)
			create l_text.make (last_passes.count * 64 + 32)
			l_text.append (History_heading)
			l_text.append_character ('%N')
			across last_passes as ic loop
				l_text.append ("pass " + ic.when_played.out + " " + ic.from_seconds.out + " " + ic.to_seconds.out + " "
					+ ic.speed_percent.out + " " + ic.score_percent.out + " " + ic.good_count.out + " " + ic.fair_count.out + " "
					+ ic.missed_count.out + " " + ic.extra_count.out + "%N")
			end
			write (history_path (a_stem), l_text)
		end

	remove_hand_hits (a_stem: PATH)
			-- Forget its hits as changed by hand.
		local
			l_file: RAW_FILE
		do
			create l_file.make_with_path (hand_path (a_stem))
			if l_file.exists then
				l_file.delete
			end
		ensure
			gone: not has_hand_hits (a_stem)
		end

feature -- Constants

	Beats_heading: STRING_8 = "simple_drums beats 1"
	Hits_heading: STRING_8 = "simple_drums hits 1"
	History_heading: STRING_8 = "simple_drums history 1"
			-- The first line of each kind of file.

	Beats_extension: STRING_8 = ".beats.txt"
	Hits_extension: STRING_8 = ".hits.txt"
	Hand_extension: STRING_8 = ".hand.txt"
	History_extension: STRING_8 = ".history.txt"
			-- After the song's SHA-256 in each file's name.

	Stem_extension: STRING_8 = ".drums.wav"
			-- After it in the stem's name.

	Maximum_bytes: INTEGER = 16_000_000
			-- A file larger than this is not read.

	Maximum_seconds: REAL_64 = 86_400.0
			-- A time later than this is not one.

feature {NONE} -- Implementation

	sibling (a_stem: PATH; a_extension: STRING_8): PATH
			-- The file beside `a_stem' with its name's Stem_extension replaced by `a_extension'.
		local
			l_name: STRING_32
		do
			l_name := a_stem.name.twin
			if l_name.ends_with (Stem_extension) then
				l_name.remove_tail (Stem_extension.count)
			end
			l_name.append_string_general (a_extension)
			create Result.make_from_string (l_name)
		end

	is_time (a_text: STRING_8): BOOLEAN
			-- Is `a_text' a time in seconds: a plain number from 0 to Maximum_seconds?
		do
			if a_text.count <= 32 and then a_text.is_real_64 then
				Result := a_text.to_real_64 >= 0.0 and a_text.to_real_64 <= Maximum_seconds
			end
		end

	lines_of (a_path: PATH; a_heading: STRING_8): detachable LIST [STRING_8]
			-- The lines of the file at `a_path' when it is there, not too large and begins with `a_heading'.
		local
			l_file: RAW_FILE
			l_text: STRING_8
			l_retried: BOOLEAN
		do
			if not l_retried then
				create l_file.make_with_path (a_path)
				if l_file.exists and then l_file.is_readable and then l_file.count > 0 and then l_file.count <= Maximum_bytes then
					l_file.open_read
					l_file.read_stream (l_file.count)
					l_text := l_file.last_string.twin
					l_file.close
					l_text.prune_all ('%R')
					Result := l_text.split ('%N')
					if Result.is_empty or else not Result.first.same_string (a_heading) then
						Result := Void
					end
				end
			end
		rescue
			l_retried := True
			Result := Void
			retry
		end

	read_hits (a_path: PATH)
			-- Read the hits in the file at `a_path' into `last_hits'.
		local
			l_parts: LIST [STRING_8]
			l_ok: BOOLEAN
			i: INTEGER
		do
			create last_hits.make (256)
			is_loaded := False
			if attached lines_of (a_path, Hits_heading) as al_lines then
				l_ok := True
				from i := 2 until i > al_lines.count or not l_ok loop
					if not al_lines [i].is_empty then
						l_parts := al_lines [i].split (' ')
						l_ok := l_parts.count = 4 and then l_parts [1].same_string ("hit") and then is_time (l_parts [2])
							and then (l_parts [3].count <= 3 and l_parts [3].is_integer) and then (l_parts [4].count <= 3 and l_parts [4].is_integer)
							and then last_hits.is_valid_hit (l_parts [2].to_real_64, l_parts [3].to_integer, l_parts [4].to_integer)
						if l_ok then
							last_hits.extend (l_parts [2].to_real_64, l_parts [3].to_integer, l_parts [4].to_integer)
						end
					end
					i := i + 1
				end
				is_loaded := l_ok and last_hits.count > 0
			end
			if not is_loaded then
				create last_hits.make (0)
			end
		ensure
			loaded_has_hits: is_loaded = (last_hits.count > 0)
		end

	hits_text (a_hits: DRUMS_HIT_LIST): STRING_8
			-- `a_hits' as a hits file.
		local
			i: INTEGER
		do
			create Result.make (a_hits.count * 28 + 32)
			Result.append (Hits_heading)
			Result.append_character ('%N')
			from i := 1 until i > a_hits.count loop
				Result.append ("hit " + a_hits.seconds [i].out + " " + a_hits.voices [i].out + " " + a_hits.velocities [i].out + "%N")
				i := i + 1
			end
		end

	write (a_path: PATH; a_text: STRING_8)
			-- Write `a_text' to `a_path', under a .part name first; a failure leaves no file (the song is
			-- looked at again next time).
		local
			l_part: PATH
			l_file, l_old: RAW_FILE
			l_retried: BOOLEAN
		do
			if not l_retried then
				create l_part.make_from_string (a_path.name + {STRING_32} ".part")
				create l_file.make_with_path (l_part)
				l_file.open_write
				l_file.put_string (a_text)
				l_file.close
				create l_old.make_with_path (a_path)
				if l_old.exists then
					l_old.delete
				end
				l_file.rename_path (a_path)
			end
		rescue
			l_retried := True
			retry
		end

invariant
	lists_attached: last_beats /= Void and last_downbeats /= Void and last_hits /= Void and last_passes /= Void

end
