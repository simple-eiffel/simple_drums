note
	description: "[
		A score as MusicXML 4.0 partwise (step 2h), written from its DRUM_NOTATION so the file reads
		as the notation view does: one percussion part, 12 divisions a quarter (a sixteenth is 3, a
		triplet eighth 4), the hands as voice 1 (stems up) and the feet as voice 2 (stems down,
		their rests hidden), unpitched notes on the view's staff steps, x noteheads for cymbals,
		ghost notes in parentheses, accents, the open hi-hat's circle, triplets, beams, the meter
		where it changes and the tempo at the start and where it changes.

		Sticking (research section 7): a note one hand plays carries R or L twice, as a
		`<fingering>' and as a lyric, since importers look for either.
	]"
	author: "Larry Rix"

class
	DRUM_MUSICXML_EXPORT

inherit
	DRUM_VOICE

create
	make

feature {NONE} -- Initialization

	make (a_score: DRUM_SCORE; a_sticking: detachable DRUM_STICKING)
			-- The MusicXML of `a_score', with `a_sticking''s hands when given.
		require
			has_bars: a_score.bar_count > 0
			same_score: attached a_sticking as al_sticking implies al_sticking.score = a_score
		do
			score := a_score
			sticking := a_sticking
			create notation.make (a_score)
			create last_error.make_empty
			create text.make (4096 + 400 * a_score.hit_count)
			write_score
		ensure
			score_set: score = a_score
			sticking_set: sticking = a_sticking
			written: not text.is_empty
		end

feature -- Access

	score: DRUM_SCORE
			-- The score.

	sticking: detachable DRUM_STICKING
			-- Its hands, if given.

	notation: DRUM_NOTATION
			-- The score written out.

	text: STRING_8
			-- The MusicXML document (UTF-8).

	note_count: INTEGER
			-- How many sounding notes it has (each hit once).

	lettered_count: INTEGER
			-- How many notes carry a sticking letter.

	last_error: STRING_32
			-- Why the last `write' failed.

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `write' fail?

feature -- Basic operations

	write (a_path: READABLE_STRING_GENERAL)
			-- Save `text' at `a_path'.
		require
			path_given: not a_path.is_empty
		local
			l_file: RAW_FILE
			l_ok: BOOLEAN
		do
			has_error := False
			last_error.wipe_out
			if not l_ok then
				create l_file.make_with_name (a_path)
				l_file.open_write
				l_file.put_string (text)
				l_file.close
			end
		ensure
			error_explained: has_error implies not last_error.is_empty
		rescue
			has_error := True
			last_error := {STRING_32} "could not write " + a_path.to_string_32
			l_ok := True
			retry
		end

feature -- Constants

	Divisions: INTEGER = 12
			-- Divisions of a quarter note.

feature {NONE} -- Writing

	write_score
			-- The whole document into `text'.
		local
			l_numerator, l_denominator: INTEGER
			l_tempo, l_bar_tempo: REAL_64
			l_bar: DRUM_NOTATION_BAR
		do
			text.append ("<?xml version=%"1.0%" encoding=%"UTF-8%" standalone=%"no%"?>%N")
			text.append ("<!DOCTYPE score-partwise PUBLIC %"-//Recordare//DTD MusicXML 4.0 Partwise//EN%" %"http://www.musicxml.org/dtds/partwise.dtd%">%N")
			text.append ("<score-partwise version=%"4.0%">%N")
			text.append ("  <work><work-title>" + escaped ({UTF_CONVERTER}.string_32_to_utf_8_string_8 (score.title)) + "</work-title></work>%N")
			text.append ("  <identification><encoding><software>simple_drums</software></encoding></identification>%N")
			write_part_list
			text.append ("  <part id=%"P1%">%N")
			across notation.bars as ic loop
				l_bar := ic
				text.append ("    <measure number=%"" + l_bar.bar.number.out + "%">%N")
				if @ic.is_first or l_bar.bar.numerator /= l_numerator or l_bar.bar.denominator /= l_denominator then
					l_numerator := l_bar.bar.numerator
					l_denominator := l_bar.bar.denominator
					text.append ("      <attributes>")
					if @ic.is_first then
						text.append ("<divisions>" + Divisions.out + "</divisions><key><fifths>0</fifths></key>")
					end
					text.append ("<time><beats>" + l_numerator.out + "</beats><beat-type>" + l_denominator.out + "</beat-type></time>")
					if @ic.is_first then
						text.append ("<clef><sign>percussion</sign><line>2</line></clef>")
					end
					text.append ("</attributes>%N")
				end
				l_bar_tempo := 60.0 / score.time_map.seconds_per_quarter_at (l_bar.bar.start_tick)
				if @ic.is_first or (l_bar_tempo - l_tempo).abs >= 0.5 then
					l_tempo := l_bar_tempo
					text.append ("      <direction placement=%"above%"><direction-type><metronome><beat-unit>quarter</beat-unit><per-minute>"
						+ l_tempo.rounded.out + "</per-minute></metronome></direction-type><sound tempo=%"" + decimal (l_tempo) + "%"/></direction>%N")
				end
				across l_bar.beats as ic_beat loop
					write_voice (ic_beat, ic_beat.hands, True)
				end
				text.append ("      <backup><duration>" + bar_duration (l_bar).out + "</duration></backup>%N")
				across l_bar.beats as ic_beat loop
					write_voice (ic_beat, ic_beat.feet, False)
				end
				text.append ("    </measure>%N")
			end
			text.append ("  </part>%N</score-partwise>%N")
		end

	write_part_list
			-- One drum part, with an instrument for each voice the score uses.
		local
			v: INTEGER
		do
			text.append ("  <part-list>%N    <score-part id=%"P1%">%N      <part-name>Drums</part-name>%N")
			from v := 1 until v > Count loop
				if score.count_of_voice (v) > 0 then
					text.append ("      <score-instrument id=%"" + instrument_id (v) + "%"><instrument-name>" + escaped (voice_name (v)) + "</instrument-name></score-instrument>%N")
				end
				v := v + 1
			end
			from v := 1 until v > Count loop
				if score.count_of_voice (v) > 0 then
					text.append ("      <midi-instrument id=%"" + instrument_id (v) + "%"><midi-channel>10</midi-channel><midi-unpitched>"
						+ (general_midi_key (v) + 1).out + "</midi-unpitched></midi-instrument>%N")
				end
				v := v + 1
			end
			text.append ("    </score-part>%N  </part-list>%N")
		end

	write_voice (a_beat: DRUM_NOTATION_BEAT; a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT]; a_hands: BOOLEAN)
			-- The events of one voice of `a_beat'.
		local
			l_beamed: ARRAYED_LIST [INTEGER]
			l_first_tuplet, l_last_tuplet, i, k: INTEGER
		do
			create l_beamed.make (a_voice.count)
			from i := 1 until i > a_voice.count loop
				if not a_voice [i].is_rest and then is_short (a_beat, a_voice [i]) then
					l_beamed.extend (i)
				end
				if has_time_modification (a_beat, a_voice [i]) then
					if l_first_tuplet = 0 then
						l_first_tuplet := i
					end
					l_last_tuplet := i
				end
				i := i + 1
			end
			if l_last_tuplet = l_first_tuplet then
					-- One modified note alone is no group to bracket
				l_first_tuplet := 0
				l_last_tuplet := 0
			end
			from i := 1 until i > a_voice.count loop
				if a_voice [i].is_rest then
					write_rest (a_beat, a_voice [i], a_hands, i = l_first_tuplet, i = l_last_tuplet)
				else
					k := l_beamed.index_of (i, 1)
					write_note (a_beat, a_voice [i], a_hands, beams (a_beat, a_voice, l_beamed, k), i = l_first_tuplet, i = l_last_tuplet)
				end
				i := i + 1
			end
		end

	write_rest (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT; a_hands, a_tuplet_start, a_tuplet_stop: BOOLEAN)
			-- A rest (hidden in the feet's voice).
		do
			if a_hands then
				text.append ("      <note>")
			else
				text.append ("      <note print-object=%"no%">")
			end
			text.append ("<rest/>")
			append_length (a_beat, a_event, a_hands)
			append_tuplet (a_tuplet_start, a_tuplet_stop, "")
			text.append ("</note>%N")
		end

	write_note (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT; a_hands: BOOLEAN; a_beams: STRING_8; a_tuplet_start, a_tuplet_stop: BOOLEAN)
			-- A note: one element per hit, the later ones marked as chord members; the first carries the
			-- beams, the tuplet, the accent and the sticking.
		local
			l_letter, l_technical, l_articulations: STRING_8
			l_hit: DRUM_HIT
			l_step, l_diatonic: INTEGER
		do
			l_letter := sticking_letter (a_event)
			across a_event.hits as ic loop
				l_hit := ic
				note_count := note_count + 1
				text.append ("      <note dynamics=%"" + decimal (l_hit.velocity * 100.0 / 90.0) + "%">")
				if not @ic.is_first then
					text.append ("<chord/>")
				end
				l_step := staff_step (l_hit.voice)
				l_diatonic := 34 + l_step
				text.append ("<unpitched><display-step>" + ("CDEFGAB").item (l_diatonic \\ 7 + 1).out + "</display-step><display-octave>"
					+ (l_diatonic // 7).out + "</display-octave></unpitched>")
				text.append ("<duration>" + duration (a_beat, a_event).out + "</duration>")
				text.append ("<instrument id=%"" + instrument_id (l_hit.voice) + "%"/>")
				append_length_marks (a_beat, a_event, a_hands)
				if is_cymbal (l_hit.voice) then
					text.append ("<notehead>x</notehead>")
				elseif l_hit.velocity < 40 then
					text.append ("<notehead parentheses=%"yes%">normal</notehead>")
				end
				create l_technical.make_empty
				create l_articulations.make_empty
				if l_hit.voice = Hi_hat_open then
					l_technical.append ("<open/>")
				end
				if @ic.is_first then
					text.append (a_beams)
					if not l_letter.is_empty then
						l_technical.append ("<fingering>" + l_letter + "</fingering>")
					end
				end
				if a_hands and l_hit.velocity > 110 and across a_event.hits as ic_other all ic_other = l_hit or ic_other.velocity <= l_hit.velocity end then
					l_articulations.append ("<accent/>")
				end
				if not l_technical.is_empty or not l_articulations.is_empty or (@ic.is_first and (a_tuplet_start or a_tuplet_stop)) then
					text.append ("<notations>")
					if @ic.is_first then
						append_tuplet (a_tuplet_start, a_tuplet_stop, "notations")
					end
					if not l_technical.is_empty then
						text.append ("<technical>" + l_technical + "</technical>")
					end
					if not l_articulations.is_empty then
						text.append ("<articulations>" + l_articulations + "</articulations>")
					end
					text.append ("</notations>")
				end
				if @ic.is_first and not l_letter.is_empty then
					text.append ("<lyric number=%"1%"><syllabic>single</syllabic><text>" + l_letter + "</text></lyric>")
					lettered_count := lettered_count + 1
				end
				text.append ("</note>%N")
			end
		end

	append_length (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT; a_hands: BOOLEAN)
			-- A rest's duration, voice, type, dot and time modification.
		do
			text.append ("<duration>" + duration (a_beat, a_event).out + "</duration>")
			append_length_marks (a_beat, a_event, a_hands)
		end

	append_length_marks (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT; a_hands: BOOLEAN)
			-- Voice, type, dot, time modification and stem.
		do
			if a_hands then
				text.append ("<voice>1</voice>")
			else
				text.append ("<voice>2</voice>")
			end
			text.append ("<type>" + type_name (a_beat, a_event) + "</type>")
			if not a_beat.is_triplet and (a_event.length = 3 or a_event.length = 6) then
				text.append ("<dot/>")
			end
			if has_time_modification (a_beat, a_event) then
				text.append ("<time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification>")
			end
			if not a_event.is_rest then
				if a_hands then
					text.append ("<stem>up</stem>")
				else
					text.append ("<stem>down</stem>")
				end
			end
		end

	append_tuplet (a_start, a_stop: BOOLEAN; a_inside: STRING_8)
			-- The tuplet's start or stop, inside a `<notations>' already open when `a_inside' says so.
		do
			if a_start or a_stop then
				if a_inside.is_empty then
					text.append ("<notations>")
				end
				if a_start then
					text.append ("<tuplet type=%"start%" bracket=%"no%"/>")
				end
				if a_stop then
					text.append ("<tuplet type=%"stop%"/>")
				end
				if a_inside.is_empty then
					text.append ("</notations>")
				end
			end
		end

feature {NONE} -- Lengths

	duration (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): INTEGER
			-- `a_event''s length in divisions.
		do
			if a_beat.is_triplet then
				Result := a_event.length * (Divisions // 3)
			else
				Result := a_event.length * (Divisions // 4)
			end
		ensure
			positive: Result > 0
		end

	bar_duration (a_bar: DRUM_NOTATION_BAR): INTEGER
			-- `a_bar''s length in divisions.
		do
			Result := a_bar.length_in_sixteenths * (Divisions // 4)
		end

	type_name (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): STRING_8
			-- The note type: a sixteenth, an eighth, a quarter (dotted ones get a dot).
		do
			if a_beat.is_triplet then
				inspect a_event.length
				when 1 then Result := "eighth"
				else Result := "quarter"
				end
			else
				inspect a_event.length
				when 1 then Result := "16th"
				when 2, 3 then Result := "eighth"
				when 4, 6 then Result := "quarter"
				when 8 then Result := "half"
				else Result := "quarter"
				end
			end
		end

	has_time_modification (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): BOOLEAN
			-- Is `a_event' a triplet eighth or a triplet quarter (not a whole triplet beat)?
		do
			Result := a_beat.is_triplet and a_event.length < 3
		end

	is_short (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): BOOLEAN
			-- Shorter than a quarter (beamed)? A triplet quarter is not.
		do
			if a_beat.is_triplet then
				Result := a_event.length = 1
			else
				Result := a_event.length < 4
			end
		end

	beam_count (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): INTEGER
			-- 2 for a sixteenth, 1 for an eighth, a dotted eighth or a triplet eighth.
		do
			if a_beat.is_triplet then
				if a_event.length = 1 then
					Result := 1
				end
			elseif a_event.length = 1 then
				Result := 2
			elseif a_event.length <= 3 then
				Result := 1
			end
		end

	beams (a_beat: DRUM_NOTATION_BEAT; a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT]; a_beamed: ARRAYED_LIST [INTEGER]; k: INTEGER): STRING_8
			-- The `<beam>' elements of the `k'th beamed note (none when fewer than two are beamed).
		local
			l_before, l_after: BOOLEAN
		do
			create Result.make_empty
			if k >= 1 and a_beamed.count >= 2 then
				if k = 1 then
					Result.append ("<beam number=%"1%">begin</beam>")
				elseif k = a_beamed.count then
					Result.append ("<beam number=%"1%">end</beam>")
				else
					Result.append ("<beam number=%"1%">continue</beam>")
				end
				if beam_count (a_beat, a_voice [a_beamed [k]]) = 2 then
					l_before := k > 1 and then beam_count (a_beat, a_voice [a_beamed [k - 1]]) = 2
					l_after := k < a_beamed.count and then beam_count (a_beat, a_voice [a_beamed [k + 1]]) = 2
					if l_before and l_after then
						Result.append ("<beam number=%"2%">continue</beam>")
					elseif l_after then
						Result.append ("<beam number=%"2%">begin</beam>")
					elseif l_before then
						Result.append ("<beam number=%"2%">end</beam>")
					elseif k = 1 then
						Result.append ("<beam number=%"2%">forward hook</beam>")
					else
						Result.append ("<beam number=%"2%">backward hook</beam>")
					end
				end
			end
		end

feature {NONE} -- Implementation

	sticking_letter (a_event: DRUM_NOTATION_EVENT): STRING_8
			-- "R" or "L" when one hand plays `a_event', else empty.
		local
			i, l_hand, l_hands: INTEGER
		do
			create Result.make_empty
			if attached sticking as al_sticking then
				across a_event.hits as ic loop
					i := al_sticking.index_of (ic)
					if i > 0 and then al_sticking.is_hand_hit (i) then
						l_hands := l_hands + 1
						l_hand := al_sticking.limb (i)
					end
				end
				if l_hands = 1 then
					if l_hand = al_sticking.Right_hand then
						Result := "R"
					else
						Result := "L"
					end
				end
			end
		end

	instrument_id (a_voice: INTEGER): STRING_8
			-- "P1-I" and the voice's number.
		do
			Result := "P1-I" + a_voice.out
		end

	decimal (a_value: REAL_64): STRING_8
			-- `a_value' with up to two decimals.
		do
			Result := ((a_value * 100.0).rounded / 100.0).out
		end

	escaped (a_text: READABLE_STRING_8): STRING_8
			-- `a_text' safe inside an element.
		local
			i: INTEGER
		do
			create Result.make (a_text.count)
			from i := 1 until i > a_text.count loop
				inspect a_text [i]
				when '&' then Result.append ("&amp;")
				when '<' then Result.append ("&lt;")
				when '>' then Result.append ("&gt;")
				when '"' then Result.append ("&quot;")
				else Result.append_character (a_text [i])
				end
				i := i + 1
			end
		end

invariant
	lettered_within: lettered_count <= note_count

end
