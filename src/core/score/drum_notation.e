note
	description: "[
		A score written out as drum notation (step 2f): each bar split into beats (a quarter note in
		x/4 and x/2; in x/8, dotted quarters, with one quarter for an odd remainder: 5/8 is 3+2 eighths,
		7/8 is 3+2+2), each beat's hits placed on a grid, and two voices per beat: the hands (stems up)
		and the feet (kick and hi-hat pedal, stems down).

		Grid: a hit snaps to the nearest sixteenth. A quarter-note beat whose hits sit clearly closer
		to the eighth-note triplet grid (their total distance under `Triplet_preference' of the
		sixteenth grid's, and at least one hit off the beat) is written as a triplet instead. A hit
		that snaps onto the next beat belongs to it.

		Each voice of a beat is a run of events from the beat's start to its end: a leading rest when
		the first hit comes late, then each note (the hits at one grid point) lasting until the next
		note or the beat's end. Lengths are in grid units: sixteenths (1 sixteenth, 2 eighth, 3 dotted
		eighth, 4 quarter, 6 dotted quarter; a 5 is written as a quarter and a sixteenth rest), or for
		a triplet beat, triplet eighths (1 a triplet eighth, 2 a triplet quarter).
	]"
	author: "Larry Rix"

class
	DRUM_NOTATION

inherit
	DRUM_VOICE

create
	make

feature {NONE} -- Initialization

	make (a_score: DRUM_SCORE)
			-- Write `a_score' out.
		local
			b: INTEGER
		do
			score := a_score
			create bars.make (a_score.bar_count)
			next_hit := 1
			from b := 1 until b > a_score.bar_count loop
				bars.extend (bar_of (a_score.bar (b)))
				b := b + 1
			end
		ensure
			one_per_bar: bars.count = a_score.bar_count
		end

feature -- Access

	score: DRUM_SCORE
			-- The score written out.

	bars: ARRAYED_LIST [DRUM_NOTATION_BAR]
			-- Its bars, written out.

feature -- Constants

	Triplet_preference: REAL_64 = 0.6
			-- How much closer (as a share) hits must sit to the triplet grid than to the sixteenth
			-- grid before a beat is written as a triplet.

feature {NONE} -- Implementation

	next_hit: INTEGER
			-- The first hit not yet placed.

	carried: ARRAYED_LIST [DRUM_HIT]
			-- Hits that snapped onto the beat after the one being written.
		attribute
			create Result.make (4)
		end

	bar_of (a_bar: DRUM_BAR): DRUM_NOTATION_BAR
			-- `a_bar' written out, beat by beat.
		local
			l_sixteenth: REAL_64
			l_start: INTEGER
		do
			create Result.make (a_bar)
			l_sixteenth := score.ticks_per_quarter / 4.0
			across beat_lengths (a_bar) as ic loop
				Result.beats.extend (beat_of (a_bar.start_tick + (l_start * l_sixteenth).rounded.to_integer_64, ic, l_sixteenth, l_start))
				l_start := l_start + ic
			end
		ensure
			fills_the_bar: across Result.beats as ic all ic.length_in_sixteenths >= 1 end
		end

	beat_lengths (a_bar: DRUM_BAR): ARRAYED_LIST [INTEGER]
			-- The bar's beats, in sixteenths.
		local
			l_sixteenths, l_left: INTEGER
		do
			create Result.make (8)
			l_sixteenths := ((a_bar.end_tick - a_bar.start_tick) * 4 // score.ticks_per_quarter).to_integer_32.max (1)
			l_left := l_sixteenths
			if a_bar.denominator = 8 then
				from until l_left <= 0 loop
					if l_left >= 6 and (l_left \\ 4 /= 0 or l_left \\ 6 = 0) then
						Result.extend (6)
						l_left := l_left - 6
					else
						Result.extend (l_left.min (4))
						l_left := l_left - l_left.min (4)
					end
				end
			else
				from until l_left <= 0 loop
					Result.extend (l_left.min (4))
					l_left := l_left - l_left.min (4)
				end
			end
		ensure
			sums_to_the_bar: across Result as ic all ic >= 1 end
		end

	beat_of (a_start: INTEGER_64; a_length: INTEGER; a_sixteenth: REAL_64; a_offset: INTEGER): DRUM_NOTATION_BEAT
			-- The beat of `a_length' sixteenths from tick `a_start'.
		local
			l_hits: ARRAYED_LIST [DRUM_HIT]
			l_end: REAL_64
			l_straight_error, l_triplet_error, l_third: REAL_64
			l_triplet, l_off_beat: BOOLEAN
			l_positions: ARRAYED_LIST [INTEGER]
			i, p, l_units: INTEGER
		do
				-- The hits that snap into this beat: the ones carried in, then those before its
				-- last half sixteenth
			create l_hits.make (8)
			l_hits.append (carried)
			carried.wipe_out
			l_end := a_start + (a_length - 0.5) * a_sixteenth
			from until next_hit > score.hit_count or else score.hit (next_hit).tick >= l_end loop
				l_hits.extend (score.hit (next_hit))
				next_hit := next_hit + 1
			end
				-- Sixteenths or triplets?
			l_third := a_sixteenth * 4.0 / 3.0
			across l_hits as ic loop
				l_straight_error := l_straight_error + ((ic.tick - a_start) - (((ic.tick - a_start) / a_sixteenth).rounded * a_sixteenth)).abs
				l_triplet_error := l_triplet_error + ((ic.tick - a_start) - (((ic.tick - a_start) / l_third).rounded * l_third)).abs
				if ((ic.tick - a_start) / l_third).rounded \\ 3 /= 0 then
					l_off_beat := True
				end
			end
			l_triplet := a_length = 4 and l_off_beat and l_hits.count > 0 and l_triplet_error < Triplet_preference * l_straight_error
			if l_triplet then
				l_units := 3
			else
				l_units := a_length
			end
			create Result.make (a_offset, a_length, l_triplet)
			create l_positions.make (l_hits.count)
			from i := 1 until i > l_hits.count loop
				if l_triplet then
					p := ((l_hits [i].tick - a_start) / l_third).rounded.max (0)
				else
					p := ((l_hits [i].tick - a_start) / a_sixteenth).rounded.max (0)
				end
				if p >= l_units then
					carried.extend (l_hits [i])
				else
					Result.place (l_hits [i], p, is_foot (l_hits [i].voice))
				end
				i := i + 1
			end
			Result.close
		ensure
			sized: Result.length_in_sixteenths = a_length
		end

invariant
	one_per_bar_while_made: bars.count <= score.bar_count

end
