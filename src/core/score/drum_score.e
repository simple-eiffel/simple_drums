note
	description: "[
		A drum part: bars that follow each other from tick 0, and hits in tick order, each
		inside a bar. One time map turns ticks into seconds for every view and for playback.
		Bars come first (`extend_bar'), then hits (`extend_hit').
	]"
	author: "Larry Rix"

class
	DRUM_SCORE

inherit
	ITERABLE [DRUM_HIT]

create
	make

feature {NONE} -- Initialization

	make (a_title: READABLE_STRING_GENERAL; a_time_map: DRUM_TIME_MAP)
			-- An empty score called `a_title', timed by `a_time_map'.
		do
			title := a_title.as_string_32
			time_map := a_time_map
			create hit_items.make (512)
			create bar_items.make (64)
		ensure
			time_map_set: time_map = a_time_map
			empty: hit_count = 0 and bar_count = 0
		end

feature -- Access

	title: STRING_32
			-- What the part is called.

	time_map: DRUM_TIME_MAP
			-- Ticks to seconds.

	ticks_per_quarter: INTEGER
			-- Ticks in a quarter note.
		do
			Result := time_map.ticks_per_quarter
		end

	hit_count: INTEGER
			-- How many hits.
		do
			Result := hit_items.count
		end

	hit (i: INTEGER): DRUM_HIT
			-- The `i'-th hit in time order.
		require
			valid_index: i >= 1 and i <= hit_count
		do
			Result := hit_items [i]
		end

	bar_count: INTEGER
			-- How many bars.
		do
			Result := bar_items.count
		end

	bar (i: INTEGER): DRUM_BAR
			-- The `i'-th bar.
		require
			valid_index: i >= 1 and i <= bar_count
		do
			Result := bar_items [i]
		end

	end_tick: INTEGER_64
			-- Where the last bar ends (0 when there are no bars).
		do
			if not bar_items.is_empty then
				Result := bar_items.last.end_tick
			end
		end

	duration: REAL_64
			-- When the last bar ends, in seconds.
		do
			if not bar_items.is_empty then
				Result := bar_items.last.end_seconds
			end
		end

	bar_at_tick (a_tick: INTEGER_64): INTEGER
			-- The number of the bar holding `a_tick'.
		require
			has_bars: bar_count > 0
			inside: a_tick >= 0 and a_tick < end_tick
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := bar_items.count
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high + 1) // 2
				if bar_items [l_mid].start_tick <= a_tick then
					l_low := l_mid
				else
					l_high := l_mid - 1
				end
			end
			Result := l_low
		ensure
			holds_it: bar (Result).has_tick (a_tick)
		end

	nearest_bar_line (a_seconds: REAL_64): REAL_64
			-- The bar line (a bar's start, or the last bar's end) nearest `a_seconds'.
		require
			has_bars: bar_count > 0
		local
			l_bar: DRUM_BAR
		do
			l_bar := bar (bar_at_seconds (a_seconds.max (0.0)))
			if (a_seconds - l_bar.start_seconds).abs <= (l_bar.end_seconds - a_seconds).abs then
				Result := l_bar.start_seconds
			else
				Result := l_bar.end_seconds
			end
		ensure
			a_line: across 1 |..| bar_count as ic some bar (ic).start_seconds = Result or bar (ic).end_seconds = Result end
		end

	bar_line_after (a_seconds: REAL_64): REAL_64
			-- The first bar line later than `a_seconds' (the last bar's end when none is).
		require
			has_bars: bar_count > 0
		local
			l_bar: DRUM_BAR
		do
			l_bar := bar (bar_at_seconds (a_seconds.max (0.0)))
			if l_bar.start_seconds > a_seconds then
				Result := l_bar.start_seconds
			else
				Result := l_bar.end_seconds
			end
		ensure
			later_or_last: Result > a_seconds or Result = bar (bar_count).end_seconds
		end

	bar_at_seconds (a_seconds: REAL_64): INTEGER
			-- The number of the bar playing at `a_seconds' (the last bar after the end).
		require
			has_bars: bar_count > 0
			not_negative: a_seconds >= 0.0
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := bar_items.count
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high + 1) // 2
				if bar_items [l_mid].start_seconds <= a_seconds then
					l_low := l_mid
				else
					l_high := l_mid - 1
				end
			end
			Result := l_low
		ensure
			valid: Result >= 1 and Result <= bar_count
		end

	first_hit_from (a_seconds: REAL_64): INTEGER
			-- The index of the first hit at or after `a_seconds' (`hit_count' + 1 when none).
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := hit_items.count + 1
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high) // 2
				if hit_items [l_mid].seconds < a_seconds then
					l_low := l_mid + 1
				else
					l_high := l_mid
				end
			end
			Result := l_low
		ensure
			in_range: Result >= 1 and Result <= hit_count + 1
			none_missed: Result > 1 implies hit (Result - 1).seconds < a_seconds
		end

	count_of_voice (a_voice: INTEGER): INTEGER
			-- How many hits on `a_voice'.
		do
			across hit_items as ic loop
				if ic.voice = a_voice then
					Result := Result + 1
				end
			end
		end

	new_cursor: INDEXABLE_ITERATION_CURSOR [DRUM_HIT]
			-- The hits in time order.
		do
			Result := hit_items.new_cursor
		end

feature -- Element change

	extend_bar (a_numerator, a_denominator: INTEGER)
			-- Add a bar of `a_numerator'/`a_denominator' after the last.
		require
			numerator_positive: a_numerator >= 1
			denominator_power_of_two: a_denominator = 1 or a_denominator = 2 or a_denominator = 4
				or a_denominator = 8 or a_denominator = 16 or a_denominator = 32
			whole_ticks: (4 * ticks_per_quarter * a_numerator) \\ a_denominator = 0
		local
			l_start, l_end: INTEGER_64
		do
			l_start := end_tick
			l_end := l_start + (4 * ticks_per_quarter * a_numerator) // a_denominator
			bar_items.extend (create {DRUM_BAR}.make (bar_items.count + 1, l_start, l_end,
				time_map.seconds_at (l_start), time_map.seconds_at (l_end), a_numerator, a_denominator))
		ensure
			one_more: bar_count = old bar_count + 1
			follows: bar (bar_count).start_tick = old end_tick
		end

	extend_hit (a_hit: DRUM_HIT)
			-- Add `a_hit' after the others.
		require
			in_time_order: hit_count = 0 or else hit (hit_count).tick <= a_hit.tick
			inside_the_bars: a_hit.tick < end_tick
		do
			hit_items.extend (a_hit)
		ensure
			one_more: hit_count = old hit_count + 1
			last: hit (hit_count) = a_hit
		end

feature {NONE} -- Implementation

	hit_items: ARRAYED_LIST [DRUM_HIT]
			-- The hits.

	bar_items: ARRAYED_LIST [DRUM_BAR]
			-- The bars.

invariant
	first_bar_at_zero: bar_count > 0 implies bar (1).start_tick = 0
	hits_inside: hit_count > 0 implies hit (hit_count).tick < end_tick

end
