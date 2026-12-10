note
	description: "[
		Grades one pass of a loop as it is played (step 4a): the hits the score asks for between two
		times, and the hits the drummer plays, matched as they come. A played hit takes the nearest
		hit not yet taken on the same drum within Fair_ms; its offset is measured as heard, so at 50
		percent speed a hit 10 milliseconds late in the song is 20 milliseconds late to the ear.
		Within Good_ms it is good (one point), within Fair_ms fair (half a point); a played hit that
		takes nothing is extra, and a hit the score asks for that nothing took is missed.

			score = 100 x (good + fair / 2) / (asked for + extra), rounded

		The same drum: the same voice, or both hi-hat played by hand (open and closed), both rides
		(bow and bell), or both crashes (crash, crash 2, china, splash), since a transcribed part
		knows one crash and a kit may have two.
	]"
	author: "Larry Rix"

class
	DRUMS_GRADER

create
	make

feature {NONE} -- Initialization

	make (a_score: DRUM_SCORE; a_from, a_to: REAL_64; a_speed_percent: INTEGER)
			-- Grade the hits of `a_score' from `a_from' up to `a_to' seconds, played at `a_speed_percent'.
		require
			in_order: a_from >= 0.0 and a_to > a_from
			valid_speed: (create {PRACTICE_STATE}.make (1.0)).is_valid_speed (a_speed_percent)
		local
			i: INTEGER
		do
			from_seconds := a_from
			to_seconds := a_to
			speed_percent := a_speed_percent
			create expected.make (64)
			from i := 1 until i > a_score.hit_count loop
				if a_score.hit (i).seconds >= a_from and a_score.hit (i).seconds < a_to then
					expected.extend (a_score.hit (i))
				end
				i := i + 1
			end
			create offsets.make_filled (0.0, 1, expected.count.max (1))
			create taken.make_filled (False, 1, expected.count.max (1))
		ensure
			range_set: from_seconds = a_from and to_seconds = a_to
			speed_set: speed_percent = a_speed_percent
			nothing_played: played_count = 0 and score_percent = (expected_count = 0).to_integer * 100
		end

feature -- Access

	from_seconds, to_seconds: REAL_64
			-- The stretch of the song graded.

	speed_percent: INTEGER
			-- How fast it is played.

	expected_count: INTEGER
			-- How many hits the score asks for.
		do
			Result := expected.count
		end

	expected_hit (i: INTEGER): DRUM_HIT
			-- The `i'-th of them.
		require
			valid_index: i >= 1 and i <= expected_count
		do
			Result := expected [i]
		end

	is_taken (i: INTEGER): BOOLEAN
			-- Has a played hit taken the `i'-th?
		require
			valid_index: i >= 1 and i <= expected_count
		do
			Result := taken [i]
		end

	offset_ms (i: INTEGER): REAL_64
			-- How late, as heard, the hit that took the `i'-th was (negative when early).
		require
			valid_index: i >= 1 and i <= expected_count
			taken: is_taken (i)
		do
			Result := offsets [i]
		end

	played_count, good_count, fair_count, extra_count: INTEGER
			-- Hits played; good, fair and extra among them.

	missed_count: INTEGER
			-- Hits asked for that nothing took.
		do
			Result := expected_count - good_count - fair_count
		ensure
			definition: Result = expected_count - good_count - fair_count
		end

	last_grade: INTEGER
			-- What the last played hit was: Good, Fair or Extra (0 before any).

	last_index: INTEGER
			-- Which hit asked for it took (0 when extra or before any).

	mean_offset_ms: REAL_64
			-- The mean offset of the hits taken (0 when none): above 0 the drummer drags, below 0 rushes.
		local
			i, l_count: INTEGER
		do
			from i := 1 until i > expected_count loop
				if taken [i] then
					Result := Result + offsets [i]
					l_count := l_count + 1
				end
				i := i + 1
			end
			if l_count > 0 then
				Result := Result / l_count
			end
		end

	score_percent: INTEGER
			-- 100 x (good + fair / 2) / (asked for + extra), rounded; 100 when nothing was asked for or played.
		do
			if expected_count + extra_count = 0 then
				Result := 100
			else
				Result := ((200 * good_count + 100 * fair_count) / (2 * (expected_count + extra_count))).rounded
			end
		ensure
			in_range: Result >= 0 and Result <= 100
		end

feature -- Status report

	is_same_drum (a_asked, a_played: INTEGER): BOOLEAN
			-- Does `a_played' count for `a_asked'?
		require
			valid: (create {DRUM_VOICE}).is_valid (a_asked) and (create {DRUM_VOICE}).is_valid (a_played)
		do
			Result := a_asked = a_played or else group_of (a_asked) /= 0 and group_of (a_asked) = group_of (a_played)
		ensure
			itself: a_asked = a_played implies Result
		end

feature -- Element change

	play (a_seconds: REAL_64; a_voice: INTEGER)
			-- The drummer hit `a_voice' at `a_seconds' in the song.
		require
			valid_voice: (create {DRUM_VOICE}).is_valid (a_voice)
		local
			i, l_best: INTEGER
			l_offset, l_best_offset: REAL_64
		do
			played_count := played_count + 1
			from i := 1 until i > expected_count loop
				if not taken [i] and then is_same_drum (expected [i].voice, a_voice) then
					l_offset := heard_ms (a_seconds - expected [i].seconds)
					if l_offset.abs <= Fair_ms and (l_best = 0 or else l_offset.abs < l_best_offset.abs) then
						l_best := i
						l_best_offset := l_offset
					end
				end
				i := i + 1
			end
			last_index := l_best
			if l_best = 0 then
				extra_count := extra_count + 1
				last_grade := Extra
			else
				taken [l_best] := True
				offsets [l_best] := l_best_offset
				if l_best_offset.abs <= Good_ms then
					good_count := good_count + 1
					last_grade := Good
				else
					fair_count := fair_count + 1
					last_grade := Fair
				end
			end
		ensure
			one_more: played_count = old played_count + 1
			counted_once: good_count + fair_count + extra_count = old (good_count + fair_count + extra_count) + 1
			graded: last_grade = Good or last_grade = Fair or last_grade = Extra
		end

feature -- Constants

	Good, Fair, Extra: INTEGER = unique
			-- Grades of a played hit.

	Good_ms: REAL_64 = 30.0
			-- Within this, as heard, a hit is good.

	Fair_ms: REAL_64 = 70.0
			-- Within this it is fair; beyond it, it takes nothing.

feature {NONE} -- Implementation

	expected: ARRAYED_LIST [DRUM_HIT]
			-- The hits asked for, in time order.

	offsets: ARRAY [REAL_64]
			-- The offset of the hit that took each.

	taken: ARRAY [BOOLEAN]
			-- Which have been taken.

	heard_ms (a_song_seconds: REAL_64): REAL_64
			-- `a_song_seconds' of the song as milliseconds heard at `speed_percent'.
		do
			Result := a_song_seconds * 100_000.0 / speed_percent
		end

	group_of (a_voice: INTEGER): INTEGER
			-- The family `a_voice' counts in (0 when it counts only as itself).
		do
			inspect a_voice
			when {DRUM_VOICE}.Hi_hat_open, {DRUM_VOICE}.Hi_hat_closed then
				Result := 1
			when {DRUM_VOICE}.Ride, {DRUM_VOICE}.Ride_bell then
				Result := 2
			when {DRUM_VOICE}.Crash, {DRUM_VOICE}.Crash_2, {DRUM_VOICE}.China, {DRUM_VOICE}.Splash then
				Result := 3
			else
			end
		end

invariant
	counts_add_up: good_count + fair_count + extra_count = played_count
	not_more_than_asked: good_count + fair_count <= expected_count
	sides: offsets.count = taken.count and taken.count >= expected_count

end
