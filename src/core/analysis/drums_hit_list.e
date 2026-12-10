note
	description: "[
		The drum hits found in a recording (step 3e), in time order: for each one when (seconds from the
		song's start), which drum ({DRUM_VOICE}) and how hard (1 to 127). Three plain lists side by side,
		so they can be copied from one processor to another.
	]"
	author: "Larry Rix"

class
	DRUMS_HIT_LIST

create
	make,
	make_from_score

feature {NONE} -- Initialization

	make (a_capacity: INTEGER)
			-- No hits, with room for `a_capacity'.
		require
			capacity_not_negative: a_capacity >= 0
		do
			create seconds.make (a_capacity)
			create voices.make (a_capacity)
			create velocities.make (a_capacity)
		ensure
			empty: count = 0
		end

	make_from_score (a_score: DRUM_SCORE)
			-- The hits of `a_score' (a hit a hair earlier in seconds than the one before, at the same tick,
			-- takes that one's time).
		local
			l_seconds: REAL_64
		do
			make (a_score.hit_count)
			across a_score as ic loop
				l_seconds := ic.seconds.max (l_seconds)
				extend (l_seconds, ic.voice, ic.velocity)
			end
		ensure
			all_of_them: count = a_score.hit_count
		end

feature -- Access

	seconds: ARRAYED_LIST [REAL_64]
			-- When each hit is.

	voices: ARRAYED_LIST [INTEGER]
			-- Which drum each hit is on.

	velocities: ARRAYED_LIST [INTEGER]
			-- How hard each hit is.

	count: INTEGER
			-- How many hits.
		do
			Result := seconds.count
		end

	count_of_voice (a_voice: INTEGER): INTEGER
			-- How many hits are on `a_voice'.
		do
			across voices as ic loop
				if ic = a_voice then
					Result := Result + 1
				end
			end
		ensure
			in_range: Result >= 0 and Result <= count
		end

	seconds_of_voice (a_voice: INTEGER): ARRAYED_LIST [REAL_64]
			-- When the hits on `a_voice' are.
		local
			i: INTEGER
		do
			create Result.make (count)
			from i := 1 until i > count loop
				if voices [i] = a_voice then
					Result.extend (seconds [i])
				end
				i := i + 1
			end
		ensure
			as_counted: Result.count = count_of_voice (a_voice)
		end

feature -- Status report

	is_valid_hit (a_seconds: REAL_64; a_voice, a_velocity: INTEGER): BOOLEAN
			-- Can a hit like this follow the ones here?
		do
			Result := a_seconds >= 0.0 and (count = 0 or else a_seconds >= seconds.last)
				and (create {DRUM_VOICE}).is_valid (a_voice) and a_velocity >= 1 and a_velocity <= 127
		end

feature -- Element change

	extend (a_seconds: REAL_64; a_voice, a_velocity: INTEGER)
			-- Add a hit after the others.
		require
			valid: is_valid_hit (a_seconds, a_voice, a_velocity)
		do
			seconds.extend (a_seconds)
			voices.extend (a_voice)
			velocities.extend (a_velocity)
		ensure
			one_more: count = old count + 1
		end

invariant
	side_by_side: seconds.count = voices.count and voices.count = velocities.count

end
