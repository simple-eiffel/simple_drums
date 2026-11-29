note
	description: "One bar of a score: its number, its meter and where it starts and ends, in ticks and in seconds"
	author: "Larry Rix"

class
	DRUM_BAR

create
	make

feature {NONE} -- Initialization

	make (a_number: INTEGER; a_start_tick, a_end_tick: INTEGER_64; a_start_seconds, a_end_seconds: REAL_64; a_numerator, a_denominator: INTEGER)
			-- Bar `a_number' of `a_numerator'/`a_denominator' from `a_start_tick' up to `a_end_tick'.
		require
			number_positive: a_number >= 1
			start_not_negative: a_start_tick >= 0
			has_length: a_end_tick > a_start_tick
			later: a_end_seconds > a_start_seconds
			numerator_positive: a_numerator >= 1
			denominator_positive: a_denominator >= 1
		do
			number := a_number
			start_tick := a_start_tick
			end_tick := a_end_tick
			start_seconds := a_start_seconds
			end_seconds := a_end_seconds
			numerator := a_numerator
			denominator := a_denominator
		ensure
			number_set: number = a_number
			start_set: start_tick = a_start_tick
			end_set: end_tick = a_end_tick
		end

feature -- Access

	number: INTEGER
			-- Which bar, from 1.

	start_tick: INTEGER_64
			-- Its first tick.

	end_tick: INTEGER_64
			-- The tick after its last (the next bar's first).

	start_seconds: REAL_64
			-- When it starts.

	end_seconds: REAL_64
			-- When it ends.

	numerator: INTEGER
			-- Beats in it.

	denominator: INTEGER
			-- The note value of a beat (4: a quarter note).

	has_tick (a_tick: INTEGER_64): BOOLEAN
			-- Does `a_tick' fall in this bar?
		do
			Result := start_tick <= a_tick and a_tick < end_tick
		end

invariant
	has_length: end_tick > start_tick
	later: end_seconds > start_seconds

end
