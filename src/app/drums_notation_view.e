note
	description: "[
		The notation view (step 2f): the drum part as sheet music, black ink on a cream page. Two lines
		(systems) at a time, each up to `Most_bars_per_system' bars, as many as fit the width at a
		readable size; the page turns a line at a time as the music moves on. Five-line staff with the
		percussion clef, time signatures where the meter starts or changes, bar numbers, bar lines.

		Drum-set convention for the staff (crash and crash 2 A5, hi-hat G5, ride F5, rack toms E5 and
		D5, snare C5, floor toms A4 and G4, kick F4, hi-hat pedal D4): x noteheads for cymbals and the
		hi-hat (an "o" above an open hi-hat), filled heads for drums; ghost notes (velocity under 40) in
		parentheses (drums only: soft hi-hat time is not a ghost note), accents (over 110) marked. The hands' voice has its stems up, the feet's down; a
		beat's shorter notes are beamed (sixteenths with a second beam or a stub), single ones flagged,
		dotted lengths dotted, triplets marked 3. The feet's rests are left out, as drum charts do; an
		empty bar gets a whole rest.

		A colored cursor moves through the bar with the music; noteheads turn red as they are struck.
		The loop shows as a band. All drawn with Cairo paths (no music font needed).
	]"
	author: "Larry Rix"

class
	DRUMS_NOTATION_VIEW

inherit
	DRUM_VOICE

	DRUMS_HAND_MARKS

	DOUBLE_MATH
		export
			{NONE} all
		end

create
	make

feature {NONE} -- Initialization

	make (a_font_family: READABLE_STRING_GENERAL)
			-- A notation view writing in `a_font_family'.
		do
			font_family := a_font_family.to_string_32
		end

feature -- Drawing

	draw (c: CAIRO_CONTEXT; w, h: INTEGER; s: REAL_64; a_sticking: DRUM_STICKING; a_now, a_loop_a, a_loop_b: REAL_64; a_has_loop, a_loop_on: BOOLEAN)
			-- Paint `a_sticking''s score at song time `a_now' into `w' by `h' from the context's origin,
			-- each note one hand plays lettered R or L above the staff.
		require
			has_size: w > 0 and h > 0
			scale_positive: s > 0.0
		local
			l_notation: DRUM_NOTATION
			l_margin, l_system_h, l_bar_w: REAL_64
			l_per_system, l_current, l_first, k: INTEGER
			l_score: DRUM_SCORE
		do
			l_score := a_sticking.score
			sticking := a_sticking
			forget_marks
			l_notation := notation_of (l_score)
			now := a_now
			c.save.clip_rectangle (0.0, 0.0, w, h).do_nothing
			c.set_color_hex (Paper).paint.do_nothing
			if l_notation.bars.is_empty then
				c.restore.do_nothing
			else
				l_margin := 18.0 * s
				space := ((h - 2.0 * l_margin) / (2.0 * System_spaces)).min (22.0 * s)
					-- A little smaller than the height allows, so two 4/4 bars fit on a line (Larry, 2026-11-29)
				space := space.min ((w - 2.0 * l_margin) / (2.0 * 16.0 * Sixteenth_spaces + Header_spaces + 2.0)).max (5.0 * s)
				l_system_h := System_spaces * space
				l_bar_w := 16.0 * Sixteenth_spaces * space
				l_per_system := ((w - 2.0 * l_margin - Header_spaces * space) / l_bar_w).floor.max (1).min (Most_bars_per_system)
				l_current := l_score.bar_at_seconds (a_now.max (0.0))
				l_first := ((l_current - 1) // l_per_system) * l_per_system + 1
				from k := 0 until k > 1 loop
					draw_system (c, l_notation, l_first + k * l_per_system, l_per_system, l_margin, l_margin + k * l_system_h, w - 2.0 * l_margin, s, a_loop_a, a_loop_b, a_has_loop, a_loop_on)
					k := k + 1
				end
				c.restore.do_nothing
			end
		end

feature -- Constants

	Paper: NATURAL_32 = 0xF3EFE6
	Ink: NATURAL_32 = 0x1B1B1F
	Struck: NATURAL_32 = 0xD7263D
	Cursor_color: NATURAL_32 = 0x2F81F7

	Most_bars_per_system: INTEGER = 4
	System_spaces: REAL_64 = 16.0
			-- A system's height, in staff spaces (the staff is 4, with room above for stems, beams and
			-- accents, and below for the feet's stems).
	Sixteenth_spaces: REAL_64 = 1.7
			-- The least width of a sixteenth, in staff spaces.
	Header_spaces: REAL_64 = 5.0
			-- Room for the clef and time signature at a system's start.

feature {NONE} -- Systems and bars

	space: REAL_64
			-- The distance between two staff lines, in device pixels, for this drawing.

	sticking: detachable DRUM_STICKING
			-- Whose hands the letters show.

	now: REAL_64
			-- The song time being drawn.

	draw_system (c: CAIRO_CONTEXT; a_notation: DRUM_NOTATION; a_first, a_count: INTEGER; x, y, w, s: REAL_64; a_loop_a, a_loop_b: REAL_64; a_has_loop, a_loop_on: BOOLEAN)
			-- The system of bars `a_first' .. `a_first' + `a_count' - 1 (those that exist), its staff's
			-- top line at `y' + 4 spaces.
		local
			l_top, l_x, l_bar_w, l_header: REAL_64
			b, i: INTEGER
			l_bar: DRUM_NOTATION_BAR
			l_show_meter: BOOLEAN
		do
			if a_first <= a_notation.bars.count then
				l_top := y + 6.5 * space
					-- Staff lines
				c.set_color_hex (Ink).set_line_width ((0.1 * space).max (1.0)).do_nothing
				from i := 0 until i > 4 loop
					c.draw_line (x, l_top + i * space, x + w, l_top + i * space).do_nothing
					i := i + 1
				end
					-- Percussion clef: two thick bars over the middle spaces
				c.fill_rect (x + 0.8 * space, l_top + space, 0.45 * space, 2.0 * space).fill_rect (x + 1.6 * space, l_top + space, 0.45 * space, 2.0 * space).do_nothing
				l_header := 3.0 * space
				l_bar := a_notation.bars [a_first]
				l_show_meter := a_first = 1 or else (a_notation.bars [a_first - 1].bar.numerator /= l_bar.bar.numerator or a_notation.bars [a_first - 1].bar.denominator /= l_bar.bar.denominator)
				if l_show_meter then
					draw_meter (c, l_bar.bar, x + l_header, l_top)
					l_header := l_header + 2.4 * space
				end
				l_bar_w := (w - l_header) / a_count
				from b := a_first until b > (a_first + a_count - 1).min (a_notation.bars.count) loop
					l_x := x + l_header + (b - a_first) * l_bar_w
					draw_bar (c, a_notation.bars [b], l_x, l_top, l_bar_w, a_notation.score, a_loop_a, a_loop_b, a_has_loop, a_loop_on)
					b := b + 1
				end
					-- The closing bar line of the system
				c.set_color_hex (Ink).set_line_width ((0.12 * space).max (1.0)).draw_line (x + w, l_top, x + w, l_top + 4.0 * space).do_nothing
			end
		end

	draw_meter (c: CAIRO_CONTEXT; a_bar: DRUM_BAR; x, a_top: REAL_64)
			-- The time signature of `a_bar' at `x'.
		local
			l_top, l_bottom: STRING
		do
			l_top := a_bar.numerator.out
			l_bottom := a_bar.denominator.out
			c.select_font (font_family, 0, 1).set_font_size (2.6 * space).set_color_hex (Ink).do_nothing
			c.move_to (x + (1.6 * space - c.text_width (l_top)) / 2.0, a_top + 1.95 * space).show_text (l_top).do_nothing
			c.move_to (x + (1.6 * space - c.text_width (l_bottom)) / 2.0, a_top + 3.95 * space).show_text (l_bottom).do_nothing
		end

	draw_bar (c: CAIRO_CONTEXT; a_bar: DRUM_NOTATION_BAR; x, a_top, w: REAL_64; a_score: DRUM_SCORE; a_loop_a, a_loop_b: REAL_64; a_has_loop, a_loop_on: BOOLEAN)
			-- Bar `a_bar' from `x', `w' wide.
		local
			l_pad, l_unit, l_cursor, l_from, l_to: REAL_64
			l_tick: REAL_64
			l_empty: BOOLEAN
		do
			l_pad := 1.2 * space
			l_unit := (w - 2.0 * l_pad) / a_bar.length_in_sixteenths.max (1)
				-- The loop band over this bar's share of it
			if a_has_loop and then a_loop_b > a_bar.bar.start_seconds and then a_loop_a < a_bar.bar.end_seconds then
				l_from := x_of_seconds (a_score, a_bar, a_loop_a.max (a_bar.bar.start_seconds), x, l_pad, l_unit)
				l_to := x_of_seconds (a_score, a_bar, a_loop_b.min (a_bar.bar.end_seconds), x, l_pad, l_unit)
				if a_loop_a <= a_bar.bar.start_seconds then
					l_from := x
				end
				if a_loop_b >= a_bar.bar.end_seconds then
					l_to := x + w
				end
				if a_loop_on then
					c.set_color_rgba (0.96, 0.65, 0.14, 0.20).do_nothing
				else
					c.set_color_rgba (0.5, 0.5, 0.55, 0.12).do_nothing
				end
				c.fill_rect (l_from, a_top - 3.0 * space, l_to - l_from, 10.0 * space).do_nothing
			end
				-- The cursor
			if now >= a_bar.bar.start_seconds and now < a_bar.bar.end_seconds then
				l_tick := a_score.time_map.tick_at (now)
				l_cursor := x + l_pad + (l_tick - a_bar.bar.start_tick) / (a_score.ticks_per_quarter / 4.0) * l_unit
				c.set_color_hex (Cursor_color).push_group.fill_rect (l_cursor - 0.9 * space, a_top - 3.0 * space, 1.8 * space, 10.0 * space).pop_group_to_source.paint_alpha (0.22).do_nothing
				c.set_color_hex (Cursor_color).set_line_width ((0.18 * space).max (1.5)).draw_line (l_cursor, a_top - 3.0 * space, l_cursor, a_top + 7.0 * space).do_nothing
			end
				-- The bar number and the bar line at its end
			c.select_font (font_family, 2, 0).set_font_size (1.1 * space).set_color_rgba (0.1, 0.1, 0.12, 0.6).do_nothing
			c.move_to (x + 0.2 * space, a_top - 0.6 * space).show_text (a_bar.bar.number.out).do_nothing
			c.set_color_hex (Ink).set_line_width ((0.12 * space).max (1.0)).draw_line (x + w, a_top, x + w, a_top + 4.0 * space).do_nothing
			l_empty := across a_bar.beats as ic all ic.hands.count = 1 and ic.hands [1].is_rest and ic.feet.count = 1 and ic.feet [1].is_rest end
			if l_empty then
					-- A whole rest hanging from the fourth line
				c.set_color_hex (Ink).fill_rect (x + w / 2.0 - 0.6 * space, a_top + space, 1.2 * space, 0.5 * space).do_nothing
			else
				across a_bar.beats as ic loop
					draw_voice (c, ic, ic.hands, True, x + l_pad + ic.offset_in_sixteenths * l_unit, a_top, l_unit)
					draw_voice (c, ic, ic.feet, False, x + l_pad + ic.offset_in_sixteenths * l_unit, a_top, l_unit)
				end
			end
		end

	x_of_seconds (a_score: DRUM_SCORE; a_bar: DRUM_NOTATION_BAR; a_seconds, x, a_pad, a_unit: REAL_64): REAL_64
			-- The x of `a_seconds' inside `a_bar'.
		do
			Result := x + a_pad + (a_score.time_map.tick_at (a_seconds.max (0.0)) - a_bar.bar.start_tick) / (a_score.ticks_per_quarter / 4.0) * a_unit
		end

feature {NONE} -- Voices

	draw_voice (c: CAIRO_CONTEXT; a_beat: DRUM_NOTATION_BEAT; a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT]; a_up: BOOLEAN; x, a_top, a_unit: REAL_64)
			-- One voice of a beat starting at `x': its notes, stems, beams or flags, dots and rests.
		local
			l_xs: ARRAYED_LIST [REAL_64]
			l_tips: ARRAYED_LIST [REAL_64]
			l_beamed: ARRAYED_LIST [INTEGER]
			l_scale, l_x, l_beam_y, l_tip: REAL_64
			i: INTEGER
		do
			if a_beat.is_triplet then
				l_scale := 4.0 / 3.0
			else
				l_scale := 1.0
			end
			create l_xs.make (a_voice.count)
			create l_tips.make (a_voice.count)
			create l_beamed.make (a_voice.count)
			from i := 1 until i > a_voice.count loop
				l_x := x + a_voice [i].at * l_scale * a_unit + 0.35 * space
				l_xs.extend (l_x)
				if a_voice [i].is_rest then
					l_tips.extend (0.0)
					if a_up then
						draw_rest (c, a_beat, a_voice [i], l_x, a_top)
					end
				else
					l_tips.extend (draw_note (c, a_voice [i], l_x, a_top, a_up))
					if a_up then
						draw_sticking (c, a_voice [i], l_x, a_top)
					end
					if is_short (a_beat, a_voice [i]) then
						l_beamed.extend (i)
					end
				end
				i := i + 1
			end
				-- Stems, and a beam across the short notes when there are two or more
			if l_beamed.count >= 2 then
				l_beam_y := l_tips [l_beamed.first]
				across l_beamed as ic loop
					if a_up then
						l_beam_y := l_beam_y.min (l_tips [ic])
					else
						l_beam_y := l_beam_y.max (l_tips [ic])
					end
				end
			end
			from i := 1 until i > a_voice.count loop
				if not a_voice [i].is_rest then
					if l_beamed.count >= 2 and l_beamed.has (i) then
						l_tip := l_beam_y
					else
						l_tip := l_tips [i]
					end
					draw_stem (c, a_voice [i], l_xs [i], l_tip, a_top, a_up)
					if l_beamed.count < 2 and is_short (a_beat, a_voice [i]) then
						draw_flags (c, l_xs [i], l_tip, beams_of (a_beat, a_voice [i]), a_up)
					end
				end
				i := i + 1
			end
			if l_beamed.count >= 2 then
				draw_beams (c, a_beat, a_voice, l_beamed, l_xs, l_beam_y, a_up)
				if a_beat.is_triplet then
					c.select_font (font_family, 2, 1).set_font_size (1.3 * space).set_color_hex (Ink).do_nothing
					if a_up then
						c.move_to ((l_xs [l_beamed.first] + l_xs [l_beamed.last]) / 2.0 + stem_dx (True) - 0.3 * space, l_beam_y - 0.6 * space).show_text ("3").do_nothing
					else
						c.move_to ((l_xs [l_beamed.first] + l_xs [l_beamed.last]) / 2.0 + stem_dx (False) - 0.3 * space, l_beam_y + 1.6 * space).show_text ("3").do_nothing
					end
				end
			end
		end

	draw_sticking (c: CAIRO_CONTEXT; a_event: DRUM_NOTATION_EVENT; x, a_top: REAL_64)
			-- R or L above the staff over `a_event' when one hand plays it.
		local
			l_hit, l_hands, i: INTEGER
		do
			if attached sticking as al_sticking then
				across a_event.hits as ic loop
					i := al_sticking.index_of (ic)
					if i > 0 and then al_sticking.is_hand_hit (i) then
						l_hands := l_hands + 1
						l_hit := i
					end
				end
				if l_hands = 1 then
					draw_hand_letter (c, font_family, al_sticking, l_hit, x, a_top - 6.0 * space, 1.25 * space, True)
				end
			end
		end

	draw_note (c: CAIRO_CONTEXT; a_event: DRUM_NOTATION_EVENT; x, a_top: REAL_64; a_up: BOOLEAN): REAL_64
			-- The noteheads of `a_event' at `x'; the y its stem would end at on its own.
		local
			l_low, l_high, y: REAL_64
			l_step: INTEGER
			l_color: NATURAL_32
		do
			l_low := -1.0e9
			l_high := 1.0e9
			across a_event.hits as ic loop
				l_step := staff_step (ic.voice)
				y := y_of_step (l_step, a_top)
				l_low := l_low.max (y)
				l_high := l_high.min (y)
				if now >= ic.seconds and now - ic.seconds < 0.15 then
					l_color := Struck
				else
					l_color := Ink
				end
				draw_ledgers (c, l_step, x, a_top)
				c.set_color_hex (l_color).do_nothing
				if is_cymbal (ic.voice) then
					draw_x_head (c, x, y)
				else
					draw_filled_head (c, x, y)
				end
				if ic.velocity < 40 and not is_cymbal (ic.voice) then
					c.set_color_hex (l_color).set_line_width ((0.1 * space).max (1.0)).do_nothing
					c.new_path.arc (x + 0.15 * space, y, 0.95 * space, 0.75 * Pi, 1.25 * Pi).stroke.do_nothing
					c.new_path.arc (x - 0.15 * space, y, 0.95 * space, -0.25 * Pi, 0.25 * Pi).stroke.do_nothing
				end
				if ic.voice = Hi_hat_open then
					c.set_line_width ((0.1 * space).max (1.0)).stroke_circle (x, y - 1.4 * space, 0.35 * space).do_nothing
				end
				if ic.velocity > 110 and a_up then
					c.set_line_width ((0.12 * space).max (1.0)).do_nothing
					c.new_path.move_to (x - 0.6 * space, l_high - 5.2 * space).line_to (x + 0.6 * space, l_high - 4.9 * space).line_to (x - 0.6 * space, l_high - 4.6 * space).stroke.do_nothing
				end
			end
			if is_dotted (a_event) then
				c.set_color_hex (Ink).fill_circle (x + 1.0 * space, (if a_up then l_high else l_low end) - 0.25 * space, 0.16 * space).do_nothing
			end
			if a_up then
				Result := l_high - 3.5 * space
			else
				Result := l_low + 3.5 * space
			end
		end

	draw_stem (c: CAIRO_CONTEXT; a_event: DRUM_NOTATION_EVENT; x, a_tip, a_top: REAL_64; a_up: BOOLEAN)
			-- The stem of `a_event' from its far notehead to `a_tip'.
		local
			l_end: REAL_64
		do
			if a_up then
				l_end := -1.0e9
				across a_event.hits as ic loop
					l_end := l_end.max (y_of_step (staff_step (ic.voice), a_top))
				end
			else
				l_end := 1.0e9
				across a_event.hits as ic loop
					l_end := l_end.min (y_of_step (staff_step (ic.voice), a_top))
				end
			end
			c.set_color_hex (Ink).set_line_width ((0.11 * space).max (1.0)).draw_line (x + stem_dx (a_up), l_end, x + stem_dx (a_up), a_tip).do_nothing
		end

	draw_beams (c: CAIRO_CONTEXT; a_beat: DRUM_NOTATION_BEAT; a_voice: ARRAYED_LIST [DRUM_NOTATION_EVENT]; a_beamed: ARRAYED_LIST [INTEGER]; a_xs: ARRAYED_LIST [REAL_64]; a_y: REAL_64; a_up: BOOLEAN)
			-- The primary beam across `a_beamed', and second beams joining sixteenths (a stub for one alone).
		local
			l_thick, l_second, l_dx: REAL_64
			k, i, j: INTEGER
		do
			l_thick := 0.5 * space
			l_dx := stem_dx (a_up)
			if a_up then
				l_second := a_y + 0.8 * space
				c.set_color_hex (Ink).fill_rect (a_xs [a_beamed.first] + l_dx, a_y, a_xs [a_beamed.last] - a_xs [a_beamed.first], l_thick).do_nothing
			else
				l_second := a_y - 0.8 * space - l_thick
				c.set_color_hex (Ink).fill_rect (a_xs [a_beamed.first] + l_dx, a_y - l_thick, a_xs [a_beamed.last] - a_xs [a_beamed.first], l_thick).do_nothing
			end
			from k := 1 until k > a_beamed.count loop
				i := a_beamed [k]
				if beams_of (a_beat, a_voice [i]) >= 2 then
					if k < a_beamed.count and then beams_of (a_beat, a_voice [a_beamed [k + 1]]) >= 2 then
						j := a_beamed [k + 1]
						c.fill_rect (a_xs [i] + l_dx, l_second, a_xs [j] - a_xs [i], l_thick).do_nothing
					elseif not (k > 1 and then beams_of (a_beat, a_voice [a_beamed [k - 1]]) >= 2) then
							-- A sixteenth alone among eighths: a stub toward its neighbor
						if k = a_beamed.count then
							c.fill_rect (a_xs [i] + l_dx - 1.0 * space, l_second, 1.0 * space, l_thick).do_nothing
						else
							c.fill_rect (a_xs [i] + l_dx, l_second, 1.0 * space, l_thick).do_nothing
						end
					end
				end
				k := k + 1
			end
		end

	draw_flags (c: CAIRO_CONTEXT; x, a_tip: REAL_64; a_count: INTEGER; a_up: BOOLEAN)
			-- `a_count' flags on a lone short note's stem.
		local
			k: INTEGER
			l_x, l_y, l_sign: REAL_64
		do
			l_x := x + stem_dx (a_up)
			if a_up then
				l_sign := 1.0
			else
				l_sign := -1.0
			end
			c.set_color_hex (Ink).set_line_width ((0.22 * space).max (1.5)).do_nothing
			from k := 0 until k >= a_count loop
				l_y := a_tip + l_sign * k * 0.9 * space
				c.new_path.move_to (l_x, l_y).curve_to (l_x + 0.3 * space, l_y + l_sign * 0.9 * space, l_x + 1.3 * space, l_y + l_sign * 1.2 * space, l_x + 0.8 * space, l_y + l_sign * 2.4 * space).stroke.do_nothing
				k := k + 1
			end
		end

	draw_rest (c: CAIRO_CONTEXT; a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT; x, a_top: REAL_64)
			-- A rest of `a_event''s length at `x', in the upper staff.
		local
			l_beams: INTEGER
			y: REAL_64
		do
			c.set_color_hex (Ink).set_line_width ((0.16 * space).max (1.2)).do_nothing
			y := a_top + 2.0 * space
			if a_event.length >= quarter_units (a_beat) then
					-- A quarter rest: a zigzag down the middle of the staff
				c.new_path.move_to (x - 0.2 * space, y - 1.4 * space).line_to (x + 0.5 * space, y - 0.6 * space).line_to (x - 0.1 * space, y + 0.1 * space).line_to (x + 0.5 * space, y + 0.8 * space).stroke.do_nothing
				c.new_path.move_to (x + 0.5 * space, y + 0.8 * space).curve_to (x - 0.4 * space, y + 0.5 * space, x - 0.4 * space, y + 1.3 * space, x + 0.1 * space, y + 1.5 * space).stroke.do_nothing
			else
				l_beams := beams_of (a_beat, a_event)
					-- An eighth or sixteenth rest: a slanted stem with a dot for each beam
				c.draw_line (x + 0.6 * space, y - 0.6 * space, x, y + 1.2 * space).do_nothing
				c.fill_circle (x - 0.05 * space, y - 0.55 * space, 0.28 * space).do_nothing
				if l_beams >= 2 then
					c.fill_circle (x - 0.25 * space, y + 0.3 * space, 0.28 * space).do_nothing
				end
				if is_dotted (a_event) then
					c.fill_circle (x + 1.0 * space, y - 0.4 * space, 0.16 * space).do_nothing
				end
			end
		end

	draw_x_head (c: CAIRO_CONTEXT; x, y: REAL_64)
			-- A cymbal's x notehead.
		do
			c.set_line_width ((0.16 * space).max (1.2)).do_nothing
			c.draw_line (x - 0.45 * space, y - 0.45 * space, x + 0.45 * space, y + 0.45 * space).draw_line (x - 0.45 * space, y + 0.45 * space, x + 0.45 * space, y - 0.45 * space).do_nothing
		end

	draw_filled_head (c: CAIRO_CONTEXT; x, y: REAL_64)
			-- A drum's filled oval notehead, tilted.
		do
			c.save.translate (x, y).rotate (-0.35).scale (0.62 * space, 0.44 * space).fill_circle (0.0, 0.0, 1.0).restore.do_nothing
		end

	draw_ledgers (c: CAIRO_CONTEXT; a_step: INTEGER; x, a_top: REAL_64)
			-- Ledger lines a note at `a_step' needs above or below the staff.
		local
			k: INTEGER
		do
			c.set_color_hex (Ink).set_line_width ((0.1 * space).max (1.0)).do_nothing
			from k := 6 until k > a_step loop
				c.draw_line (x - 0.9 * space, y_of_step (k, a_top), x + 0.9 * space, y_of_step (k, a_top)).do_nothing
				k := k + 2
			end
			from k := -6 until k < a_step loop
				c.draw_line (x - 0.9 * space, y_of_step (k, a_top), x + 0.9 * space, y_of_step (k, a_top)).do_nothing
				k := k - 2
			end
		end

feature {NONE} -- Reading lengths

	quarter_units (a_beat: DRUM_NOTATION_BEAT): INTEGER
			-- Grid units in a quarter note for `a_beat'.
		do
			if a_beat.is_triplet then
				Result := 3
			else
				Result := 4
			end
		end

	is_short (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): BOOLEAN
			-- Is `a_event' shorter than a quarter (beamed or flagged)? A triplet quarter is not.
		do
			if a_beat.is_triplet then
				Result := a_event.length = 1
			else
				Result := a_event.length < 4
			end
		end

	beams_of (a_beat: DRUM_NOTATION_BEAT; a_event: DRUM_NOTATION_EVENT): INTEGER
			-- 2 for a sixteenth, 1 for an eighth or dotted eighth (or a triplet eighth), 0 otherwise.
		do
			if a_beat.is_triplet then
				if a_event.length = 1 then
					Result := 1
				end
			elseif a_event.length = 1 then
				Result := 2
			elseif a_event.length <= 3 then
				Result := 1
			end
		end

	is_dotted (a_event: DRUM_NOTATION_EVENT): BOOLEAN
			-- A dotted eighth (3 sixteenths) or a dotted quarter (6)?
		do
			Result := a_event.length = 3 or a_event.length = 6
		end

feature {NONE} -- The staff

	staff_step (a_voice: INTEGER): INTEGER
			-- Where `a_voice' sits: steps above the middle line (B4 = 0; lines at -4, -2, 0, 2, 4).
		do
			inspect a_voice
			when Crash, Crash_2, China, Splash then Result := 6
			when Hi_hat_open, Hi_hat_closed then Result := 5
			when Ride, Ride_bell then Result := 4
			when Rack_tom_1 then Result := 3
			when Rack_tom_2 then Result := 2
			when Snare, Side_stick, Clap then Result := 1
			when Floor_tom_1 then Result := -1
			when Floor_tom_2 then Result := -2
			when Kick then Result := -3
			when Hi_hat_pedal then Result := -5
			when Cowbell, Tambourine then Result := 7
			else Result := 1
			end
		end

	y_of_step (a_step: INTEGER; a_top: REAL_64): REAL_64
			-- The y of staff step `a_step', the top line at `a_top'.
		do
			Result := a_top + 2.0 * space - a_step * space / 2.0
		end

	stem_dx (a_up: BOOLEAN): REAL_64
			-- Where a stem leaves the notehead: its right side going up, its left going down.
		do
			if a_up then
				Result := 0.55 * space
			else
				Result := -0.55 * space
			end
		end

feature {NONE} -- Implementation

	notation_of (a_score: DRUM_SCORE): DRUM_NOTATION
			-- `a_score' written out, once per score.
		do
			if attached kept as al_kept and then al_kept.score = a_score then
				Result := al_kept
			else
				create Result.make (a_score)
				kept := Result
			end
		end

	kept: detachable DRUM_NOTATION
			-- The last score written out.

	font_family: STRING_32
			-- The font for numbers.

end
