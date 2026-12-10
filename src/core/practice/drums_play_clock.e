note
	description: "[
		Song time for a hit on the kit (step 4c). A MIDI message carries the time it came on
		{MIDI_INPUT}.clock; the player says where in the song it is, a little unevenly, since the
		audio goes out in blocks. The window tells this clock each pair it sees (`observe': clock
		now, song position now), and the clock fits a straight line through the last Fit_count of
		them, so a hit's song time is read off the line, not off the latest uneven position:

			song time = the line at the hit's arrival - lateness x speed / 100

		`lateness' is how late a hit reaches us after the drummer means it, as heard (the sound
		card's output and the kit's own delay, found by `calibrate' from a pass played to the
		click). A position off the line by more than Jump_seconds (a seek, a loop back to A, a
		pause) starts the line again.
	]"
	author: "Larry Rix"

class
	DRUMS_PLAY_CLOCK

create
	make

feature {NONE} -- Initialization

	make (a_speed_percent: INTEGER)
			-- A clock for playing at `a_speed_percent', no lateness, nothing seen yet.
		require
			valid_speed: (create {PRACTICE_STATE}.make (1.0)).is_valid_speed (a_speed_percent)
		do
			speed_percent := a_speed_percent
			create clocks.make (Fit_count)
			create songs.make (Fit_count)
		ensure
			speed_set: speed_percent = a_speed_percent
			not_ready: not is_ready
		end

feature -- Access

	speed_percent: INTEGER
			-- How fast the song plays.

	lateness: REAL_64
			-- Seconds, as heard, between the drummer's hit and its arrival.

	observation_count: INTEGER
			-- How many pairs the line is fitted through.
		do
			Result := clocks.count
		end

	song_seconds (a_clock: REAL_64): REAL_64
			-- The song time the drummer meant by a hit that came at `a_clock'.
		require
			ready: is_ready
		do
			Result := line_at (a_clock) - lateness * speed_percent / 100.0
		end

	rate: REAL_64
			-- Song seconds per clock second the line has found (about speed / 100).
		require
			ready: is_ready
		do
			Result := slope
		end

feature -- Status report

	is_ready: BOOLEAN
			-- Has it seen enough to place a hit?
		do
			Result := clocks.count >= 2
		end

feature -- Element change

	observe (a_clock, a_song_seconds: REAL_64)
			-- At `a_clock' the player was at `a_song_seconds'.
		do
			if not clocks.is_empty and then (a_clock <= clocks.last
				or else (is_ready and then (line_at (a_clock) - a_song_seconds).abs > Jump_seconds)
				or else (not is_ready and then ((a_song_seconds - songs.last) - (a_clock - clocks.last) * speed_percent / 100.0).abs > Jump_seconds))
			then
				restart
			end
			if clocks.count = Fit_count then
				clocks.start
				clocks.remove
				songs.start
				songs.remove
			end
			clocks.extend (a_clock)
			songs.extend (a_song_seconds)
			fit
		ensure
			kept: observation_count >= 1 and observation_count <= Fit_count
		end

	set_speed_percent (a_speed_percent: INTEGER)
			-- Play at `a_speed_percent' from now on (the line starts again).
		require
			valid_speed: (create {PRACTICE_STATE}.make (1.0)).is_valid_speed (a_speed_percent)
		do
			speed_percent := a_speed_percent
			restart
		ensure
			speed_set: speed_percent = a_speed_percent
			not_ready: not is_ready
		end

	set_lateness (a_seconds: REAL_64)
			-- Hits arrive `a_seconds' late, as heard.
		require
			sensible: a_seconds.abs <= Maximum_lateness
		do
			lateness := a_seconds
		ensure
			set: lateness = a_seconds
		end

	calibrate (a_grader: DRUMS_GRADER)
			-- Take the lateness from a pass played to the click: its mean offset, added to the
			-- lateness the pass was placed with, when at least Calibration_hits hits were taken.
		local
			l_new: REAL_64
		do
			if a_grader.good_count + a_grader.fair_count >= Calibration_hits then
				l_new := lateness + a_grader.mean_offset_ms / 1000.0
				if l_new.abs <= Maximum_lateness then
					lateness := l_new
				end
			end
		end

	restart
			-- Forget the line (a seek, a loop back, a pause).
		do
			clocks.wipe_out
			songs.wipe_out
			slope := 0.0
			intercept := 0.0
		ensure
			not_ready: not is_ready
		end

feature -- Constants

	Fit_count: INTEGER = 32
			-- Pairs the line goes through (about a second at a 30-millisecond timer).

	Jump_seconds: REAL_64 = 0.1
			-- A position this far off the line is a jump.

	Maximum_lateness: REAL_64 = 0.5
			-- No lateness is larger than this.

	Calibration_hits: INTEGER = 8
			-- Hits a calibration pass needs.

feature {NONE} -- Implementation

	clocks, songs: ARRAYED_LIST [REAL_64]
			-- The pairs seen, oldest first.

	slope, intercept: REAL_64
			-- The line: song = intercept + slope x (clock - first clock).

	line_at (a_clock: REAL_64): REAL_64
			-- The line's song time at `a_clock'.
		require
			ready: is_ready
		do
			Result := intercept + slope * (a_clock - clocks.first)
		end

	fit
			-- Least squares through the pairs; with one pair, the speed's own slope.
		local
			i, n: INTEGER
			l_x, l_y, l_mean_x, l_mean_y, l_xx, l_xy: REAL_64
		do
			n := clocks.count
			if n = 1 then
				slope := speed_percent / 100.0
				intercept := songs.first
			else
				from i := 1 until i > n loop
					l_mean_x := l_mean_x + (clocks [i] - clocks.first)
					l_mean_y := l_mean_y + songs [i]
					i := i + 1
				end
				l_mean_x := l_mean_x / n
				l_mean_y := l_mean_y / n
				from i := 1 until i > n loop
					l_x := clocks [i] - clocks.first - l_mean_x
					l_y := songs [i] - l_mean_y
					l_xx := l_xx + l_x * l_x
					l_xy := l_xy + l_x * l_y
					i := i + 1
				end
				if l_xx > 0.0 then
					slope := l_xy / l_xx
				else
					slope := speed_percent / 100.0
				end
				intercept := l_mean_y - slope * l_mean_x
			end
		end

invariant
	side_by_side: clocks.count = songs.count
	bounded: clocks.count <= Fit_count
	sensible_lateness: lateness.abs <= Maximum_lateness

end
