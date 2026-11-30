note
	description: "[
		The drum part of a MusicXML file (step 2c): every partwise part with unpitched notes, merged,
		with repeats played out.

		Which drum a note is: its instrument's midi-unpitched (1-based General MIDI key), else words
		in the instrument's name, else (a part without instruments) its part name, else its place on
		the staff read against the part's clef (DRUM_VOICE.staff_step's layout; Finale's drum parts
		sit on a bass clef) with x noteheads as cymbals.

		When: divisions, chords, backup and forward; a tie's continuation and cue notes make no hit;
		a grace note is a flam stroke a sixty-fourth before its note. Repeats: forward and backward
		barlines (with times), first and second endings; a measure repeat written empty copies the
		measure it repeats. How hard: the note's dynamics attribute, else the dynamic marking in
		force (pp to fff), raised by an accent, softened for a ghost note in parentheses. Tempo from
		sound tempo marks (120 when there are none). The chart's sticking (a fingering or lyric of
		R or L) comes out as `sticking_text', DRUM_STICKING's text form.
	]"
	author: "Larry Rix"

class
	DRUM_MUSICXML_IMPORT

inherit
	DRUM_VOICE

create
	make

feature {NONE} -- Initialization

	make
			-- An importer.
		do
			create last_error.make_empty
			create sticking_text.make_empty
			create part_names.make (2)
			create instrument_voices.make (16)
			create part_voices.make (4)
		end

feature -- Access

	last_score: detachable DRUM_SCORE
			-- The drum part the last import gave.

	last_error: STRING_32
			-- Why the last import failed, empty when it succeeded.

	sticking_text: STRING_8
			-- The chart's sticking (DRUM_STICKING.load_user_choices reads it), empty when none.

	part_names: ARRAYED_LIST [STRING_32]
			-- The percussion parts read.

	played_measures: INTEGER
			-- Measures once repeats are played out.

	written_measures: INTEGER
			-- Measures as written.

feature -- Status report

	has_error: BOOLEAN
			-- Did the last import fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	import_file (a_path: READABLE_STRING_GENERAL)
			-- Read the MusicXML file at `a_path'.
		require
			path_given: not a_path.is_empty
		local
			l_file: RAW_FILE
			l_text: STRING_8
			l_title: STRING_32
			l_start: INTEGER
		do
			create l_file.make_with_name (a_path)
			if l_file.exists and then l_file.is_readable then
				l_file.open_read
				l_file.read_stream (l_file.count)
				l_text := l_file.last_string.twin
				l_file.close
				l_title := a_path.to_string_32
				l_start := (l_title.last_index_of ('/', l_title.count)).max (l_title.last_index_of ('\', l_title.count))
				l_title := l_title.substring (l_start + 1, l_title.count)
				if l_title.last_index_of ('.', l_title.count) > 1 then
					l_title := l_title.substring (1, l_title.last_index_of ('.', l_title.count) - 1)
				end
				import_text (l_text, l_title)
			else
				last_score := Void
				last_error := {STRING_32} "cannot read " + a_path.to_string_32
			end
		ensure
			one_outcome: has_error = (last_score = Void)
		end

	import_text (a_text: READABLE_STRING_8; a_title: READABLE_STRING_GENERAL)
			-- Read the MusicXML document `a_text', calling the score `a_title'.
		local
			l_xml: SIMPLE_XML
			l_document: SIMPLE_XML_DOCUMENT
			l_parts: ARRAYED_LIST [ARRAYED_LIST [DRUM_MUSICXML_MEASURE]]
		do
			last_score := Void
			last_error.wipe_out
			sticking_text.wipe_out
			part_names.wipe_out
			instrument_voices.wipe_out
			part_voices.wipe_out
			played_measures := 0
			written_measures := 0
			create l_xml.make
			l_document := l_xml.parse (without_doctype (a_text))
			if not l_document.is_valid then
				last_error := {STRING_32} "not a readable XML file: " + l_document.error_message.to_string_32
			elseif attached l_document.root as al_root then
				if al_root.name.same_string ("score-timewise") then
					last_error := "a timewise MusicXML file (only partwise is read)"
				elseif not al_root.name.same_string ("score-partwise") then
					last_error := {STRING_32} "not a MusicXML score (its root is " + al_root.name.to_string_32 + {STRING_32} ")"
				else
					read_part_list (al_root)
					create l_parts.make (2)
					across al_root.elements ("part") as ic loop
						if has_unpitched (ic) and then attached ic.attr ("id") as al_id then
							l_parts.extend (read_part (ic, al_id))
							if attached part_name_of (al_root, al_id) as al_name then
								part_names.extend (al_name)
							end
						end
					end
					if l_parts.is_empty then
						last_error := "no percussion part (no unpitched notes)"
					else
						build_score (l_parts, a_title)
					end
				end
			else
				last_error := "an empty XML document"
			end
		ensure
			one_outcome: has_error = (last_score = Void)
		end

feature -- Constants

	Ticks_per_quarter: INTEGER = 480
			-- The score's ticks a quarter note.

	Normal_velocity: INTEGER = 90
			-- A note with no dynamics (MusicXML's forte is 90).

feature {NONE} -- The part list

	instrument_voices: HASH_TABLE [INTEGER, STRING_8]
			-- The drum of each score-instrument id.

	part_voices: HASH_TABLE [INTEGER, STRING_8]
			-- The drum of each part that names no instruments, by its name (0: unknown).

	read_part_list (a_root: SIMPLE_XML_ELEMENT)
			-- Each instrument's drum, from its MIDI key or its name; each instrument-less part's from its name.
		local
			l_names: HASH_TABLE [STRING_8, STRING_8]
			l_key, l_voice: INTEGER
			l_gm: DRUM_KEY_MAP
		do
			create l_gm.make_general_midi
			create l_names.make (16)
			if attached a_root.element ("part-list") as al_list then
				across al_list.elements ("score-part") as ic_part loop
					across ic_part.elements ("score-instrument") as ic loop
						if attached ic.attr ("id") as al_id then
							l_names.force (ic.text_at ("instrument-name"), al_id)
							instrument_voices.force (voice_from_name (ic.text_at ("instrument-name")), al_id)
						end
					end
					across ic_part.elements ("midi-instrument") as ic loop
						if attached ic.attr ("id") as al_id and then ic.text_at ("midi-unpitched").is_integer then
							l_key := ic.text_at ("midi-unpitched").to_integer - 1
							if l_key >= 0 and l_key <= 127 then
								l_voice := l_gm.voice (l_key)
								if l_voice /= Other or else instrument_voices.item (al_id) = 0 then
									instrument_voices.force (l_voice, al_id)
								end
							end
						end
					end
					if ic_part.elements ("score-instrument").is_empty and then attached ic_part.attr ("id") as al_part then
						part_voices.force (voice_from_name (ic_part.text_at ("part-name")), al_part)
					end
				end
			end
		end

	part_name_of (a_root: SIMPLE_XML_ELEMENT; a_id: STRING_8): detachable STRING_32
			-- The name of part `a_id'.
		do
			if attached a_root.element ("part-list") as al_list then
				across al_list.elements ("score-part") as ic until Result /= Void loop
					if attached ic.attr ("id") as al_id and then al_id.same_string (a_id) then
						Result := {UTF_CONVERTER}.utf_8_string_8_to_string_32 (ic.text_at ("part-name"))
					end
				end
			end
		end

	voice_from_name (a_name: READABLE_STRING_8): INTEGER
			-- The drum a name speaks of, 0 when it names none.
		local
			n: STRING_8
		do
			n := a_name.to_string_8.as_lower
			if has_word (n, "hat") then
				if has_word (n, "pedal") or has_word (n, "foot") then
					Result := Hi_hat_pedal
				elseif has_word (n, "open") or has_word (n, "half") then
					Result := Hi_hat_open
				else
					Result := Hi_hat_closed
				end
			elseif has_word (n, "ride") then
				if has_word (n, "bell") then Result := Ride_bell else Result := Ride end
			elseif has_word (n, "china") then
				Result := China
			elseif has_word (n, "splash") then
				Result := Splash
			elseif has_word (n, "crash") or has_word (n, "cymbal") then
				if has_word (n, "2") or has_word (n, "high") then Result := Crash_2 else Result := Crash end
			elseif has_word (n, "side stick") or has_word (n, "cross stick") or has_word (n, "rim") then
				Result := Side_stick
			elseif has_word (n, "snare") then
				Result := Snare
			elseif has_word (n, "kick") or has_word (n, "bass drum") then
				Result := Kick
			elseif has_word (n, "floor") then
				if has_word (n, "2") or has_word (n, "low") then Result := Floor_tom_2 else Result := Floor_tom_1 end
			elseif has_word (n, "tom") then
				if has_word (n, "high") or has_word (n, "1") then
					Result := Rack_tom_1
				elseif has_word (n, "low") or has_word (n, "4") then
					Result := Floor_tom_2
				elseif has_word (n, "3") then
					Result := Floor_tom_1
				else
					Result := Rack_tom_2
				end
			elseif has_word (n, "cowbell") then
				Result := Cowbell
			elseif has_word (n, "tambourine") then
				Result := Tambourine
			elseif has_word (n, "clap") then
				Result := Clap
			elseif has_word (n, "drum") or has_word (n, "triangle") or has_word (n, "block") or has_word (n, "shaker") then
				Result := Other
			end
		ensure
			known_or_zero: Result = 0 or is_valid (Result)
		end

	has_word (a_text, a_word: READABLE_STRING_8): BOOLEAN
			-- Does `a_text' contain `a_word'?
		do
			Result := a_text.has_substring (a_word)
		end

feature {NONE} -- Reading a part

	has_unpitched (a_part: SIMPLE_XML_ELEMENT): BOOLEAN
			-- Has `a_part' an unpitched note?
		do
			across a_part.elements ("measure") as ic_measure until Result loop
				across ic_measure.elements ("note") as ic until Result loop
					Result := ic.has_element ("unpitched")
				end
			end
		end

	read_part (a_part: SIMPLE_XML_ELEMENT; a_id: STRING_8): ARRAYED_LIST [DRUM_MUSICXML_MEASURE]
			-- `a_part''s measures, as written.
		local
			l_divisions, l_numerator, l_denominator, l_middle, l_dynamic, l_repeat_back: INTEGER
			l_measure: DRUM_MUSICXML_MEASURE
			l_position, l_last_start: INTEGER
			l_ending: ARRAYED_LIST [INTEGER]
		do
			create l_ending.make (0)
			create Result.make (64)
			l_divisions := 1
			l_numerator := 4
			l_denominator := 4
			l_middle := 34
			l_dynamic := Normal_velocity
			across a_part.elements ("measure") as ic_measure loop
					-- Meter and divisions first, so the measure is made with them
				across ic_measure.elements ("attributes") as ic_attributes loop
					if ic_attributes.text_at ("divisions").is_integer and then ic_attributes.text_at ("divisions").to_integer > 0 then
						l_divisions := ic_attributes.text_at ("divisions").to_integer
					end
					if attached ic_attributes.element ("time") as al_time and then summed (al_time.text_at ("beats")) > 0
						and then al_time.text_at ("beat-type").is_integer and then al_time.text_at ("beat-type").to_integer > 0
					then
						l_numerator := summed (al_time.text_at ("beats"))
						l_denominator := al_time.text_at ("beat-type").to_integer
					end
					if attached ic_attributes.element ("clef") as al_clef then
						l_middle := clef_middle (al_clef)
					end
				end
				create l_measure.make (l_numerator, l_denominator)
				if attached ic_measure.attr ("implicit") as al_implicit and then al_implicit.same_string ("yes") then
					l_measure.set_implicit (True)
				end
				l_position := 0
				l_last_start := 0
				ending_closes := False
				across ic_measure.all_elements as ic loop
					if ic.name.same_string ("note") then
						read_note (ic, l_measure, l_position, l_last_start, l_divisions, l_middle, l_dynamic, a_id)
						if not ic.has_element ("chord") and not ic.has_element ("grace") then
							l_last_start := l_position
							l_position := l_position + whole (ic.text_at ("duration"))
						end
					elseif ic.name.same_string ("backup") then
						l_position := (l_position - whole (ic.text_at ("duration"))).max (0)
					elseif ic.name.same_string ("forward") then
						l_position := l_position + whole (ic.text_at ("duration"))
					elseif ic.name.same_string ("direction") then
						l_dynamic := dynamic_in (ic, l_dynamic)
						if attached ic.element ("sound") as al_sound then
							add_tempo (al_sound, l_measure, ticks (l_position, l_divisions))
						end
					elseif ic.name.same_string ("sound") then
						add_tempo (ic, l_measure, ticks (l_position, l_divisions))
					elseif ic.name.same_string ("attributes") then
						if attached ic.element ("measure-style") as al_style and then attached al_style.element ("measure-repeat") as al_repeat then
							if attached al_repeat.attr ("type") as al_type and then al_type.same_string ("start") then
								l_repeat_back := whole (al_repeat.text).max (1)
							else
								l_repeat_back := 0
							end
						end
					elseif ic.name.same_string ("barline") then
						read_barline (ic, l_measure)
					end
					l_measure.reach (ticks (l_position, l_divisions))
				end
				if l_repeat_back > 0 then
					l_measure.set_measure_repeat (l_repeat_back)
				end
					-- An ending runs from the measure that starts it to the one whose barline ends it
				if not l_measure.endings.is_empty then
					l_ending := l_measure.endings.twin
				elseif not l_ending.is_empty then
					l_measure.endings.append (l_ending)
				end
				if ending_closes then
					create l_ending.make (0)
				end
				Result.extend (l_measure)
			end
		end

	read_note (a_note: SIMPLE_XML_ELEMENT; a_measure: DRUM_MUSICXML_MEASURE; a_position, a_last_start, a_divisions, a_middle, a_dynamic: INTEGER; a_part: STRING_8)
			-- The hit `a_note' makes, if any.
		local
			l_start: INTEGER
			l_offset: INTEGER_64
			l_voice, l_velocity, l_hand: INTEGER
			l_tied_on: BOOLEAN
		do
			if attached a_note.element ("unpitched") as al_unpitched and then not a_note.has_element ("rest") and then not a_note.has_element ("cue") then
				across a_note.elements ("tie") as ic loop
					if attached ic.attr ("type") as al_type and then al_type.same_string ("stop") then
						l_tied_on := True
					end
				end
				if not l_tied_on then
					if a_note.has_element ("chord") then
						l_start := a_last_start
					else
						l_start := a_position
					end
					l_offset := ticks (l_start, a_divisions)
					if a_note.has_element ("grace") then
						l_offset := l_offset - Ticks_per_quarter // 16
					end
					l_voice := note_voice (a_note, al_unpitched, a_middle, a_part)
					l_velocity := note_velocity (a_note, a_dynamic)
					l_hand := chart_hand (a_note)
					a_measure.add_hit (l_offset, l_voice, l_velocity, l_hand)
				end
			end
		end

	note_voice (a_note, a_unpitched: SIMPLE_XML_ELEMENT; a_middle: INTEGER; a_part: STRING_8): INTEGER
			-- The drum `a_note' plays.
		local
			l_step: INTEGER
			l_x: BOOLEAN
		do
			if attached a_note.element ("instrument") as al_instrument and then attached al_instrument.attr ("id") as al_id then
				Result := instrument_voices.item (al_id)
			end
			if Result = 0 then
				Result := part_voices.item (a_part)
			end
			if Result = 0 then
				l_step := diatonic (a_unpitched.text_at ("display-step"), a_unpitched.text_at ("display-octave")) - a_middle
				if attached a_note.element ("notehead") as al_head then
					l_x := al_head.text.has_substring ("x") or al_head.text.has_substring ("cross") or al_head.text.has_substring ("diamond")
				end
				if l_x then
					inspect l_step
					when 6, 7, 8 then Result := Crash
					when 4 then Result := Ride
					when -5, -6 then Result := Hi_hat_pedal
					else Result := Hi_hat_closed
					end
				else
					inspect l_step
					when 3 then Result := Rack_tom_1
					when 2 then Result := Rack_tom_2
					when 1, 0 then Result := Snare
					when -1 then Result := Floor_tom_1
					when -2 then Result := Floor_tom_2
					when -3, -4 then Result := Kick
					else Result := Other
					end
				end
			end
			if Result = Hi_hat_closed and then attached a_note.element ("notations") as al_notations
				and then attached al_notations.element ("technical") as al_technical and then al_technical.has_element ("open")
			then
				Result := Hi_hat_open
			end
		ensure
			valid: is_valid (Result)
		end

	note_velocity (a_note: SIMPLE_XML_ELEMENT; a_dynamic: INTEGER): INTEGER
			-- How hard `a_note' is struck.
		local
			l_accent, l_strong: BOOLEAN
		do
			if attached a_note.attr ("dynamics") as al_dynamics and then al_dynamics.is_double then
				Result := (al_dynamics.to_double * Normal_velocity / 100.0).rounded
			else
				Result := a_dynamic
				if attached a_note.element ("notations") as al_notations and then attached al_notations.element ("articulations") as al_articulations then
					l_accent := al_articulations.has_element ("accent")
					l_strong := al_articulations.has_element ("strong-accent")
				end
				if l_strong then
					Result := 127
				elseif l_accent then
					Result := (Result + 30).max (115)
				end
				if attached a_note.element ("notehead") as al_head and then attached al_head.attr ("parentheses") as al_paren and then al_paren.same_string ("yes") then
					Result := 35
				end
				if a_note.has_element ("grace") then
					Result := (Result * 2) // 3
				end
			end
			Result := Result.max (1).min (127)
		ensure
			midi_range: Result >= 1 and Result <= 127
		end

	chart_hand (a_note: SIMPLE_XML_ELEMENT): INTEGER
			-- The hand the chart marks on `a_note' (a fingering, else a lyric, of R or L), 0 when none.
		local
			l_mark: STRING_8
		do
			create l_mark.make_empty
			if attached a_note.element ("notations") as al_notations and then attached al_notations.element ("technical") as al_technical then
				l_mark := al_technical.text_at ("fingering")
			end
			if l_mark.is_empty and then attached a_note.element ("lyric") as al_lyric then
				l_mark := al_lyric.text_at ("text")
			end
			l_mark := l_mark.twin
			l_mark.adjust
			if l_mark.same_string ("R") or l_mark.same_string ("r") then
				Result := {DRUM_STICKING}.Right_hand
			elseif l_mark.same_string ("L") or l_mark.same_string ("l") then
				Result := {DRUM_STICKING}.Left_hand
			end
		end

	read_barline (a_barline: SIMPLE_XML_ELEMENT; a_measure: DRUM_MUSICXML_MEASURE)
			-- Repeat and ending marks.
		do
			if attached a_barline.element ("repeat") as al_repeat and then attached al_repeat.attr ("direction") as al_direction then
				if al_direction.same_string ("forward") then
					a_measure.set_repeat_forward
				elseif attached al_repeat.attr ("times") as al_times and then al_times.is_integer and then al_times.to_integer >= 2 then
					a_measure.set_repeat_times (al_times.to_integer)
				else
					a_measure.set_repeat_times (2)
				end
			end
			if attached a_barline.element ("ending") as al_ending and then attached al_ending.attr ("type") as al_type
				and then al_type.same_string ("start") and then attached al_ending.attr ("number") as al_number
			then
				across al_number.split (',') as ic loop
					if whole (ic) > 0 then
						a_measure.endings.extend (whole (ic))
					end
				end
			elseif attached a_barline.element ("ending") as al_ending and then attached al_ending.attr ("type") as al_type then
				ending_closes := True
			end
		end

	ending_closes: BOOLEAN
			-- Does an ending end at the measure being read?

	add_tempo (a_sound: SIMPLE_XML_ELEMENT; a_measure: DRUM_MUSICXML_MEASURE; a_offset: INTEGER_64)
			-- A sound element's tempo, if it has one.
		do
			if attached a_sound.attr ("tempo") as al_tempo and then al_tempo.is_double and then al_tempo.to_double > 0.0 then
				a_measure.add_tempo (a_offset, al_tempo.to_double)
			end
		end

	dynamic_in (a_direction: SIMPLE_XML_ELEMENT; a_now: INTEGER): INTEGER
			-- The dynamic level after `a_direction'.
		local
			l_marks: ARRAY [TUPLE [name: STRING_8; velocity: INTEGER]]
		do
			Result := a_now
			l_marks := {ARRAY [TUPLE [name: STRING_8; velocity: INTEGER]]} <<["ppp", 30], ["pp", 42], ["p", 56], ["mp", 70], ["mf", 82], ["f", 96], ["ff", 110], ["fff", 122]>>
			across a_direction.elements ("direction-type") as ic_type loop
				if attached ic_type.element ("dynamics") as al_dynamics then
					across l_marks as ic loop
						if al_dynamics.has_element (ic.name) then
							Result := ic.velocity
						end
					end
				end
			end
		end

feature {NONE} -- Building the score

	build_score (a_parts: ARRAYED_LIST [ARRAYED_LIST [DRUM_MUSICXML_MEASURE]]; a_title: READABLE_STRING_GENERAL)
			-- The score: the first part's measures, repeats played out, set the bars and the tempo;
			-- every part's hits go in.
		local
			l_order: ARRAYED_LIST [INTEGER]
			l_master: ARRAYED_LIST [DRUM_MUSICXML_MEASURE]
			l_map: DRUM_TIME_MAP
			l_score: DRUM_SCORE
			l_starts: ARRAYED_LIST [INTEGER_64]
			l_hits: ARRAYED_LIST [TUPLE [tick: INTEGER_64; voice, velocity, hand: INTEGER]]
			l_tick, l_start: INTEGER_64
			l_tempo, l_spq: REAL_64
			l_meter: TUPLE [numerator, denominator: INTEGER]
			m, k: INTEGER
			l_measure: DRUM_MUSICXML_MEASURE
			l_hit: DRUM_HIT
		do
			l_master := a_parts.first
			written_measures := l_master.count
			l_order := play_order (l_master)
			played_measures := l_order.count
				-- Where each played measure starts, and the tempo marks
			create l_starts.make (l_order.count)
			create l_map.make (Ticks_per_quarter, 0.5)
			l_tempo := 120.0
			across l_order as ic loop
				l_starts.extend (l_start)
				across l_master [ic].tempos as ic_tempo loop
					l_tick := l_start + ic_tempo.offset
					if (ic_tempo.quarters_per_minute - l_tempo).abs > 1.0e-6 or l_tick = 0 then
						l_spq := 60.0 / ic_tempo.quarters_per_minute
						if l_tick = 0 and l_map.point_count = 1 then
							l_map.set_first_tempo (l_spq)
						elseif l_tick > l_map.last_tick then
							l_map.extend_tempo (l_tick, l_spq)
						end
						l_tempo := ic_tempo.quarters_per_minute
					end
				end
				l_start := l_start + l_master [ic].length_ticks (Ticks_per_quarter)
			end
			create l_score.make (a_title, l_map)
			across l_order as ic loop
				l_meter := bar_meter (l_master [ic])
				l_score.extend_bar (l_meter.numerator, l_meter.denominator)
			end
				-- Every part's hits at their played times
			create l_hits.make (256)
			across a_parts as ic_part loop
				resolve_measure_repeats (ic_part)
				from k := 1 until k > l_order.count loop
					m := l_order [k]
					if m <= ic_part.count then
						l_measure := ic_part [m]
						across l_measure.hits as ic loop
							if ic.offset < l_master [m].length_ticks (Ticks_per_quarter) then
								l_hits.extend ([(l_starts [k] + ic.offset).max (0), ic.voice, ic.velocity, ic.hand])
							end
						end
					end
					k := k + 1
				end
			end
			sort_hits (l_hits)
			across l_hits as ic loop
				if ic.tick < l_score.end_tick then
					create l_hit.make (ic.tick, l_map.seconds_at (ic.tick), ic.voice, ic.velocity, general_midi_key (ic.voice))
					l_score.extend_hit (l_hit)
					if ic.hand /= 0 then
						sticking_text.append (ic.tick.out)
						if ic.hand = {DRUM_STICKING}.Right_hand then
							sticking_text.append (" R ")
						else
							sticking_text.append (" L ")
						end
						sticking_text.append (voice_name (ic.voice))
						sticking_text.append_character ('%N')
					end
				end
			end
			last_score := l_score
		end

	play_order (a_measures: ARRAYED_LIST [DRUM_MUSICXML_MEASURE]): ARRAYED_LIST [INTEGER]
			-- The measures in the order they are played: repeats taken `repeat_times' times, endings on
			-- their passes.
		local
			i, l_repeat_start, l_pass: INTEGER
			l_jumped: BOOLEAN
		do
			create Result.make (a_measures.count * 2)
			from
				i := 1
				l_repeat_start := 1
				l_pass := 1
			until
				i > a_measures.count or Result.count > 16 * a_measures.count
			loop
				if a_measures [i].repeat_forward and not l_jumped then
					l_repeat_start := i
					l_pass := 1
				end
				l_jumped := False
				if not a_measures [i].endings.is_empty and then not a_measures [i].endings.has (l_pass) then
						-- Not this pass's ending
					i := i + 1
				else
					Result.extend (i)
					if a_measures [i].repeat_times > 0 and l_pass < a_measures [i].repeat_times then
						l_pass := l_pass + 1
						i := l_repeat_start
						l_jumped := True
					else
						if a_measures [i].repeat_times > 0 then
							l_repeat_start := i + 1
							if a_measures [i].endings.is_empty then
								l_pass := 1
							end
						end
						i := i + 1
					end
				end
			end
		ensure
			every_measure_or_more: Result.count >= 1 or a_measures.is_empty
		end

	resolve_measure_repeats (a_measures: ARRAYED_LIST [DRUM_MUSICXML_MEASURE])
			-- A measure repeat written without notes gets the notes of the measure it repeats.
		local
			i: INTEGER
		do
			from i := 1 until i > a_measures.count loop
				if a_measures [i].measure_repeat > 0 and then a_measures [i].hits.is_empty and then i - a_measures [i].measure_repeat >= 1 then
					across a_measures [i - a_measures [i].measure_repeat].hits as ic loop
						a_measures [i].add_hit (ic.offset, ic.voice, ic.velocity, ic.hand)
					end
				end
				i := i + 1
			end
		end

	bar_meter (a_measure: DRUM_MUSICXML_MEASURE): TUPLE [numerator, denominator: INTEGER]
			-- The meter for `a_measure''s bar: its own, or for a pickup its length in the finest
			-- power-of-two note that measures it whole.
		local
			l_length: INTEGER_64
			l_denominator: INTEGER
		do
			l_length := a_measure.length_ticks (Ticks_per_quarter)
			if l_length = a_measure.meter_ticks (Ticks_per_quarter) and then is_power_of_two (a_measure.denominator)
				and then (4 * Ticks_per_quarter * a_measure.numerator) \\ a_measure.denominator = 0
			then
				Result := [a_measure.numerator, a_measure.denominator]
			else
				from l_denominator := 4 until (l_length * l_denominator) \\ (4 * Ticks_per_quarter) = 0 or l_denominator >= 32 loop
					l_denominator := l_denominator * 2
				end
				Result := [((l_length * l_denominator) // (4 * Ticks_per_quarter)).to_integer_32.max (1), l_denominator]
			end
		end

	sort_hits (a_hits: ARRAYED_LIST [TUPLE [tick: INTEGER_64; voice, velocity, hand: INTEGER]])
			-- In tick order, keeping the order of hits at one tick (an insertion sort: the parts are
			-- nearly in order already).
		local
			i, j: INTEGER
			l_item: TUPLE [tick: INTEGER_64; voice, velocity, hand: INTEGER]
		do
			from i := 2 until i > a_hits.count loop
				l_item := a_hits [i]
				from j := i - 1 until j < 1 or else a_hits [j].tick <= l_item.tick loop
					a_hits [j + 1] := a_hits [j]
					j := j - 1
				end
				a_hits [j + 1] := l_item
				i := i + 1
			end
		ensure
			sorted: across 2 |..| a_hits.count as ic all a_hits [ic - 1].tick <= a_hits [ic].tick end
		end

feature {NONE} -- Text and numbers

	without_doctype (a_text: READABLE_STRING_8): STRING_8
			-- `a_text' without its DOCTYPE declaration (the parser does not fetch external DTDs).
		local
			l_start, l_end, l_bracket: INTEGER
		do
			Result := a_text.to_string_8.twin
			l_start := Result.substring_index ("<!DOCTYPE", 1)
			if l_start > 0 then
				l_end := Result.index_of ('>', l_start)
				l_bracket := Result.index_of ('[', l_start)
				if l_bracket > 0 and l_bracket < l_end then
					l_end := Result.substring_index ("]>", l_bracket) + 1
				end
				if l_end > l_start then
					Result.remove_substring (l_start, l_end)
				end
			end
		end

	ticks (a_position, a_divisions: INTEGER): INTEGER_64
			-- `a_position' divisions as score ticks.
		do
			Result := (a_position.to_integer_64 * Ticks_per_quarter + a_divisions // 2) // a_divisions.max (1)
		end

	whole (a_text: READABLE_STRING_8): INTEGER
			-- `a_text' as a whole number, 0 when it is not one.
		local
			l_text: STRING_8
		do
			l_text := a_text.to_string_8.twin
			l_text.adjust
			if l_text.is_integer then
				Result := l_text.to_integer.max (0)
			end
		end

	summed (a_beats: READABLE_STRING_8): INTEGER
			-- "4" is 4; "3+2" is 5; 0 when unreadable.
		do
			across a_beats.split ('+') as ic loop
				Result := Result + whole (ic)
			end
		end

	diatonic (a_step, a_octave: READABLE_STRING_8): INTEGER
			-- Steps from C0 of `a_step'`a_octave' (B4 is 34).
		local
			l_letter: INTEGER
		do
			if a_step.is_empty then
				l_letter := 6
			else
				l_letter := ("CDEFGAB").index_of (a_step.to_string_8.as_upper.item (1), 1) - 1
			end
			Result := whole (a_octave) * 7 + l_letter.max (0)
		end

	clef_middle (a_clef: SIMPLE_XML_ELEMENT): INTEGER
			-- The diatonic step of the middle staff line under `a_clef'.
		local
			l_line: INTEGER
		do
			l_line := whole (a_clef.text_at ("line"))
			if a_clef.text_at ("sign").same_string ("F") then
					-- F clef on line 4 (or 3): the middle line is D3 (or F3)
				if l_line = 3 then Result := 24 else Result := 22 end
			elseif a_clef.text_at ("sign").same_string ("C") then
				Result := 28
			else
				Result := 34
			end
		end

	is_power_of_two (n: INTEGER): BOOLEAN
		do
			Result := n = 1 or n = 2 or n = 4 or n = 8 or n = 16 or n = 32
		end

end
