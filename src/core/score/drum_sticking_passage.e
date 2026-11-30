note
	description: "[
		A passage of a score where the sticking is a real choice (step 2g): a fill, four or more
		strokes in a row on the snare and toms, one hand at a time, each closer to the next than
		DRUM_STICKING.Run_seconds. Its strokes are hit indices in time order.
	]"
	author: "Larry Rix"

class
	DRUM_STICKING_PASSAGE

create
	make

feature {NONE} -- Initialization

	make (a_strokes: ARRAYED_LIST [INTEGER]; a_start, a_end: REAL_64)
			-- A passage of `a_strokes', from `a_start' to `a_end' seconds.
		require
			enough_strokes: a_strokes.count >= Least_strokes
			valid_indices: across a_strokes as ic all ic >= 1 end
			in_order: a_start <= a_end
		do
			strokes := a_strokes
			start_seconds := a_start
			end_seconds := a_end
		ensure
			strokes_set: strokes = a_strokes
			start_set: start_seconds = a_start
			end_set: end_seconds = a_end
		end

feature -- Access

	strokes: ARRAYED_LIST [INTEGER]
			-- Its hits (indices into the score), one per stroke, in time order.

	count: INTEGER
			-- How many strokes.
		do
			Result := strokes.count
		end

	start_seconds, end_seconds: REAL_64
			-- When its first and last strokes are played.

	has_stroke (i: INTEGER): BOOLEAN
			-- Is hit `i' one of its strokes?
		do
			Result := strokes.has (i)
		end

	contains (a_seconds: REAL_64): BOOLEAN
			-- Is `a_seconds' within the passage, or within `Margin_seconds' of it?
		do
			Result := a_seconds >= start_seconds - Margin_seconds and a_seconds <= end_seconds + Margin_seconds
		end

feature -- Constants

	Least_strokes: INTEGER = 4
			-- The fewest strokes that make a passage (a paradiddle's length).

	Margin_seconds: REAL_64 = 0.5
			-- How near a moment counts as at the passage.

invariant
	enough_strokes: count >= Least_strokes
	in_order: start_seconds <= end_seconds

end
