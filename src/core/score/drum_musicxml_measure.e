note
	description: "[
		One measure of one MusicXML part as DRUM_MUSICXML_IMPORT reads it (step 2c), before repeats
		are played out: its length and meter, its hits and tempo marks at tick offsets from its
		start, and its repeat marks.
	]"
	author: "Larry Rix"

class
	DRUM_MUSICXML_MEASURE

create
	make

feature {NONE} -- Initialization

	make (a_numerator, a_denominator: INTEGER)
			-- An empty measure in `a_numerator'/`a_denominator'.
		require
			numerator_positive: a_numerator >= 1
			denominator_positive: a_denominator >= 1
		do
			numerator := a_numerator
			denominator := a_denominator
			create hits.make (16)
			create tempos.make (1)
			create endings.make (0)
		ensure
			meter_set: numerator = a_numerator and denominator = a_denominator
			empty: hits.is_empty and tempos.is_empty
		end

feature -- Access

	numerator, denominator: INTEGER
			-- Its meter.

	content_ticks: INTEGER_64
			-- How far its notes reach.

	is_implicit: BOOLEAN
			-- Is it a pickup (an implicit measure, shorter than its meter)?

	hits: ARRAYED_LIST [TUPLE [offset: INTEGER_64; voice, velocity, hand: INTEGER]]
			-- Its hits: tick offset (a grace note's may be just before the measure), drum, velocity,
			-- and the hand the chart marks (0 when none).

	tempos: ARRAYED_LIST [TUPLE [offset: INTEGER_64; quarters_per_minute: REAL_64]]
			-- Its tempo marks.

	repeat_forward: BOOLEAN
			-- Does a repeat start here?

	repeat_times: INTEGER
			-- How many times the passage ending here is played (0: no backward repeat).

	endings: ARRAYED_LIST [INTEGER]
			-- The passes of the ending this measure belongs to (empty: not in an ending).

	measure_repeat: INTEGER
			-- When it is a measure repeat (%) written empty: how many measures back it copies.

	meter_ticks (a_ticks_per_quarter: INTEGER): INTEGER_64
			-- Its length by its meter.
		do
			Result := (4 * a_ticks_per_quarter * numerator) // denominator
		end

	length_ticks (a_ticks_per_quarter: INTEGER): INTEGER_64
			-- Its length: its meter's, or a pickup's content.
		do
			Result := meter_ticks (a_ticks_per_quarter)
			if is_implicit and content_ticks > 0 and content_ticks < Result then
				Result := content_ticks
			end
		ensure
			positive: Result > 0
		end

feature -- Element change

	reach (a_ticks: INTEGER_64)
			-- Its notes reach at least `a_ticks'.
		do
			content_ticks := content_ticks.max (a_ticks)
		end

	set_implicit (a_value: BOOLEAN)
		do
			is_implicit := a_value
		end

	set_repeat_forward
		do
			repeat_forward := True
		end

	set_repeat_times (a_times: INTEGER)
		require
			at_least_twice: a_times >= 2
		do
			repeat_times := a_times
		end

	set_measure_repeat (a_back: INTEGER)
		require
			back_positive: a_back >= 1
		do
			measure_repeat := a_back
		end

	add_hit (a_offset: INTEGER_64; a_voice, a_velocity, a_hand: INTEGER)
			-- A hit at `a_offset'.
		require
			at_most_a_whole_note_early: a_offset >= -1920
		do
			hits.extend ([a_offset, a_voice, a_velocity, a_hand])
		ensure
			one_more: hits.count = old hits.count + 1
		end

	add_tempo (a_offset: INTEGER_64; a_quarters_per_minute: REAL_64)
		require
			tempo_positive: a_quarters_per_minute > 0.0
		do
			tempos.extend ([a_offset, a_quarters_per_minute])
		end

invariant
	meter_positive: numerator >= 1 and denominator >= 1

end
