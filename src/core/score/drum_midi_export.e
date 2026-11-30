note
	description: "[
		A score as a Standard MIDI File (step 2h): format 0, the score's ticks a quarter, its tempo
		changes and meters as meta events, and every hit a note on channel 10 at its General MIDI key
		(DRUM_VOICE.general_midi_key) and velocity, a thirty-second note long. Read back with the
		General MIDI map, it gives the same hits.
	]"
	author: "Larry Rix"

class
	DRUM_MIDI_EXPORT

inherit
	DRUM_VOICE

create
	make

feature {NONE} -- Initialization

	make (a_score: DRUM_SCORE)
			-- The MIDI form of `a_score'.
		require
			has_bars: a_score.bar_count > 0
		do
			score := a_score
			create last_error.make_empty
			create midi_file.make (0, a_score.ticks_per_quarter)
			midi_file.extend (track)
		ensure
			score_set: score = a_score
			one_track: midi_file.count = 1
		end

feature -- Access

	score: DRUM_SCORE
			-- The score.

	midi_file: MIDI_FILE
			-- Its MIDI form.

	last_error: STRING_32
			-- Why the last `write' failed.

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `write' fail?

feature -- Basic operations

	write (a_path: READABLE_STRING_GENERAL)
			-- Save `midi_file' at `a_path'.
		require
			path_given: not a_path.is_empty
		local
			l_writer: MIDI_WRITER
		do
			create l_writer.make
			l_writer.write_file (midi_file, a_path)
			has_error := l_writer.has_error
			last_error := l_writer.last_error.twin
		ensure
			error_explained: has_error implies not last_error.is_empty
		end

feature -- Constants

	Drum_channel_status_on: INTEGER = 0x99
			-- Note on, channel 10.

	Drum_channel_status_off: INTEGER = 0x89
			-- Note off, channel 10.

feature {NONE} -- Implementation

	track: MIDI_TRACK
			-- The one track: name, tempos, meters and notes, in tick order (at one tick: note offs,
			-- then meta events, then note ons).
		local
			l_metas, l_ons, l_offs: ARRAYED_LIST [MIDI_EVENT]
			l_length: INTEGER
			i, j, k: INTEGER
		do
			create Result.make
			Result.extend (create {MIDI_EVENT}.make_meta (0, 0x03, bytes_of_text ({UTF_CONVERTER}.string_32_to_utf_8_string_8 (score.title))))
			l_metas := meta_events
			create l_ons.make (score.hit_count)
			create l_offs.make (score.hit_count)
			l_length := (score.ticks_per_quarter // 8).max (1)
			from i := 1 until i > score.hit_count loop
				l_ons.extend (create {MIDI_EVENT}.make_channel (score.hit (i).tick, Drum_channel_status_on, general_midi_key (score.hit (i).voice), score.hit (i).velocity))
				l_offs.extend (create {MIDI_EVENT}.make_channel (score.hit (i).tick + l_length, Drum_channel_status_off, general_midi_key (score.hit (i).voice), 0))
				i := i + 1
			end
			from
				i := 1
				j := 1
				k := 1
			until
				i > l_offs.count and j > l_metas.count and k > l_ons.count
			loop
				if i <= l_offs.count and then (j > l_metas.count or else l_offs [i].tick <= l_metas [j].tick) and then (k > l_ons.count or else l_offs [i].tick <= l_ons [k].tick) then
					Result.extend (l_offs [i])
					i := i + 1
				elseif j <= l_metas.count and then (k > l_ons.count or else l_metas [j].tick <= l_ons [k].tick) then
					Result.extend (l_metas [j])
					j := j + 1
				else
					Result.extend (l_ons [k])
					k := k + 1
				end
			end
			Result.close
		ensure
			ended: Result.is_ended
		end

	meta_events: ARRAYED_LIST [MIDI_EVENT]
			-- The tempo at each pace change and the meter at each bar that changes it, in tick order.
		local
			l_tempos, l_meters: ARRAYED_LIST [MIDI_EVENT]
			i, j, l_numerator, l_denominator: INTEGER
			l_tick: INTEGER_64
		do
			create l_tempos.make (score.time_map.point_count)
			from i := 1 until i > score.time_map.point_count loop
				l_tick := score.time_map.point_tick (i)
				l_tempos.extend (tempo_event (l_tick, score.time_map.seconds_per_quarter_at (l_tick)))
				i := i + 1
			end
			create l_meters.make (4)
			from i := 1 until i > score.bar_count loop
				if score.bar (i).numerator /= l_numerator or score.bar (i).denominator /= l_denominator then
					l_numerator := score.bar (i).numerator
					l_denominator := score.bar (i).denominator
					l_meters.extend (meter_event (score.bar (i).start_tick, l_numerator, l_denominator))
				end
				i := i + 1
			end
			create Result.make (l_tempos.count + l_meters.count)
			from
				i := 1
				j := 1
			until
				i > l_tempos.count and j > l_meters.count
			loop
				if i <= l_tempos.count and then (j > l_meters.count or else l_tempos [i].tick <= l_meters [j].tick) then
					Result.extend (l_tempos [i])
					i := i + 1
				else
					Result.extend (l_meters [j])
					j := j + 1
				end
			end
		end

	tempo_event (a_tick: INTEGER_64; a_seconds_per_quarter: REAL_64): MIDI_EVENT
			-- A set-tempo event: microseconds a quarter, three bytes.
		local
			l_micro: INTEGER
		do
			l_micro := (a_seconds_per_quarter * 1_000_000.0).rounded.max (1).min (0xFFFFFF)
			create Result.make_meta (a_tick, 0x51, <<((l_micro |>> 16) & 0xFF).to_natural_8, ((l_micro |>> 8) & 0xFF).to_natural_8, (l_micro & 0xFF).to_natural_8>>)
		end

	meter_event (a_tick: INTEGER_64; a_numerator, a_denominator: INTEGER): MIDI_EVENT
			-- A time-signature event: the numerator, the denominator's power of two, 24 clocks a
			-- click, 8 thirty-seconds a quarter.
		local
			l_power, l_value: INTEGER
		do
			from l_value := 1 until l_value >= a_denominator loop
				l_value := l_value * 2
				l_power := l_power + 1
			end
			create Result.make_meta (a_tick, 0x58, <<a_numerator.to_natural_8, l_power.to_natural_8, (24).to_natural_8, (8).to_natural_8>>)
		end

	bytes_of_text (a_text: STRING_8): ARRAY [NATURAL_8]
			-- The bytes of `a_text'.
		local
			i: INTEGER
		do
			create Result.make_filled (0, 1, a_text.count)
			from i := 1 until i > a_text.count loop
				Result [i] := a_text [i].code.to_natural_8
				i := i + 1
			end
		end

end
