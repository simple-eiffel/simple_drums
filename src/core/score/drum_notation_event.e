note
	description: "[
		One event of a notation voice: a note (the hits struck together at one grid point) or a rest,
		where it starts in its beat and how long it lasts, both in grid units (sixteenths, or triplet
		eighths in a triplet beat).
	]"
	author: "Larry Rix"

class
	DRUM_NOTATION_EVENT

create
	make_note, make_rest

feature {NONE} -- Initialization

	make_note (a_at, a_length: INTEGER; a_hits: ARRAYED_LIST [DRUM_HIT])
			-- A note at `a_at' lasting `a_length', striking `a_hits'.
		require
			at_not_negative: a_at >= 0
			length_positive: a_length >= 1
			hits_given: not a_hits.is_empty
		do
			at := a_at
			length := a_length
			hits := a_hits
		ensure
			a_note: not is_rest
		end

	make_rest (a_at, a_length: INTEGER)
			-- A rest at `a_at' lasting `a_length'.
		require
			at_not_negative: a_at >= 0
			length_positive: a_length >= 1
		do
			at := a_at
			length := a_length
			create hits.make (0)
		ensure
			rest: is_rest
		end

feature -- Access

	at: INTEGER
			-- Where it starts in its beat.

	length: INTEGER
			-- How long it lasts.

	hits: ARRAYED_LIST [DRUM_HIT]
			-- What a note strikes (empty for a rest).

feature -- Status report

	is_rest: BOOLEAN
			-- Is it a rest?
		do
			Result := hits.is_empty
		end

invariant
	length_positive: length >= 1

end
