note
	description: "[
		Says when to climb the speed ladder (step 4a): after Passes_needed passes of the loop in a
		row that score Pass_mark or more. A pass under the mark starts the count again, and so does
		a change of loop or speed (`restart').
	]"
	author: "Larry Rix"

class
	DRUMS_LADDER_COACH

create
	make

feature {NONE} -- Initialization

	make
			-- No passes yet.
		do
		ensure
			none: passes_in_a_row = 0 and not should_climb
		end

feature -- Access

	passes_in_a_row: INTEGER
			-- Passes at or above Pass_mark since the last one below it or the last `restart'.

	should_climb: BOOLEAN
			-- Is it time for the next rung?
		do
			Result := passes_in_a_row >= Passes_needed
		ensure
			definition: Result = (passes_in_a_row >= Passes_needed)
		end

feature -- Element change

	record (a_score_percent: INTEGER)
			-- A pass scored `a_score_percent'.
		require
			in_range: a_score_percent >= 0 and a_score_percent <= 100
		do
			if a_score_percent >= Pass_mark then
				passes_in_a_row := passes_in_a_row + 1
			else
				passes_in_a_row := 0
			end
		ensure
			counted: a_score_percent >= Pass_mark implies passes_in_a_row = old passes_in_a_row + 1
			started_again: a_score_percent < Pass_mark implies passes_in_a_row = 0
		end

	restart
			-- The loop or the speed changed: count from nothing.
		do
			passes_in_a_row := 0
		ensure
			none: passes_in_a_row = 0
		end

feature -- Constants

	Pass_mark: INTEGER = 90
			-- A pass scoring this or more counts.

	Passes_needed: INTEGER = 3
			-- How many in a row before climbing.

invariant
	not_negative: passes_in_a_row >= 0

end
