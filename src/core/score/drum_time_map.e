note
	description: "[
		Score ticks to seconds and back: points (tick, seconds), each with the seconds per
		tick that hold from it to the next point (and past the last one). A MIDI file adds a
		point at every tempo change (`extend_tempo'); beat tracking adds one at every beat
		(`extend_beat'), which fixes the pace of the stretch before it. Time never jumps:
		each point lies where the pace before it leads.
	]"
	author: "Larry Rix"

class
	DRUM_TIME_MAP

create
	make

feature {NONE} -- Initialization

	make (a_ticks_per_quarter: INTEGER; a_seconds_per_quarter: REAL_64)
			-- A map starting at tick 0, second 0, at `a_seconds_per_quarter'.
		require
			ticks_positive: a_ticks_per_quarter >= 1
			pace_positive: a_seconds_per_quarter > 0.0
		do
			ticks_per_quarter := a_ticks_per_quarter
			create ticks.make (16)
			create seconds.make (16)
			create paces.make (16)
			ticks.extend (0)
			seconds.extend (0.0)
			paces.extend (a_seconds_per_quarter / a_ticks_per_quarter)
		ensure
			ticks_set: ticks_per_quarter = a_ticks_per_quarter
			one_point: point_count = 1
		end

feature -- Access

	ticks_per_quarter: INTEGER
			-- Ticks in a quarter note.

	point_count: INTEGER
			-- How many points.
		do
			Result := ticks.count
		end

	last_tick: INTEGER_64
			-- The tick of the last point.
		do
			Result := ticks.last
		end

	last_seconds: REAL_64
			-- When the last point is.
		do
			Result := seconds.last
		end

	seconds_at (a_tick: REAL_64): REAL_64
			-- The time of `a_tick' (it may have a fraction).
		require
			not_negative: a_tick >= 0.0
		local
			i: INTEGER
		do
			i := point_before_tick (a_tick)
			Result := seconds [i] + (a_tick - ticks [i]) * paces [i]
		ensure
			not_negative: Result >= 0.0
		end

	tick_at (a_seconds: REAL_64): REAL_64
			-- The tick, with its fraction, at `a_seconds'.
		require
			not_negative: a_seconds >= 0.0
		local
			i, l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := seconds.count
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high + 1) // 2
				if seconds [l_mid] <= a_seconds then
					l_low := l_mid
				else
					l_high := l_mid - 1
				end
			end
			i := l_low
			Result := ticks [i] + (a_seconds - seconds [i]) / paces [i]
		ensure
			not_negative: Result >= 0.0
		end

	seconds_per_quarter_at (a_tick: REAL_64): REAL_64
			-- The pace in force at `a_tick', in seconds a quarter note.
		require
			not_negative: a_tick >= 0.0
		do
			Result := paces [point_before_tick (a_tick)] * ticks_per_quarter
		ensure
			positive: Result > 0.0
		end

	point_tick (i: INTEGER): INTEGER_64
			-- The tick of point `i', where a pace begins.
		require
			valid_point: i >= 1 and i <= point_count
		do
			Result := ticks [i]
		end

feature -- Element change

	extend_tempo (a_tick: INTEGER_64; a_seconds_per_quarter: REAL_64)
			-- From `a_tick' on, a quarter note lasts `a_seconds_per_quarter'.
		require
			after_the_last: a_tick > last_tick
			pace_positive: a_seconds_per_quarter > 0.0
		do
			seconds.extend (seconds.last + (a_tick - ticks.last) * paces.last)
			ticks.extend (a_tick)
			paces.extend (a_seconds_per_quarter / ticks_per_quarter)
		ensure
			one_more: point_count = old point_count + 1
			pace_set: (seconds_per_quarter_at (a_tick) - a_seconds_per_quarter).abs <= 1.0e-12 * a_seconds_per_quarter
		end

	set_first_tempo (a_seconds_per_quarter: REAL_64)
			-- Make the pace from tick 0 `a_seconds_per_quarter'.
		require
			only_one_point: point_count = 1
			pace_positive: a_seconds_per_quarter > 0.0
		do
			paces [1] := a_seconds_per_quarter / ticks_per_quarter
		end

	extend_beat (a_tick: INTEGER_64; a_seconds: REAL_64)
			-- `a_tick' falls at `a_seconds': the pace since the last point is what gets
			-- there, and it holds on past this point until the next.
		require
			after_the_last: a_tick > last_tick
			later: a_seconds > last_seconds
		do
			paces [paces.count] := (a_seconds - seconds.last) / (a_tick - ticks.last)
			ticks.extend (a_tick)
			seconds.extend (a_seconds)
			paces.extend (paces.last)
		ensure
			one_more: point_count = old point_count + 1
			lands: (seconds_at (a_tick) - a_seconds).abs <= 1.0e-9
		end

feature {NONE} -- Implementation

	ticks: ARRAYED_LIST [INTEGER_64]
			-- Where each point is.

	seconds: ARRAYED_LIST [REAL_64]
			-- When each point is.

	paces: ARRAYED_LIST [REAL_64]
			-- Seconds per tick from each point on.

	point_before_tick (a_tick: REAL_64): INTEGER
			-- The last point at or before `a_tick'.
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := ticks.count
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high + 1) // 2
				if ticks [l_mid] <= a_tick then
					l_low := l_mid
				else
					l_high := l_mid - 1
				end
			end
			Result := l_low
		ensure
			valid: Result >= 1 and Result <= point_count
		end

invariant
	parallel: ticks.count = seconds.count and seconds.count = paces.count
	starts_at_zero: ticks.first = 0 and seconds.first = 0.0
	paces_positive: paces.last > 0.0

end
