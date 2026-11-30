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
			from i := 1 until i > a_score.hit_count loop
				from j := i until j + 1 > a_score.hit_count or else a_score.hit (j + 1).seconds - a_score.hit (i).seconds > Chord_seconds loop
					j := j + 1
				end
				assign_moment (i, j)
				i := j + 1
			end
			separate_fast_repeats
		ensure
			score_set: score = a_score
			all_assigned: across 1 |..| a_score.hit_count as ic all is_limb (limb (ic)) end
		end

feature -- Access

	score: DRUM_SCORE
			-- The score.

	limb (i: INTEGER): INTEGER
			-- The limb playing hit `i'.
		require
			valid_index: i >= 1 and i <= score.hit_count
		do
			Result := limbs [i]
		ensure
			a_limb: is_limb (Result)
		end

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

feature {NONE} -- Implementation

	limbs: ARRAY [INTEGER]
			-- The limb of each hit.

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

end
