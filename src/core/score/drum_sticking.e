note
	description: "[
		Which limb plays each hit of a score, for a right-handed player (step 2g, first rules; see
		research/STICKING_RESEARCH.md). Hits closer together than `Chord_seconds' are played at once.

		Feet: the kick is the right foot, the hi-hat pedal the left foot.
		Hands, two hits at once: hi-hat with snare is right hand on the hi-hat, left on the snare
		(crossed, the usual groove); ride with hi-hat is right on the ride, left on the hi-hat; any
		other pair goes by place on the kit, the one further right to the right hand. A third hand
		hit in one moment goes to the left hand.
		Hands, one hit: a run of drum hits (snare, toms, and a crash that ends a run) closer than
		`Run_seconds' alternates, leading with the right hand unless the right hand just played;
		time on the hi-hat or ride is the right hand, alternating when the hits come faster than
		`Fast_seconds'; a lone snare is the left hand; anything else, the right hand.
		Last, a hand never plays twice within `Fastest_seconds': the second hit goes to the other
		hand.

		Passages (step 2g, part 2): a fill of `Least_strokes' or more single strokes on the snare and
		toms is a passage, and its sticking is a real choice. Each passage has a family of stickings
		(singles, doubles, paradiddles, paradiddle-diddles, each led by either hand) ranked by `cost',
		the research's ergonomic costs (section 9: crossed arms, one hand too fast, travel, the hand
		that must play the next hit). A passage's default is the cheapest, when it is cheaper than
		the rules' sticking. The weights are tunable defaults, not sourced numbers.

		The user's choices (one hit's hand, or a whole family member) override all of that; they
		go out and come back in as text (`user_choices_text', `load_user_choices'), one line per hit:
		its tick, R or L, and its voice's name.
	]"
	author: "Larry Rix"

class
	DRUM_STICKING

inherit
	DRUM_VOICE

create
	make

feature {NONE} -- Initialization

	make (a_score: DRUM_SCORE)
			-- Assign a limb to every hit of `a_score'.
		local
			i, j: INTEGER
		do
			score := a_score
			create limbs.make_filled (No_limb, 1, a_score.hit_count.max (1))
			create user_hands.make (16)
			create passages.make (8)
			from i := 1 until i > a_score.hit_count loop
				j := moment_end (i)
				assign_moment (i, j)
				i := j + 1
			end
			separate_fast_repeats
			find_passages
			improve_passages
		ensure
			score_set: score = a_score
			all_assigned: across 1 |..| a_score.hit_count as ic all is_limb (limb (ic)) end
			no_user_choices: user_choice_count = 0
		end

feature -- Access

	score: DRUM_SCORE
			-- The score.

	limb (i: INTEGER): INTEGER
			-- The limb playing hit `i'.
		require
			valid_index: i >= 1 and i <= score.hit_count
		do
			if user_hands.has (i) then
				Result := user_hands [i]
			else
				Result := limbs [i]
			end
		ensure
			a_limb: is_limb (Result)
			the_users: is_user_choice (i) implies Result = user_hands [i]
		end

	change_count: INTEGER
			-- How many times the user's choices have changed (views redraw when it moves).

	index_of (a_hit: DRUM_HIT): INTEGER
			-- The index of `a_hit' in the score, 0 when it is not one of its hits.
		local
			i: INTEGER
		do
			from i := first_at_tick (a_hit.tick) until i = 0 or else i > score.hit_count or else score.hit (i).tick /= a_hit.tick or Result > 0 loop
				if score.hit (i) = a_hit then
					Result := i
				end
				i := i + 1
			end
		ensure
			found_or_zero: Result = 0 or else score.hit (Result) = a_hit
		end

feature -- Passages

	passages: ARRAYED_LIST [DRUM_STICKING_PASSAGE]
			-- The score's fills, in time order.

	passage_at (a_seconds: REAL_64): detachable DRUM_STICKING_PASSAGE
			-- The passage at `a_seconds' (within its margin), the nearest when two are.
		local
			l_distance, l_best: REAL_64
		do
			l_best := {REAL_64}.max_value
			across passages as ic loop
				if ic.contains (a_seconds) then
					l_distance := (a_seconds - ic.start_seconds).abs.min ((a_seconds - ic.end_seconds).abs)
					if a_seconds >= ic.start_seconds and a_seconds <= ic.end_seconds then
						l_distance := 0.0
					end
					if l_distance < l_best then
						l_best := l_distance
						Result := ic
					end
				end
			end
		ensure
			there: attached Result as al_passage implies al_passage.contains (a_seconds)
		end

	passage_of (i: INTEGER): detachable DRUM_STICKING_PASSAGE
			-- The passage hit `i' is a stroke of, if any.
		do
			across passages as ic until Result /= Void loop
				if ic.has_stroke (i) then
					Result := ic
				end
			end
		ensure
			has_it: attached Result as al_passage implies al_passage.has_stroke (i)
		end

	current_hands (a_passage: DRUM_STICKING_PASSAGE): ARRAY [INTEGER]
			-- How `a_passage' is played now.
		local
			k: INTEGER
		do
			create Result.make_filled (Right_hand, 1, a_passage.count)
			from k := 1 until k > a_passage.count loop
				Result [k] := limb (a_passage.strokes [k])
				k := k + 1
			end
		ensure
			one_per_stroke: Result.count = a_passage.count and Result.lower = 1
		end

	family (a_passage: DRUM_STICKING_PASSAGE): ARRAYED_LIST [DRUM_STICKING_CHOICE]
			-- The stickings `a_passage' can be played with, cheapest first: the first is suggested,
			-- and the one played now is marked current.
		require
			a_passage_here: passages.has (a_passage)
		local
			k: INTEGER
			l_current: ARRAY [INTEGER]
			l_hands: ARRAY [INTEGER]
			l_known: BOOLEAN
		do
			create Result.make (Patterns.count + 1)
			from k := 1 until k > Patterns.count loop
				l_hands := pattern_hands (Patterns [k].cell, a_passage.count)
				if not across Result as ic some ic.same_hands (l_hands) end then
					insert_by_cost (Result, create {DRUM_STICKING_CHOICE}.make (Patterns [k].name, l_hands, cost (a_passage, l_hands) + Patterns [k].bias))
				end
				k := k + 1
			end
			l_current := current_hands (a_passage)
			l_known := across Result as ic some ic.same_hands (l_current) end
			if not l_known then
				if across a_passage.strokes as ic some is_user_choice (ic) end then
					insert_by_cost (Result, create {DRUM_STICKING_CHOICE}.make ("Yours", l_current, cost (a_passage, l_current)))
				else
					insert_by_cost (Result, create {DRUM_STICKING_CHOICE}.make ("By the rules", l_current, cost (a_passage, l_current)))
				end
			end
			Result.first.mark_suggested
			across Result as ic loop
				if ic.same_hands (l_current) then
					ic.mark_current
				end
			end
		ensure
			some_choices: not Result.is_empty
			cheapest_first: across Result as ic all ic.cost >= Result.first.cost end
			first_suggested: Result.first.is_suggested
			one_current: across Result as ic some ic.is_current end
		end

	cost (a_passage: DRUM_STICKING_PASSAGE; a_hands: ARRAY [INTEGER]): REAL_64
			-- What playing `a_passage' with `a_hands' costs: `Crossing_cost' each stroke that leaves
			-- the left hand to the right of the right hand, `Too_fast_cost' each stroke a hand plays
			-- within `Fastest_seconds' of its last, `Travel_cost' per seat a hand moves,
			-- and `Landing_cost' when the last stroke's hand must also reach the cymbal played next.
			-- The hands start where they were in the second before the passage; a hand not seen there
			-- starts at its first stroke, and nothing crosses until both hands are placed.
		require
			one_per_stroke: a_hands.count = a_passage.count and a_hands.lower = 1
			only_hands: across a_hands as ic all ic = Right_hand or ic = Left_hand end
		local
			l_place, l_time: ARRAY [REAL_64]
			l_known: ARRAY [BOOLEAN]
			i, k, h, l_next: INTEGER
			l_start: REAL_64
		do
			create l_place.make_filled (0.0, Right_hand, Left_hand)
			create l_time.make_filled (-1.0e9, Right_hand, Left_hand)
			create l_known.make_filled (False, Right_hand, Left_hand)
			i := a_passage.strokes.first
			l_start := score.hit (i).seconds
			from k := i - 1 until k < 1 or else l_start - score.hit (k).seconds > Lead_in_seconds loop
				k := k - 1
			end
			from k := k + 1 until k >= i loop
				h := limb (k)
				if h = Right_hand or h = Left_hand then
					l_place [h] := seat_rank (score.hit (k).voice).to_double
					l_time [h] := score.hit (k).seconds
					l_known [h] := True
				end
				k := k + 1
			end
			from k := 1 until k > a_passage.count loop
				i := a_passage.strokes [k]
				h := a_hands [k]
				if score.hit (i).seconds - l_time [h] < Fastest_seconds then
					Result := Result + Too_fast_cost
				end
				if l_known [h] then
					Result := Result + Travel_cost * (seat_rank (score.hit (i).voice).to_double - l_place [h]).abs
				end
				l_place [h] := seat_rank (score.hit (i).voice).to_double
				l_time [h] := score.hit (i).seconds
				l_known [h] := True
				if l_known [Left_hand] and l_known [Right_hand] and l_place [Left_hand] > l_place [Right_hand] then
					Result := Result + Crossing_cost
				end
				k := k + 1
			end
			l_next := next_hand_hit (a_passage.strokes.last)
			if l_next > 0 and then score.hit (l_next).seconds - score.hit (a_passage.strokes.last).seconds < Run_seconds
				and then is_reach_cymbal (score.hit (l_next).voice) and then limb (l_next) = a_hands [a_passage.count]
			then
				Result := Result + Landing_cost
			end
		ensure
			not_negative: Result >= 0.0
		end

feature -- The user's choices

	is_user_choice (i: INTEGER): BOOLEAN
			-- Did the user choose the hand for hit `i'?
		do
			Result := user_hands.has (i)
		end

	user_choice_count: INTEGER
			-- How many hits the user chose a hand for.
		do
			Result := user_hands.count
		end

	is_hand_hit (i: INTEGER): BOOLEAN
			-- Is hit `i' played by a hand (not a foot)?
		require
			valid_index: i >= 1 and i <= score.hit_count
		do
			Result := limbs [i] = Right_hand or limbs [i] = Left_hand
		end

	set_hand (i, a_hand: INTEGER)
			-- The user plays hit `i' with `a_hand'.
		require
			valid_index: i >= 1 and i <= score.hit_count
			a_hand_hit: is_hand_hit (i)
			a_hand: a_hand = Right_hand or a_hand = Left_hand
		do
			user_hands.force (a_hand, i)
			change_count := change_count + 1
		ensure
			played_so: limb (i) = a_hand
			chosen: is_user_choice (i)
			changed: change_count = old change_count + 1
		end

	flip_hand (i: INTEGER)
			-- The user plays hit `i' with the other hand.
		require
			valid_index: i >= 1 and i <= score.hit_count
			a_hand_hit: is_hand_hit (i)
		do
			set_hand (i, other_hand (limb (i)))
		ensure
			flipped: limb (i) = other_hand (old limb (i))
		end

	choose (a_passage: DRUM_STICKING_PASSAGE; a_choice: DRUM_STICKING_CHOICE)
			-- The user plays `a_passage' as `a_choice'.
		require
			a_passage_here: passages.has (a_passage)
			fits: a_choice.count = a_passage.count
		local
			k: INTEGER
		do
			from k := 1 until k > a_passage.count loop
				user_hands.force (a_choice.hands [k], a_passage.strokes [k])
				k := k + 1
			end
			change_count := change_count + 1
		ensure
			played_so: a_choice.same_hands (current_hands (a_passage))
			changed: change_count = old change_count + 1
		end

	forget_choice (i: INTEGER)
			-- Hit `i' goes back to the default.
		do
			if user_hands.has (i) then
				user_hands.remove (i)
				change_count := change_count + 1
			end
		ensure
			forgotten: not is_user_choice (i)
		end

	forget_choices (a_passage: DRUM_STICKING_PASSAGE)
			-- `a_passage' goes back to the default.
		do
			across a_passage.strokes as ic loop
				forget_choice (ic)
			end
		ensure
			forgotten: across a_passage.strokes as ic all not is_user_choice (ic) end
		end

	user_choices_text: STRING_8
			-- The user's choices as text: a heading line, then "tick R|L voice name" per hit.
		local
			i: INTEGER
		do
			create Result.make (32 + 24 * user_hands.count)
			Result.append (Text_heading)
			Result.append_character ('%N')
			from i := 1 until i > score.hit_count loop
				if user_hands.has (i) then
					Result.append (score.hit (i).tick.out)
					if user_hands [i] = Right_hand then
						Result.append (" R ")
					else
						Result.append (" L ")
					end
					Result.append (voice_name (score.hit (i).voice))
					Result.append_character ('%N')
				end
				i := i + 1
			end
		end

	load_user_choices (a_text: READABLE_STRING_8)
			-- Take the choices in `a_text' (as `user_choices_text' writes them) for the hits they
			-- name; count the lines that match no hand hit in `last_unmatched_count'.
		local
			l_line: STRING_8
			l_parts: LIST [STRING_8]
			l_tick: INTEGER_64
			l_hand, l_voice, i, l_space: INTEGER
			l_found: BOOLEAN
		do
			last_loaded_count := 0
			last_unmatched_count := 0
			across a_text.to_string_8.split ('%N') as ic loop
				l_line := ic.to_string_8
				l_line.right_adjust
				l_line.left_adjust
				if not l_line.is_empty and then l_line [1] /= '#' then
					l_parts := l_line.split (' ')
					l_found := False
					if l_parts.count >= 3 and then l_parts [1].is_integer_64 and then (l_parts [2].same_string ("R") or l_parts [2].same_string ("L")) then
						l_tick := l_parts [1].to_integer_64
						if l_parts [2].same_string ("R") then l_hand := Right_hand else l_hand := Left_hand end
						l_space := l_line.index_of (' ', l_line.index_of (' ', 1) + 1)
						l_voice := voice_named (l_line.substring (l_space + 1, l_line.count))
						if l_voice > 0 then
							from i := first_at_tick (l_tick) until i = 0 or else i > score.hit_count or else score.hit (i).tick /= l_tick or l_found loop
								if score.hit (i).voice = l_voice and is_hand_hit (i) then
									user_hands.force (l_hand, i)
									l_found := True
								end
								i := i + 1
							end
						end
					end
					if l_found then
						last_loaded_count := last_loaded_count + 1
					else
						last_unmatched_count := last_unmatched_count + 1
					end
				end
			end
			change_count := change_count + 1
		ensure
			changed: change_count = old change_count + 1
		end

	last_loaded_count, last_unmatched_count: INTEGER
			-- The lines `load_user_choices' took, and those it could not match to a hand hit.

	limb_letter (i: INTEGER): STRING_8
			-- R, L, RF or LF for hit `i'.
		require
			valid_index: i >= 1 and i <= score.hit_count
		do
			inspect limb (i)
			when Right_hand then Result := "R"
			when Left_hand then Result := "L"
			when Right_foot then Result := "RF"
			else Result := "LF"
			end
		end

	seat_rank (a_voice: INTEGER): INTEGER
			-- Where `a_voice' sits from the player's left to right (Larry's kit: hi-hat, crash,
			-- snare, rack toms, floor toms, ride).
		do
			inspect a_voice
			when Hi_hat_open, Hi_hat_closed, Hi_hat_pedal then Result := 1
			when Crash, China, Splash then Result := 2
			when Snare, Side_stick, Clap then Result := 3
			when Rack_tom_1 then Result := 4
			when Rack_tom_2 then Result := 5
			when Floor_tom_1 then Result := 6
			when Floor_tom_2 then Result := 7
			when Ride, Ride_bell, Cowbell, Crash_2 then Result := 8
			else Result := 5
			end
		end

feature -- Status report

	is_limb (a_limb: INTEGER): BOOLEAN
			-- Is `a_limb' one of the four limbs?
		do
			Result := a_limb >= Right_hand and a_limb <= Left_foot
		end

feature -- Constants

	No_limb: INTEGER = 0
	Right_hand: INTEGER = 1
	Left_hand: INTEGER = 2
	Right_foot: INTEGER = 3
	Left_foot: INTEGER = 4

	Chord_seconds: REAL_64 = 0.03
			-- Hits closer than this are played at once.

	Run_seconds: REAL_64 = 0.26
			-- Drum hits closer than this make a run (a fill).

	Fast_seconds: REAL_64 = 0.11
			-- Hi-hat or ride time faster than this is shared between the hands (a tunable default,
			-- not a sourced number: research found no published switching tempo).

	Fastest_seconds: REAL_64 = 0.055
			-- The quickest one hand plays two hits here.

	Least_strokes: INTEGER = 4
			-- The fewest strokes that make a passage.

	Lead_in_seconds: REAL_64 = 1.0
			-- How far back `cost' looks for where the hands were.

	Crossing_cost: REAL_64 = 3.0
			-- A stroke leaving the left hand to the right of the right hand (research 9: "avoided at all costs").

	Too_fast_cost: REAL_64 = 4.0
			-- A hand playing again within `Fastest_seconds'.

	Travel_cost: REAL_64 = 0.3
			-- Each seat a hand moves inside a run (research 9: "minimize the distance").

	Landing_cost: REAL_64 = 2.0
			-- The last stroke's hand also reaching for the cymbal right after (research 2.1: "If you
			-- hit the last note with your left hand you crash with your right"). Not for a drum next:
			-- that is only a double stroke.

	Text_heading: STRING_8 = "# simple_drums sticking 1"
			-- The first line of `user_choices_text'.

	Patterns: ARRAY [TUPLE [name: STRING_8; cell: STRING_8; bias: REAL_64]]
			-- The family's stickings: a cell of R and L repeated over the passage, and a bias that
			-- puts the right lead and plain singles first when the costs are equal.
		once
			Result := {ARRAY [TUPLE [name: STRING_8; cell: STRING_8; bias: REAL_64]]} <<
				["Singles, right lead", "RL", 0.0],
				["Singles, left lead", "LR", 0.25],
				["Doubles, right lead", "RRLL", 0.5],
				["Doubles, left lead", "LLRR", 0.75],
				["Paradiddles, right lead", "RLRRLRLL", 0.5],
				["Paradiddles, left lead", "LRLLRLRR", 0.75],
				["Paradiddle-diddles, right lead", "RLRRLL", 0.5],
				["Paradiddle-diddles, left lead", "LRLLRR", 0.75]
			>>
		end

feature {NONE} -- Implementation

	limbs: ARRAY [INTEGER]
			-- The limb of each hit by the rules (and the passages' defaults).

	user_hands: HASH_TABLE [INTEGER, INTEGER]
			-- The hand the user chose, by hit index.

	moment_end (i: INTEGER): INTEGER
			-- The last hit played at once with hit `i'.
		require
			valid_index: i >= 1 and i <= score.hit_count
		do
			from Result := i until Result + 1 > score.hit_count or else score.hit (Result + 1).seconds - score.hit (i).seconds > Chord_seconds loop
				Result := Result + 1
			end
		ensure
			at_or_after: Result >= i and Result <= score.hit_count
		end

	find_passages
			-- The fills: runs of `Least_strokes' or more moments with one hand hit, on the snare or a
			-- tom, each within `Run_seconds' of the last. Moments of feet alone do not break a run.
		local
			i, j, k, l_hands, l_stroke: INTEGER
			l_strokes: ARRAYED_LIST [INTEGER]
		do
			create l_strokes.make (16)
			from i := 1 until i > score.hit_count loop
				j := moment_end (i)
				l_hands := 0
				from k := i until k > j loop
					if is_hand_hit (k) then
						l_hands := l_hands + 1
						l_stroke := k
					end
					k := k + 1
				end
				if l_hands = 1 and then is_fill_voice (score.hit (l_stroke).voice) then
					if not l_strokes.is_empty and then score.hit (l_stroke).seconds - score.hit (l_strokes.last).seconds >= Run_seconds then
						close_passage (l_strokes)
						create l_strokes.make (16)
					end
					l_strokes.extend (l_stroke)
				elseif l_hands > 0 then
					close_passage (l_strokes)
					create l_strokes.make (16)
				end
				i := j + 1
			end
			close_passage (l_strokes)
		end

	close_passage (a_strokes: ARRAYED_LIST [INTEGER])
			-- Keep `a_strokes' as a passage when there are enough of them.
		do
			if a_strokes.count >= Least_strokes then
				passages.extend (create {DRUM_STICKING_PASSAGE}.make (a_strokes, score.hit (a_strokes.first).seconds, score.hit (a_strokes.last).seconds))
			end
		end

	improve_passages
			-- Each passage played the cheapest way of its family, when that is cheaper than the rules.
		local
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
			k: INTEGER
		do
			across passages as ic loop
				l_family := family (ic)
				if not l_family.first.is_current and then attached current_choice (l_family) as al_now and then l_family.first.cost < al_now.cost then
					from k := 1 until k > ic.count loop
						limbs [ic.strokes [k]] := l_family.first.hands [k]
						k := k + 1
					end
				end
			end
		end

	current_choice (a_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]): detachable DRUM_STICKING_CHOICE
			-- The member of `a_family' played now.
		do
			across a_family as ic until Result /= Void loop
				if ic.is_current then
					Result := ic
				end
			end
		end

	pattern_hands (a_cell: STRING_8; a_count: INTEGER): ARRAY [INTEGER]
			-- `a_cell' repeated over `a_count' strokes.
		require
			cell_given: not a_cell.is_empty
			count_positive: a_count >= 1
		local
			k: INTEGER
		do
			create Result.make_filled (Right_hand, 1, a_count)
			from k := 1 until k > a_count loop
				if a_cell [(k - 1) \\ a_cell.count + 1] = 'L' then
					Result [k] := Left_hand
				end
				k := k + 1
			end
		ensure
			counted: Result.count = a_count and Result.lower = 1
		end

	insert_by_cost (a_list: ARRAYED_LIST [DRUM_STICKING_CHOICE]; a_choice: DRUM_STICKING_CHOICE)
			-- Put `a_choice' after every choice that costs no more (so equal costs keep their order).
		local
			k: INTEGER
		do
			from k := 1 until k > a_list.count or else a_list [k].cost > a_choice.cost loop
				k := k + 1
			end
			if k > a_list.count then
				a_list.extend (a_choice)
			else
				a_list.go_i_th (k)
				a_list.put_left (a_choice)
			end
		ensure
			one_more: a_list.count = old a_list.count + 1
		end

	next_hand_hit (i: INTEGER): INTEGER
			-- The first hand hit after hit `i''s moment, 0 when none.
		local
			k: INTEGER
		do
			from k := moment_end (i) + 1 until k > score.hit_count or Result > 0 loop
				if is_hand_hit (k) then
					Result := k
				end
				k := k + 1
			end
		end

	first_at_tick (a_tick: INTEGER_64): INTEGER
			-- The first hit at `a_tick' or after, 0 when none.
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := score.hit_count + 1
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high) // 2
				if score.hit (l_mid).tick < a_tick then
					l_low := l_mid + 1
				else
					l_high := l_mid
				end
			end
			if l_low <= score.hit_count then
				Result := l_low
			end
		end

	is_reach_cymbal (a_voice: INTEGER): BOOLEAN
			-- A crash or ride cymbal, reached for (not the hi-hat)?
		do
			Result := a_voice = Crash or a_voice = Crash_2 or a_voice = China or a_voice = Splash or is_ride (a_voice)
		end

	is_fill_voice (a_voice: INTEGER): BOOLEAN
			-- Is `a_voice' a drum a fill moves over: the snare or a tom?
		do
			Result := a_voice = Snare or is_tom (a_voice)
		end

	assign_moment (a_first, a_last: INTEGER)
			-- Assign the hits `a_first' to `a_last', played at once.
		local
			i, k, l_right, l_left: INTEGER
			l_hands: ARRAYED_LIST [INTEGER]
		do
			create l_hands.make (4)
			from i := a_first until i > a_last loop
				if score.hit (i).voice = Kick then
					limbs [i] := Right_foot
				elseif score.hit (i).voice = Hi_hat_pedal then
					limbs [i] := Left_foot
				else
					l_hands.extend (i)
				end
				i := i + 1
			end
			if l_hands.count = 1 then
				limbs [l_hands.first] := single_hand (l_hands.first)
			elseif l_hands.count >= 2 then
				l_right := l_hands [1]
				l_left := l_hands [2]
				if is_hat (score.hit (l_left).voice) and (score.hit (l_right).voice = Snare or is_ride (score.hit (l_right).voice)) then
						-- Hi-hat second: swap so the pair reads (snare or ride, hi-hat)
					l_right := l_hands [2]
					l_left := l_hands [1]
				end
				if is_hat (score.hit (l_right).voice) and score.hit (l_left).voice = Snare then
						-- Crossed: right on the hi-hat, left on the snare
				elseif is_ride (score.hit (l_right).voice) and is_hat (score.hit (l_left).voice) then
						-- Right on the ride, left on the hi-hat
				elseif seat_rank (score.hit (l_right).voice) < seat_rank (score.hit (l_left).voice) then
					l_right := l_hands [2]
					l_left := l_hands [1]
					if l_right = l_left then
						l_left := l_hands [1]
					end
				end
				if seat_rank (score.hit (l_hands [1]).voice) = seat_rank (score.hit (l_hands [2]).voice) and l_right = l_left then
					l_left := l_hands [2]
				end
				limbs [l_right] := Right_hand
				limbs [l_left] := Left_hand
				from k := 3 until k > l_hands.count loop
					limbs [l_hands [k]] := Left_hand
					k := k + 1
				end
			end
		end

	single_hand (i: INTEGER): INTEGER
			-- The hand for hit `i', the only hand hit of its moment.
		local
			l_voice, l_previous: INTEGER
			l_gap: REAL_64
		do
			l_voice := score.hit (i).voice
			l_previous := previous_hand_hit (i)
			if l_previous > 0 then
				l_gap := score.hit (i).seconds - score.hit (l_previous).seconds
			else
				l_gap := 1.0e9
			end
			if is_run_voice (l_voice) and l_previous > 0 and then l_gap < Run_seconds and then is_run_voice (score.hit (l_previous).voice) then
					-- Inside a run: alternate
				Result := other_hand (limbs [l_previous])
			elseif is_run_voice (l_voice) and l_voice /= Snare and l_voice /= Crash and l_voice /= Crash_2 and l_voice /= China and l_voice /= Splash then
					-- A tom starting a run: lead with the right, unless the right just played
				if l_previous > 0 and then l_gap < Run_seconds and then limbs [l_previous] = Right_hand then
					Result := Left_hand
				else
					Result := Right_hand
				end
			elseif (is_hat (l_voice) or is_ride (l_voice)) then
				if l_previous > 0 and then l_gap < Fast_seconds and then (is_hat (score.hit (l_previous).voice) or is_ride (score.hit (l_previous).voice)) then
					Result := other_hand (limbs [l_previous])
				else
					Result := Right_hand
				end
			elseif l_voice = Snare or l_voice = Side_stick then
				if starts_run (i) and not (l_previous > 0 and then l_gap < Run_seconds and then limbs [l_previous] = Right_hand) then
					Result := Right_hand
				else
					Result := Left_hand
				end
			else
				Result := Right_hand
			end
		ensure
			a_hand: Result = Right_hand or Result = Left_hand
		end

	separate_fast_repeats
			-- A hand never plays twice within `Fastest_seconds': give the second hit the other hand.
		local
			i, l_previous: INTEGER
		do
			from i := 1 until i > score.hit_count loop
				if limbs [i] = Right_hand or limbs [i] = Left_hand then
					l_previous := previous_hit_of_limb (i, limbs [i])
					if l_previous > 0 and then score.hit (i).seconds - score.hit (l_previous).seconds < Fastest_seconds
						and then score.hit (i).seconds - score.hit (l_previous).seconds > Chord_seconds
					then
						limbs [i] := other_hand (limbs [i])
					end
				end
				i := i + 1
			end
		end

	previous_hand_hit (i: INTEGER): INTEGER
			-- The last hand hit before hit `i''s moment, 0 when none.
		local
			k: INTEGER
		do
			from k := i - 1 until k < 1 or Result > 0 loop
				if (limbs [k] = Right_hand or limbs [k] = Left_hand) and score.hit (i).seconds - score.hit (k).seconds > Chord_seconds then
					Result := k
				end
				k := k - 1
			end
		end

	previous_hit_of_limb (i, a_limb: INTEGER): INTEGER
			-- The last hit before `i' played by `a_limb', 0 when none.
		local
			k: INTEGER
		do
			from k := i - 1 until k < 1 or Result > 0 loop
				if limbs [k] = a_limb then
					Result := k
				end
				k := k - 1
			end
		end

	starts_run (i: INTEGER): BOOLEAN
			-- Does a run of drum hits begin at hit `i' (the next hand hit is a drum within `Run_seconds')?
		local
			k: INTEGER
			l_done: BOOLEAN
		do
			from k := i + 1 until k > score.hit_count or l_done loop
				if score.hit (k).seconds - score.hit (i).seconds > Run_seconds then
					l_done := True
				elseif score.hit (k).voice /= Kick and score.hit (k).voice /= Hi_hat_pedal and score.hit (k).seconds - score.hit (i).seconds > Chord_seconds then
					Result := is_run_voice (score.hit (k).voice) and score.hit (k).voice /= Snare
					l_done := True
				end
				k := k + 1
			end
		end

	is_hat (a_voice: INTEGER): BOOLEAN
			-- A hi-hat struck with a stick?
		do
			Result := a_voice = Hi_hat_closed or a_voice = Hi_hat_open
		end

	is_ride (a_voice: INTEGER): BOOLEAN
			-- The ride (bow or bell)?
		do
			Result := a_voice = Ride or a_voice = Ride_bell
		end

	is_run_voice (a_voice: INTEGER): BOOLEAN
			-- Can `a_voice' be part of a fill: snare, toms, or a crash ending one?
		do
			Result := a_voice = Snare or is_tom (a_voice) or a_voice = Crash or a_voice = Crash_2 or a_voice = China or a_voice = Splash
		end

	other_hand (a_hand: INTEGER): INTEGER
			-- The other hand.
		do
			if a_hand = Right_hand then
				Result := Left_hand
			else
				Result := Right_hand
			end
		end

invariant
	one_limb_slot_per_hit: limbs.count >= score.hit_count
	users_hands_only: across user_hands as ic all ic = Right_hand or ic = Left_hand end

end
