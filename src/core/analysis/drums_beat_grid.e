note
	description: "[
		Bars from beats (step 3d): a DRUM_SCORE with no hits whose time map has a point at every beat
		and whose bars run from one downbeat to the next, so the lane view draws the bar lines and a loop
		snaps to them on any recording (step 3e puts the hits in it).

		A beat is a quarter note of Ticks_per_quarter ticks. Tick 0 is second 0, so the time before the
		first beat counts as whole beats at the first beat's pace (at least one); a bar from second 0 up
		to the first downbeat (a pickup) holds them and the beats before that downbeat. After the last
		downbeat, bars of the most usual length follow until the song's end. A song with no downbeats
		gets bars of four beats from its first beat.
	]"
	author: "Larry Rix"

class
	DRUMS_BEAT_GRID

create
	make

feature {NONE} -- Initialization

	make (a_beats, a_downbeats: ARRAYED_LIST [REAL_64]; a_duration: REAL_64)
			-- The grid of a song `a_duration' seconds long with `a_beats' and `a_downbeats' (seconds; each
			-- downbeat one of the beats, as DRUMS_BEAT_TRACKER gives them). Beats that do not come later
			-- than the one before are left out.
		require
			duration_not_negative: a_duration >= 0.0
		do
			create beats.make (a_beats.count)
			across a_beats as ic loop
				if ic >= 0.0 and (beats.is_empty or else ic > beats.last) then
					beats.extend (ic)
				end
			end
			create downbeats.make (a_downbeats.count)
			across a_downbeats as ic loop
				if downbeats.is_empty or else ic > downbeats.last then
					downbeats.extend (ic)
				end
			end
			duration := a_duration
		ensure
			duration_set: duration = a_duration
		end

feature -- Access

	beats: ARRAYED_LIST [REAL_64]
			-- The beats, rising.

	downbeats: ARRAYED_LIST [REAL_64]
			-- The downbeats, rising.

	duration: REAL_64
			-- How long the song is.

	is_usable: BOOLEAN
			-- Are there beats enough for a grid (two at least)?
		do
			Result := beats.count >= 2
		end

	new_score (a_title: READABLE_STRING_GENERAL): DRUM_SCORE
			-- An empty drum part called `a_title' with the bars of the beats, reaching the song's end.
		require
			usable: is_usable
		local
			l_map: DRUM_TIME_MAP
			l_lead, i, l_beat_index, l_previous, l_usual, l_guard: INTEGER
			l_first_gap: REAL_64
			l_downbeat_beats: ARRAYED_LIST [INTEGER]
			l_lengths: HASH_TABLE [INTEGER, INTEGER]
		do
				-- the time map: beat i at tick (lead + i - 1) quarters
			l_first_gap := beats [2] - beats [1]
			if beats [1] > 0.0 then
				l_lead := (beats [1] / l_first_gap).rounded.max (1)
				create l_map.make (Ticks_per_quarter, beats [1] / l_lead)
			else
				create l_map.make (Ticks_per_quarter, l_first_gap)
			end
			from i := 1 until i > beats.count loop
				if l_lead + i - 1 > 0 then
					l_map.extend_beat ((l_lead + i - 1).to_integer_64 * Ticks_per_quarter, beats [i])
				end
				i := i + 1
			end
			create Result.make (a_title, l_map)
				-- which beats start bars: the downbeats, or every fourth beat when there are none
			l_downbeat_beats := downbeat_positions
			if l_downbeat_beats.is_empty then
				from i := 1 until i > beats.count loop
					l_downbeat_beats.extend (i)
					i := i + 4
				end
			end
				-- bars from beat 0 (second 0) to each downbeat, then from downbeat to downbeat
			create l_lengths.make (8)
			l_previous := 0
			across l_downbeat_beats as ic loop
				l_beat_index := l_lead + ic - 1
				if l_beat_index > l_previous then
					Result.extend_bar (l_beat_index - l_previous, 4)
					if l_previous > 0 or l_downbeat_beats.first /= ic then
						l_lengths.force (l_lengths.item (l_beat_index - l_previous) + 1, l_beat_index - l_previous)
					end
					l_previous := l_beat_index
				end
			end
				-- then bars of the most usual length to the end of the song
			l_usual := 4
			across l_lengths as ic loop
				if ic > l_lengths.item (l_usual) or (ic = l_lengths.item (l_usual) and @ic.key < l_usual) then
					l_usual := @ic.key
				end
			end
			from
				l_guard := 0
			until
				(Result.bar_count > 0 and then Result.duration >= duration) or l_guard >= Maximum_tail_bars
			loop
				Result.extend_bar (l_usual, 4)
				l_guard := l_guard + 1
			end
		ensure
			no_hits: Result.hit_count = 0
			has_bars: Result.bar_count >= 1
			titled: Result.title.same_string_general (a_title)
		end

	new_score_with_hits (a_title: READABLE_STRING_GENERAL; a_hits: DRUMS_HIT_LIST): DRUM_SCORE
			-- The drum part called `a_title' with the bars of the beats and the hits `a_hits' in them (step
			-- 3e): each hit keeps its own time in seconds and gets the tick the beats put that time at (the
			-- notation then writes it at the nearest sixteenth or triplet). A hit after the last bar is left out.
		require
			usable: is_usable
		local
			l_tick, l_previous: INTEGER_64
			i: INTEGER
		do
			Result := new_score (a_title)
			from i := 1 until i > a_hits.count loop
				l_tick := Result.time_map.tick_at (a_hits.seconds [i]).rounded_real_64.truncated_to_integer_64.max (l_previous)
				if l_tick < Result.end_tick then
					Result.extend_hit (create {DRUM_HIT}.make (l_tick, a_hits.seconds [i], a_hits.voices [i], a_hits.velocities [i], 0))
					l_previous := l_tick
				end
				i := i + 1
			end
		ensure
			has_bars: Result.bar_count >= 1
			not_more: Result.hit_count <= a_hits.count
			titled: Result.title.same_string_general (a_title)
		end

feature -- Constants

	Ticks_per_quarter: INTEGER = 480
			-- Ticks in a beat.

	Maximum_tail_bars: INTEGER = 10_000
			-- At most this many bars after the last downbeat.

feature {NONE} -- Implementation

	downbeat_positions: ARRAYED_LIST [INTEGER]
			-- For each downbeat, which beat it is (from 1); a downbeat not among the beats takes the nearest.
		local
			l_best, i: INTEGER
			l_distance, l_best_distance: REAL_64
		do
			create Result.make (downbeats.count)
			across downbeats as ic loop
				l_best := 1
				l_best_distance := (beats [1] - ic).abs
				from i := 2 until i > beats.count loop
					l_distance := (beats [i] - ic).abs
					if l_distance < l_best_distance then
						l_best := i
						l_best_distance := l_distance
					end
					i := i + 1
				end
				if Result.is_empty or else l_best > Result.last then
					Result.extend (l_best)
				end
			end
		ensure
			rising: across 2 |..| Result.count as ic all Result [ic] > Result [ic - 1] end
		end

invariant
	beats_rising: across 2 |..| beats.count as ic all beats [ic] > beats [ic - 1] end
	downbeats_rising: across 2 |..| downbeats.count as ic all downbeats [ic] > downbeats [ic - 1] end
	duration_not_negative: duration >= 0.0

end
