note
	description: "[
		Makes a DRUM_SCORE from a MIDI file. The hits are the notes on the drum channel (10,
		counted 9 from 0); a file with no notes there gives the notes of every channel (a drum
		part saved on another channel). Each key goes through a DRUM_KEY_MAP. Tempo changes
		become the score's time map. Bars run from tick 0 in the file's time signatures (4/4
		until the first one; a change takes effect at the next bar line) until every hit and
		the file's end are inside one.
	]"
	author: "Larry Rix"

class
	DRUM_MIDI_IMPORT

create
	make

feature {NONE} -- Initialization

	make
			-- An importer.
		do
			last_error := ""
		ensure
			nothing_yet: last_score = Void and not has_error
		end

feature -- Access

	last_score: detachable DRUM_SCORE
			-- The score the last import gave.

	last_error: STRING_32
			-- Why the last import failed, empty when it succeeded.

	last_map_name: STRING_8
			-- The key map the last import used.
		attribute
			Result := ""
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last import fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	import_file (a_path: READABLE_STRING_GENERAL; a_map: DRUM_KEY_MAP)
			-- Read the MIDI file at `a_path' and make its drum part through `a_map'.
		require
			path_not_empty: not a_path.is_empty
		do
			import_with (a_path, a_map)
		ensure
			one_outcome: has_error = (last_score = Void)
		end

	import_file_guessing_map (a_path: READABLE_STRING_GENERAL)
			-- Read the MIDI file at `a_path' and make its drum part through the map
			-- `map_for' picks.
		require
			path_not_empty: not a_path.is_empty
		do
			import_with (a_path, Void)
		ensure
			one_outcome: has_error = (last_score = Void)
		end

	map_for (a_file: MIDI_FILE): DRUM_KEY_MAP
			-- Roland V-Drums when a drum-channel note uses key 22 or 26 (its hi-hat edges); Alesis Nitro
			-- Max when one uses 21 or 23 (its foot splash and half-open hi-hat); none of them means
			-- anything in General MIDI. General MIDI otherwise.
		do
			if across a_file.notes as ic some ic.channel = {MIDI_PERCUSSION}.Drum_channel and (ic.key = 22 or ic.key = 26) end then
				create Result.make_roland_td
			elseif across a_file.notes as ic some ic.channel = {MIDI_PERCUSSION}.Drum_channel and (ic.key = 21 or ic.key = 23) end then
				create Result.make_alesis_nitro_max
			else
				create Result.make_general_midi
			end
		end

	score_of (a_file: MIDI_FILE; a_map: DRUM_KEY_MAP; a_title: READABLE_STRING_GENERAL): DRUM_SCORE
			-- The drum part of `a_file'.
		require
			metrical: not a_file.is_smpte
		local
			l_tempos: MIDI_TEMPO_MAP
			l_time: DRUM_TIME_MAP
			l_notes, l_chosen: ARRAYED_LIST [MIDI_NOTE]
			l_signatures: ARRAYED_LIST [MIDI_EVENT]
			l_numerator, l_denominator, l_next, i: INTEGER
			l_target: INTEGER_64
		do
			l_tempos := a_file.tempo_map
			create l_time.make (a_file.ticks_per_quarter, l_tempos.change_tempo (1) / 1.0e6)
			from i := 2 until i > l_tempos.change_count loop
				l_time.extend_tempo (l_tempos.change_tick (i), l_tempos.change_tempo (i) / 1.0e6)
				i := i + 1
			end
			create Result.make (a_title, l_time)
			l_notes := a_file.notes
			create l_chosen.make (l_notes.count)
			across l_notes as ic loop
				if ic.channel = {MIDI_PERCUSSION}.Drum_channel then
					l_chosen.extend (ic)
				end
			end
			if l_chosen.is_empty then
				l_chosen := l_notes
			end
				-- Bars to hold every hit and the end of the file.
			l_target := a_file.last_tick
			if not l_chosen.is_empty then
				l_target := l_target.max (l_chosen.last.start_tick + 1)
			end
			l_signatures := a_file.time_signatures
			l_numerator := 4
			l_denominator := 4
			l_next := 1
			from until Result.end_tick >= l_target and Result.bar_count > 0 loop
				from until l_next > l_signatures.count or else l_signatures [l_next].tick > Result.end_tick loop
					if is_usable (l_signatures [l_next], a_file.ticks_per_quarter) then
						l_numerator := l_signatures [l_next].numerator
						l_denominator := l_signatures [l_next].denominator
					end
					l_next := l_next + 1
				end
				Result.extend_bar (l_numerator, l_denominator)
			end
			across l_chosen as ic loop
				Result.extend_hit (create {DRUM_HIT}.make (ic.start_tick, l_time.seconds_at (ic.start_tick),
					a_map.voice (ic.key), ic.velocity, ic.key))
			end
		ensure
			every_chosen_note_a_hit: Result.hit_count > 0 or a_file.notes.is_empty
			bars_hold_the_file: Result.end_tick >= a_file.last_tick
		end

feature {NONE} -- Implementation

	import_with (a_path: READABLE_STRING_GENERAL; a_map: detachable DRUM_KEY_MAP)
			-- Read the MIDI file at `a_path' and make its drum part through `a_map', or the
			-- map `map_for' picks when there is none.
		local
			l_midi: SIMPLE_MIDI
			l_map: DRUM_KEY_MAP
		do
			last_score := Void
			create l_midi.make
			l_midi.read_file (a_path)
			if attached l_midi.last_file as al_file then
				if al_file.is_smpte then
					last_error := {STRING_32} "An SMPTE-timed MIDI file has no beats or bars: " + a_path.as_string_32
				else
					last_error := ""
					if attached a_map as al_map then
						l_map := al_map
					else
						l_map := map_for (al_file)
					end
					last_map_name := l_map.name
					last_score := score_of (al_file, l_map, file_title (a_path))
				end
			else
				last_error := l_midi.last_error
			end
		ensure
			one_outcome: has_error = (last_score = Void)
		end

	is_usable (a_signature: MIDI_EVENT; a_ticks_per_quarter: INTEGER): BOOLEAN
			-- Can a bar of `a_signature' be counted in whole ticks?
		require
			time_signature: a_signature.is_time_signature
		local
			d: INTEGER
		do
			d := a_signature.denominator
			Result := a_signature.numerator >= 1 and (d = 1 or d = 2 or d = 4 or d = 8 or d = 16 or d = 32)
				and then (4 * a_ticks_per_quarter * a_signature.numerator) \\ d = 0
		end

	file_title (a_path: READABLE_STRING_GENERAL): STRING_32
			-- The file name of `a_path' without its folder and extension.
		local
			l_name: STRING_32
			l_dot: INTEGER
		do
			if attached (create {PATH}.make_from_string (a_path)).entry as al_entry then
				l_name := al_entry.name
			else
				l_name := a_path.as_string_32
			end
			l_dot := l_name.last_index_of ('.', l_name.count)
			if l_dot > 1 then
				Result := l_name.head (l_dot - 1)
			else
				Result := l_name
			end
		end

invariant
	error_attached: last_error /= Void

end
