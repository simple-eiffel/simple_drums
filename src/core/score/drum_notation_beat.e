note
	description: "[
		One beat of drum notation: where it starts in its bar (in sixteenths), how long it is, whether
		it is a triplet, and its two voices: the hands (stems up) and the feet (stems down), each a run
		of events filling the beat.
	]"
	author: "Larry Rix"

class
	DRUM_NOTATION_BEAT

create
	make

feature {NONE} -- Initialization

	make (a_offset, a_length: INTEGER; a_triplet: BOOLEAN)
			-- An empty beat of `a_length' sixteenths, `a_offset' sixteenths into its bar.
		require
			offset_not_negative: a_offset >= 0
			length_positive: a_length >= 1
			triplet_on_quarters: a_triplet implies a_length = 4
		do
			offset_in_sixteenths := a_offset
			length_in_sixteenths := a_length
			is_triplet := a_triplet
			if a_triplet then
				units := 3
			else
				units := a_length
			end
			create hand_hits.make_filled (Void, 0, units - 1)
			create foot_hits.make_filled (Void, 0, units - 1)
			create hands.make (4)
			create feet.make (4)
		ensure
			offset_set: offset_in_sixteenths = a_offset
			length_set: length_in_sixteenths = a_length
			triplet_set: is_triplet = a_triplet
		end

feature -- Access

	offset_in_sixteenths: INTEGER
			-- Where it starts in its bar.

	length_in_sixteenths: INTEGER
			-- How long it is.

	is_triplet: BOOLEAN
			-- Is it written as eighth-note triplets?

	units: INTEGER
			-- Grid points in it: its sixteenths, or 3 for a triplet.

	hands: ARRAYED_LIST [DRUM_NOTATION_EVENT]
			-- The hands' voice, start to end (after `close').

	feet: ARRAYED_LIST [DRUM_NOTATION_EVENT]
			-- The feet's voice, start to end (after `close').

	is_closed: BOOLEAN
			-- Have the voices been written?

feature -- Element change

	place (a_hit: DRUM_HIT; a_position: INTEGER; a_foot: BOOLEAN)
			-- Put `a_hit' at grid point `a_position', in the feet's voice when `a_foot'.
		require
			open: not is_closed
			on_the_grid: a_position >= 0 and a_position < units
		local
			l_list: ARRAYED_LIST [DRUM_HIT]
		do
			if a_foot then
				if attached foot_hits [a_position] as al_list then
					l_list := al_list
				else
					create l_list.make (2)
					foot_hits [a_position] := l_list
				end
			else
				if attached hand_hits [a_position] as al_list then
					l_list := al_list
				else
					create l_list.make (3)
					hand_hits [a_position] := l_list
				end
			end
			l_list.extend (a_hit)
		end

	close
			-- Write both voices out as events filling the beat.
		require
			open: not is_closed
		do
			write_voice (hand_hits, hands)
			write_voice (foot_hits, feet)
			is_closed := True
		ensure
			closed: is_closed
			hands_fill: units_of (hands) = units
			feet_fill: units_of (feet) = units
		end

feature -- Measurement

	units_of (a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT]): INTEGER
			-- How many grid units `a_voice' fills.
		do
			across a_voice as ic loop
				Result := Result + ic.length
			end
		end

feature {NONE} -- Implementation

	hand_hits, foot_hits: ARRAY [detachable ARRAYED_LIST [DRUM_HIT]]
			-- The hits at each grid point.

	write_voice (a_points: ARRAY [detachable ARRAYED_LIST [DRUM_HIT]]; a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT])
			-- Events for `a_points': a leading rest, then each note to the next or to the end.
		local
			p, q: INTEGER
		do
			from p := 0 until p >= units or else a_points [p] /= Void loop
				p := p + 1
			end
			if p > 0 then
				add_rest (a_voice, 0, p)
			end
			from until p >= units loop
				from q := p + 1 until q >= units or else a_points [q] /= Void loop
					q := q + 1
				end
				check attached a_points [p] as al_hits then
					if not is_triplet and q - p = 5 then
							-- A quarter, then a sixteenth rest
						a_voice.extend (create {DRUM_NOTATION_EVENT}.make_note (p, 4, al_hits))
						add_rest (a_voice, p + 4, 1)
					else
						a_voice.extend (create {DRUM_NOTATION_EVENT}.make_note (p, q - p, al_hits))
					end
				end
				p := q
			end
		end

	add_rest (a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT]; a_at, a_length: INTEGER)
			-- A rest of `a_length' units at `a_at' (a 5 as a quarter rest and a sixteenth rest).
		do
			if not is_triplet and a_length = 5 then
				a_voice.extend (create {DRUM_NOTATION_EVENT}.make_rest (a_at, 1))
				a_voice.extend (create {DRUM_NOTATION_EVENT}.make_rest (a_at + 1, 4))
			else
				a_voice.extend (create {DRUM_NOTATION_EVENT}.make_rest (a_at, a_length))
			end
		end

invariant
	triplets_on_quarters: is_triplet implies length_in_sixteenths = 4
	units_known: units = (if is_triplet then 3 else length_in_sixteenths end)

end
