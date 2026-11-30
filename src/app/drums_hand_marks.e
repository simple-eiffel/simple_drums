note
	description: "[
		Sticking letters on a drawn view of the part (step 2g): an R (blue) or an L (green) beside a
		hand hit, underlined when the user chose that hand; where each was drawn, so a click near
		one finds its hit. The colors are the kit view's sticks.
	]"
	author: "Larry Rix"

class
	DRUMS_HAND_MARKS

feature -- Access

	hand_hit_near (x, y, a_reach: REAL_64): INTEGER
			-- The hit whose letter was drawn nearest (`x', `y') in the view's own device pixels,
			-- within `a_reach'; 0 when none.
		local
			l_best, l_distance: REAL_64
		do
			l_best := a_reach * a_reach
			across marks as ic loop
				l_distance := (ic.x - x) * (ic.x - x) + (ic.y - y) * (ic.y - y)
				if l_distance <= l_best then
					l_best := l_distance
					Result := ic.hit
				end
			end
		ensure
			not_negative: Result >= 0
		end

	mark_count: INTEGER
			-- How many letters the last drawing put down.
		do
			Result := marks.count
		end

feature -- Constants

	Left_color: NATURAL_32 = 0x3FB950
			-- The left hand: green.

	Right_color: NATURAL_32 = 0x388BFD
			-- The right hand: blue.

feature {NONE} -- Drawing letters

	marks: ARRAYED_LIST [TUPLE [x, y: REAL_64; hit: INTEGER]]
			-- Where each letter was drawn, and its hit.
		attribute
			create Result.make (64)
		end

	forget_marks
			-- A new drawing begins.
		do
			marks.wipe_out
		ensure
			none: marks.is_empty
		end

	draw_hand_letter (c: CAIRO_CONTEXT; a_font_family: READABLE_STRING_GENERAL; a_sticking: DRUM_STICKING; a_hit: INTEGER; x, y, a_size: REAL_64; a_paper: BOOLEAN)
			-- The letter of hit `a_hit''s hand centered on (`x', `y'), `a_size' high; darker colors on
			-- `a_paper' (a light page).
		require
			valid_hit: a_hit >= 1 and a_hit <= a_sticking.score.hit_count
			a_hand_hit: a_sticking.is_hand_hit (a_hit)
		local
			l_letter: STRING_8
			l_color: NATURAL_32
			l_width: REAL_64
		do
			if a_sticking.limb (a_hit) = a_sticking.Right_hand then
				l_letter := "R"
				l_color := Right_color
				if a_paper then l_color := 0x1F5FBF end
			else
				l_letter := "L"
				l_color := Left_color
				if a_paper then l_color := 0x1E7B34 end
			end
			c.select_font (a_font_family, 0, 1).set_font_size (a_size).set_color_hex (l_color).do_nothing
			l_width := a_size * 0.62
			c.move_to (x - l_width / 2.0, y + a_size * 0.36).show_text (l_letter).do_nothing
			if a_sticking.is_user_choice (a_hit) then
				c.set_line_width ((a_size * 0.09).max (1.0)).draw_line (x - l_width / 2.0, y + a_size * 0.52, x + l_width / 2.0, y + a_size * 0.52).do_nothing
			end
			marks.extend ([x, y, a_hit])
		ensure
			marked: marks.count = old marks.count + 1
		end

end
