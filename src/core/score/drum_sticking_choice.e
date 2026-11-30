note
	description: "[
		One sticking of a passage (step 2g): its name (such as "Paradiddles, right lead"), the hand
		for each stroke, and what it costs to play (DRUM_STICKING.cost plus a small bias for a left
		lead or a rudiment). In a family, one choice is suggested (the cheapest) and one is current
		(how the passage is played now), which may be the same choice.
	]"
	author: "Larry Rix"

class
	DRUM_STICKING_CHOICE

create
	make

feature {NONE} -- Initialization

	make (a_name: READABLE_STRING_8; a_hands: ARRAY [INTEGER]; a_cost: REAL_64)
			-- A choice called `a_name', playing `a_hands', costing `a_cost'.
		require
			name_given: not a_name.is_empty
			hands_given: not a_hands.is_empty and a_hands.lower = 1
			only_hands: across a_hands as ic all ic = {DRUM_STICKING}.Right_hand or ic = {DRUM_STICKING}.Left_hand end
			cost_not_negative: a_cost >= 0.0
		do
			name := a_name.to_string_8
			hands := a_hands
			cost := a_cost
		ensure
			name_set: name.same_string (a_name)
			hands_set: hands = a_hands
			cost_set: cost = a_cost
			neither_mark: not is_suggested and not is_current
		end

feature -- Access

	name: STRING_8
			-- What it is called.

	hands: ARRAY [INTEGER]
			-- The hand for each stroke of the passage.

	cost: REAL_64
			-- What it costs to play: lower is easier.

	count: INTEGER
			-- How many strokes.
		do
			Result := hands.count
		end

	letters: STRING_8
			-- The hands as letters, a space after every four: "RLRR LRLL".
		local
			i: INTEGER
		do
			create Result.make (count + count // 4)
			from i := 1 until i > count loop
				if i > 1 and (i - 1) \\ 4 = 0 then
					Result.append_character (' ')
				end
				if hands [i] = {DRUM_STICKING}.Right_hand then
					Result.append_character ('R')
				else
					Result.append_character ('L')
				end
				i := i + 1
			end
		end

feature -- Status report

	is_suggested: BOOLEAN
			-- The cheapest of its family?

	is_current: BOOLEAN
			-- How the passage is played now?

	same_hands (a_hands: ARRAY [INTEGER]): BOOLEAN
			-- Does it play `a_hands'?
		do
			Result := a_hands.count = count and then across 1 |..| count as ic all hands [ic] = a_hands [a_hands.lower + ic - 1] end
		end

feature {DRUM_STICKING} -- Marks

	mark_suggested
			-- It is the cheapest of its family.
		do
			is_suggested := True
		ensure
			suggested: is_suggested
		end

	mark_current
			-- It is how the passage is played now.
		do
			is_current := True
		ensure
			marked_current: is_current
		end

invariant
	hands_from_one: hands.lower = 1
	some_strokes: count >= 1
	cost_not_negative: cost >= 0.0

end
