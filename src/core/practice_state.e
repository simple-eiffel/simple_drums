note
	description: "[
		The practice settings, pure logic with no audio: speed from 25 to 150 percent in steps of 5,
		the ladder 50, 60, 70, 80, 90, 100, an A-B loop in seconds, the count-in, and a tapped tempo.
		The window owns one of these, applies each change to the player through DRUMS_PLAYER_CLIENT,
		and never needs the audio to decide what a key press means.
	]"
	author: "Larry Rix"

class
	PRACTICE_STATE

create
	make

feature {NONE} -- Initialization

	make (a_duration: REAL_64)
			-- Settings for a song `a_duration' seconds long: 100 percent, no loop, a 4-beat count-in before each pass.
		require
			duration_positive: a_duration > 0.0
		do
			duration := a_duration
			speed_percent := 100
			count_in_beats := 4
			count_in_each_pass := True
			create taps.make (Tap_memory)
		ensure
			duration_set: duration = a_duration
			full_speed: speed_percent = 100
			four_beats: count_in_beats = 4
			each_pass: count_in_each_pass
			no_loop: not has_loop
			no_tempo: not has_tempo
		end

feature -- Access

	duration: REAL_64
			-- Length of the song, in seconds.

	speed_percent: INTEGER
			-- Playback speed, 25 to 150 in steps of 5.

	next_ladder_step: INTEGER
			-- The first rung of the ladder above the current speed (the current speed when it is on or above the last rung).
		local
			i: INTEGER
		do
			Result := speed_percent
			from i := Ladder.lower until i > Ladder.upper or Result > speed_percent loop
				if Ladder [i] > speed_percent then
					Result := Ladder [i]
				end
				i := i + 1
			end
		ensure
			not_slower: Result >= speed_percent
			on_the_ladder_or_unchanged: Result = speed_percent or Ladder.has (Result)
			above_when_it_moves: Result /= speed_percent implies Result > speed_percent
			stays_at_the_top: speed_percent >= 100 implies Result = speed_percent
		end

feature -- Speed

	set_speed_percent (a_percent: INTEGER)
			-- Choose a speed.
		require
			valid: is_valid_speed (a_percent)
		do
			speed_percent := a_percent
		ensure
			set: speed_percent = a_percent
		end

	slower
			-- Five percent slower, not below 25.
		do
			speed_percent := (speed_percent - Speed_step).max (Minimum_speed)
		ensure
			clamped: speed_percent >= Minimum_speed
			one_step: speed_percent = (old speed_percent - Speed_step).max (Minimum_speed)
			still_valid: is_valid_speed (speed_percent)
		end

	faster
			-- Five percent faster, not above 150.
		do
			speed_percent := (speed_percent + Speed_step).min (Maximum_speed)
		ensure
			clamped: speed_percent <= Maximum_speed
			one_step: speed_percent = (old speed_percent + Speed_step).min (Maximum_speed)
			still_valid: is_valid_speed (speed_percent)
		end

	climb_ladder
			-- Go to the next rung of the ladder above the current speed; stay at 100 or above.
		do
			speed_percent := next_ladder_step
		ensure
			moved: speed_percent = old next_ladder_step
		end

	is_valid_speed (a_percent: INTEGER): BOOLEAN
			-- Is `a_percent' one of 25, 30, ..., 150?
		do
			Result := a_percent >= Minimum_speed and a_percent <= Maximum_speed and a_percent \\ Speed_step = 0
		ensure
			definition: Result = (a_percent >= 25 and a_percent <= 150 and a_percent \\ 5 = 0)
		end

feature -- Loop

	has_loop: BOOLEAN
			-- Are both ends of a loop set?
		do
			Result := has_loop_a and has_loop_b
		end

	loop_a: REAL_64
			-- Loop start, in seconds.

	loop_b: REAL_64
			-- Loop end, in seconds.

	has_loop_a, has_loop_b: BOOLEAN
			-- Has this end been set?

	is_valid_loop (a_a, a_b: REAL_64): BOOLEAN
			-- Is `a_a' to `a_b' a loop: inside the song, A before B by at least 0.25 seconds?
		do
			Result := a_a >= 0.0 and a_b <= duration and a_b - a_a >= Minimum_loop_seconds
		ensure
			definition: Result = (a_a >= 0.0 and a_b <= duration and a_b - a_a >= 0.25)
		end

	set_loop_a (a_seconds: REAL_64)
			-- Put the loop start at `a_seconds'. When B is already set, A must be at least 0.25 seconds before it.
		require
			inside_song: a_seconds >= 0.0 and a_seconds <= duration
			before_b: has_loop_b implies is_valid_loop (a_seconds, loop_b)
		do
			loop_a := a_seconds
			has_loop_a := True
		ensure
			set: loop_a = a_seconds and has_loop_a
			b_kept: has_loop_b = old has_loop_b and loop_b = old loop_b
		end

	set_loop_b (a_seconds: REAL_64)
			-- Put the loop end at `a_seconds'. When A is already set, B must be at least 0.25 seconds after it.
		require
			inside_song: a_seconds >= 0.0 and a_seconds <= duration
			after_a: has_loop_a implies is_valid_loop (loop_a, a_seconds)
		do
			loop_b := a_seconds
			has_loop_b := True
		ensure
			set: loop_b = a_seconds and has_loop_b
			a_kept: has_loop_a = old has_loop_a and loop_a = old loop_a
		end

	clear_loop
			-- Forget both ends.
		do
			has_loop_a := False
			has_loop_b := False
			loop_a := 0.0
			loop_b := 0.0
		ensure
			no_loop: not has_loop and not has_loop_a and not has_loop_b
		end

feature -- Count-in

	count_in_beats: INTEGER
			-- Clicks before a pass: 0 (off) to 8; the default is 4.

	count_in_each_pass: BOOLEAN
			-- Count in before every pass of the loop (True), or only when play starts at the loop start (False)?

	set_count_in_beats (a_beats: INTEGER)
			-- Choose the number of count-in clicks; 0 turns the count-in off.
		require
			valid: a_beats >= 0 and a_beats <= Maximum_count_in
		do
			count_in_beats := a_beats
		ensure
			set: count_in_beats = a_beats
		end

	set_count_in_each_pass (a_on: BOOLEAN)
			-- Choose whether every pass is counted in.
		do
			count_in_each_pass := a_on
		ensure
			set: count_in_each_pass = a_on
		end

feature -- Tapped tempo

	tap (a_time: REAL_64)
			-- The player tapped the beat at `a_time' seconds on any steady clock. A gap of more than 2 seconds since the
			-- last tap starts over; only the last 8 taps count.
		require
			time_not_negative: a_time >= 0.0
			time_moves_on: tap_count > 0 implies a_time >= last_tap_time
		do
			if taps.count > 0 and then a_time - taps.last > Tap_gap_seconds then
				taps.wipe_out
			end
			if taps.count = Tap_memory then
				taps.start
				taps.remove
			end
			taps.extend (a_time)
		ensure
			kept: tap_count >= 1 and tap_count <= Tap_memory
			latest: last_tap_time = a_time
		end

	tap_count: INTEGER
			-- Taps kept (at most 8).
		do
			Result := taps.count
		ensure
			bounded: Result >= 0 and Result <= Tap_memory
		end

	last_tap_time: REAL_64
			-- The time of the latest tap.
		require
			tapped: tap_count > 0
		do
			Result := taps.last
		end

	has_tempo: BOOLEAN
			-- Does the current run of steady taps hold at least two taps (one interval)?
		do
			Result := steady_run.count >= 2
		ensure
			definition: Result = (steady_run.count >= 2)
		end

	tempo_bpm: REAL_64
			-- Beats per minute from a least-squares line through the steady run of the last taps (up to 8): tap time
			-- against tap index, the slope being the beat interval. The run is found first (see `steady_run').
		require
			known: has_tempo
		local
			l_run: ARRAYED_LIST [REAL_64]
			i, n: INTEGER
			l_mean_index, l_mean_time, l_top, l_bottom, l_slope: REAL_64
		do
			l_run := steady_run
			n := l_run.count
			l_mean_index := (n - 1) / 2.0
			from i := 1 until i > n loop
				l_mean_time := l_mean_time + l_run.i_th (i)
				i := i + 1
			end
			l_mean_time := l_mean_time / n
			from i := 1 until i > n loop
				l_top := l_top + (i - 1 - l_mean_index) * (l_run.i_th (i) - l_mean_time)
				l_bottom := l_bottom + (i - 1 - l_mean_index) * (i - 1 - l_mean_index)
				i := i + 1
			end
			l_slope := l_top / l_bottom
			Result := 60.0 / l_slope
		ensure
			positive: Result > 0.0
		end

	steady_run: ARRAYED_LIST [REAL_64]
			-- The taps the tempo is read from. Take the median of the intervals between the kept taps. Walk the taps: a tap
			-- less than 75 percent of the median after the last accepted tap is a doubled tap and is dropped; a tap more
			-- than 125 percent of the median after it means a missed tap, and the run restarts at that tap. The longest
			-- run wins (the latest, among equals).
		local
			l_sorted: ARRAYED_LIST [REAL_64]
			l_current, l_best: ARRAYED_LIST [REAL_64]
			i, j, n: INTEGER
			l_swap, l_median, l_gap: REAL_64
		do
			create l_best.make (Tap_memory)
			if taps.count >= 2 then
				create l_sorted.make (Tap_memory)
				from i := 2 until i > taps.count loop
					l_sorted.extend (taps.i_th (i) - taps.i_th (i - 1))
					i := i + 1
				end
				n := l_sorted.count
				from i := 1 until i >= n loop
					from j := i + 1 until j > n loop
						if l_sorted.i_th (j) < l_sorted.i_th (i) then
							l_swap := l_sorted.i_th (i)
							l_sorted.put_i_th (l_sorted.i_th (j), i)
							l_sorted.put_i_th (l_swap, j)
						end
						j := j + 1
					end
					i := i + 1
				end
				if n \\ 2 = 1 then
					l_median := l_sorted.i_th ((n + 1) // 2)
				else
					l_median := (l_sorted.i_th (n // 2) + l_sorted.i_th (n // 2 + 1)) / 2.0
				end
				create l_current.make (Tap_memory)
				l_current.extend (taps.first)
				from i := 2 until i > taps.count loop
					l_gap := taps.i_th (i) - l_current.last
					if l_gap < 0.75 * l_median then
						do_nothing
					elseif l_gap > 1.25 * l_median then
						if l_current.count >= l_best.count then
							l_best := l_current
						end
						create l_current.make (Tap_memory)
						l_current.extend (taps.i_th (i))
					else
						l_current.extend (taps.i_th (i))
					end
					i := i + 1
				end
				if l_current.count >= l_best.count then
					l_best := l_current
				end
			end
			Result := l_best
		ensure
			at_most_the_taps: Result.count <= taps.count
		end

	forget_taps
			-- Start the tempo over.
		do
			taps.wipe_out
		ensure
			no_tempo: not has_tempo and tap_count = 0
		end

	count_in_tempo: REAL_64
			-- The tempo the count-in uses: the tapped tempo (kept between 20 and 400) or 120 when nothing was tapped.
		do
			if has_tempo then
				Result := tempo_bpm.max (20.0).min (400.0)
			else
				Result := Default_tempo
			end
		ensure
			in_range: Result >= 20.0 and Result <= 400.0
			default_when_untapped: not has_tempo implies Result = 120.0
		end

feature -- Constants

	Minimum_speed: INTEGER = 25
	Maximum_speed: INTEGER = 150
	Speed_step: INTEGER = 5
	Maximum_count_in: INTEGER = 8
	Minimum_loop_seconds: REAL_64 = 0.25
	Default_tempo: REAL_64 = 120.0
	Tap_gap_seconds: REAL_64 = 2.0
	Tap_memory: INTEGER = 8

	Ladder: ARRAY [INTEGER]
			-- The rungs of the stepwise ladder.
		once
			Result := <<50, 60, 70, 80, 90, 100>>
		ensure
			six_rungs: Result.count = 6
		end

feature {NONE} -- Implementation

	taps: ARRAYED_LIST [REAL_64]
			-- The kept tap times, oldest first.

invariant
	speed_valid: is_valid_speed (speed_percent)
	count_in_valid: count_in_beats >= 0 and count_in_beats <= Maximum_count_in
	loop_valid: has_loop implies is_valid_loop (loop_a, loop_b)
	taps_bounded: taps.count <= Tap_memory
	duration_positive: duration > 0.0

end
