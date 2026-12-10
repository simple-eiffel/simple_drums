note
	description: "[
		Editing a drum part by hand (step 3f): change a hit's drum or strength, add a hit, remove one,
		and undo. A DRUM_SCORE is never changed; each edit gives a new one (`score'), and the ones before
		are kept for `undo', the last Maximum_undo of them. `last_index' is the hit an edit left in its
		place (to keep it selected): the hit changed or added, the hit an undo touched, or 0.

		A hit added by hand goes on the nearest sixteenth of its bars unless asked not to, and takes its
		seconds from the tick, so the lanes, the notation and an export agree about it.
	]"
	author: "Larry Rix"

class
	DRUMS_SCORE_EDITOR

create
	make

feature {NONE} -- Initialization

	make (a_score: DRUM_SCORE)
			-- Ready to edit `a_score'.
		do
			score := a_score
			original := a_score
			create earlier.make (16)
			create earlier_indexes.make (16)
		ensure
			score_set: score = a_score
			nothing_to_undo: not can_undo
			not_changed: not is_changed
		end

feature -- Access

	score: DRUM_SCORE
			-- The part as edited so far.

	original: DRUM_SCORE
			-- The part editing began with.

	last_index: INTEGER
			-- The hit the last edit or undo left in its place; 0 when none.

	undo_count: INTEGER
			-- How many edits `undo' can take back.
		do
			Result := earlier.count
		end

	edit_count: INTEGER
			-- How many edits were made, less those undone.

feature -- Status report

	can_undo: BOOLEAN
			-- Is there an edit to take back?
		do
			Result := not earlier.is_empty
		end

	is_changed: BOOLEAN
			-- Does `score' differ from `original'?
		do
			Result := score /= original
		end

	is_valid_index (i: INTEGER): BOOLEAN
			-- Is `i' a hit of `score'?
		do
			Result := i >= 1 and i <= score.hit_count
		end

	can_add (a_seconds: REAL_64): BOOLEAN
			-- Can a hit be added at `a_seconds' (inside the bars)?
		do
			Result := a_seconds >= 0.0 and a_seconds < score.duration and score.bar_count > 0
		end

feature -- Editing

	change_voice (i, a_voice: INTEGER)
			-- Put hit `i' on the drum `a_voice'.
		require
			valid_index: is_valid_index (i)
			valid_voice: (create {DRUM_VOICE}).is_valid (a_voice)
		local
			l_hit: DRUM_HIT
		do
			l_hit := score.hit (i)
			if l_hit.voice /= a_voice then
				keep (i)
				score := score.with_hit_replaced (i, create {DRUM_HIT}.make (l_hit.tick, l_hit.seconds, a_voice, l_hit.velocity, 0))
			end
			last_index := i
		ensure
			changed: score.hit (i).voice = a_voice
			same_strength: score.hit (i).velocity = old score.hit (i).velocity
			same_count: score.hit_count = old score.hit_count
			selected: last_index = i
		end

	change_velocity (i, a_velocity: INTEGER)
			-- Make hit `i' `a_velocity' hard.
		require
			valid_index: is_valid_index (i)
			velocity_range: a_velocity >= 1 and a_velocity <= 127
		local
			l_hit: DRUM_HIT
		do
			l_hit := score.hit (i)
			if l_hit.velocity /= a_velocity then
				keep (i)
				score := score.with_hit_replaced (i, create {DRUM_HIT}.make (l_hit.tick, l_hit.seconds, l_hit.voice, a_velocity, l_hit.key))
			end
			last_index := i
		ensure
			changed: score.hit (i).velocity = a_velocity
			same_drum: score.hit (i).voice = old score.hit (i).voice
			same_count: score.hit_count = old score.hit_count
			selected: last_index = i
		end

	remove (i: INTEGER)
			-- Take hit `i' out.
		require
			valid_index: is_valid_index (i)
		do
			keep (i)
			score := score.with_hit_removed (i)
			last_index := 0
		ensure
			one_fewer: score.hit_count = old score.hit_count - 1
			none_selected: last_index = 0
		end

	add (a_seconds: REAL_64; a_voice, a_velocity: INTEGER; a_on_sixteenth: BOOLEAN)
			-- Add a hit on `a_voice', `a_velocity' hard, at `a_seconds': on the nearest sixteenth when
			-- `a_on_sixteenth', else right there.
		require
			can_add: can_add (a_seconds)
			valid_voice: (create {DRUM_VOICE}).is_valid (a_voice)
			velocity_range: a_velocity >= 1 and a_velocity <= 127
		local
			l_tick, l_step: INTEGER_64
			l_hit: DRUM_HIT
		do
			l_tick := score.time_map.tick_at (a_seconds).rounded_real_64.truncated_to_integer_64
			if a_on_sixteenth then
				l_step := (score.ticks_per_quarter // 4).max (1)
				l_tick := ((l_tick + l_step // 2) // l_step) * l_step
			end
			l_tick := l_tick.max (0).min (score.end_tick - 1)
			create l_hit.make (l_tick, score.time_map.seconds_at (l_tick), a_voice, a_velocity, 0)
			keep (0)
			last_index := score.index_for (l_hit)
			score := score.with_hit_added (l_hit)
		ensure
			one_more: score.hit_count = old score.hit_count + 1
			selected: is_valid_index (last_index) and then (score.hit (last_index).voice = a_voice and score.hit (last_index).velocity = a_velocity)
		end

	undo
			-- Take the last edit back.
		require
			can_undo: can_undo
		do
			score := earlier.last
			last_index := earlier_indexes.last
			earlier.finish
			earlier.remove
			earlier_indexes.finish
			earlier_indexes.remove
			edit_count := edit_count - 1
		ensure
			one_fewer: undo_count = old undo_count - 1
			selected_or_none: last_index = 0 or is_valid_index (last_index)
		end

feature -- Constants

	Maximum_undo: INTEGER = 200
			-- The most edits kept for `undo'.

feature {NONE} -- Implementation

	earlier: ARRAYED_LIST [DRUM_SCORE]
			-- The part before each edit, oldest first.

	earlier_indexes: ARRAYED_LIST [INTEGER]
			-- For each, the hit to select when it comes back (0: none).

	keep (a_index: INTEGER)
			-- Keep `score' for `undo' before an edit of hit `a_index' (0: an added hit).
		require
			index_or_none: a_index = 0 or is_valid_index (a_index)
		do
			if earlier.count >= Maximum_undo then
				earlier.start
				earlier.remove
				earlier_indexes.start
				earlier_indexes.remove
			end
			earlier.extend (score)
			earlier_indexes.extend (a_index)
			edit_count := edit_count + 1
		ensure
			kept: earlier.last = score
			counted: edit_count = old edit_count + 1
		end

invariant
	side_by_side: earlier.count = earlier_indexes.count
	bounded: earlier.count <= Maximum_undo
	last_index_valid: last_index = 0 or is_valid_index (last_index)

end
