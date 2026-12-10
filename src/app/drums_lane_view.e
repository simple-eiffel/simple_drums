note
	description: "[
		The lane view (step 2d): one lane for each drum the part uses, cymbals at the top and the
		kick at the bottom, its name at the left. Hits ride toward a play line from the right and
		flash as they cross it; what has been played fades. Bar lines (numbered) and beat lines
		come from the score's bars, and the loop shows as a band. Time runs at the song's pace,
		so slowing the song slows the lanes.

		For editing (step 3f) the view remembers where it drew each hit and its lanes, so a click finds
		the hit under it (`hit_near'), or the drum and the time of an empty place (`voice_at', `seconds_at');
		the hit `selected_hit' gets a ring. A hit is fainter the weaker it is.
	]"
	author: "Larry Rix"

class
	DRUMS_LANE_VIEW

inherit
	DRUM_VOICE

	DRUMS_HAND_MARKS

create
	make

feature {NONE} -- Initialization

	make (a_font_family: READABLE_STRING_GENERAL)
			-- A lane view writing in `a_font_family'.
		do
			font_family := a_font_family.to_string_32
			create hit_marks.make (64)
			create drawn_voices.make (0)
		end

feature -- Drawing

	draw (c: CAIRO_CONTEXT; w, h: INTEGER; s: REAL_64; a_sticking: DRUM_STICKING; a_now: REAL_64; a_loop_a, a_loop_b: REAL_64; a_has_loop, a_loop_on: BOOLEAN)
			-- Paint the lanes for `a_sticking''s score, each hand hit lettered R or L, at song time `a_now' into `w' by `h' from the context's
			-- origin, `s' device pixels to a logical one; a loop from `a_loop_a' to `a_loop_b' when
			-- `a_has_loop' (brighter when `a_loop_on').
		require
			has_size: w > 0 and h > 0
			scale_positive: s > 0.0
		local
			l_voices: ARRAYED_LIST [INTEGER]
			l_lane: ARRAY [INTEGER]
			l_label, l_play, l_pixels_per_second, l_lane_h, l_top, x, y, l_age, l_alpha, l_size: REAL_64
			i, b, k: INTEGER
			l_hit: DRUM_HIT
			l_bar: DRUM_BAR
			l_score: DRUM_SCORE
			l_letter: REAL_64
		do
			l_score := a_sticking.score
			forget_marks
			hit_marks.wipe_out
			create drawn_voices.make (0)
			drawn_pixels_per_second := 0.0
			c.save.clip_rectangle (0.0, 0.0, w, h).do_nothing
			c.set_color_hex (Lane_background).paint.do_nothing
				-- The lanes in use, in voice order.
			create l_lane.make_filled (0, 1, Count)
			create l_voices.make (Count)
			from i := 1 until i > Count loop
				if l_score.count_of_voice (i) > 0 then
					l_voices.extend (i)
					l_lane [i] := l_voices.count
				end
				i := i + 1
			end
			if l_voices.is_empty then
				c.select_font (font_family, 0, 0).set_font_size (15.0 * s).set_color_rgb (0.62, 0.64, 0.70).do_nothing
				c.move_to (12.0 * s, h / 2.0).show_text ("The score has no hits").do_nothing
			else
				l_label := (Label_width * s).min (w / 4.0)
				l_play := l_label + (w - l_label) * Play_line_at
				l_pixels_per_second := (w - l_play) / Seconds_ahead
				l_lane_h := (h / l_voices.count).min (Lane_max * s)
				l_top := (h - l_lane_h * l_voices.count) / 2.0
				drawn_voices := l_voices
				drawn_left := l_label
				drawn_play := l_play
				drawn_pixels_per_second := l_pixels_per_second
				drawn_top := l_top
				drawn_lane_height := l_lane_h
				drawn_now := a_now
					-- Lane stripes and names.
				across l_voices as ic loop
					y := l_top + (@ic.target_index - 1) * l_lane_h
					if @ic.target_index \\ 2 = 0 then
						c.set_color_rgba (1.0, 1.0, 1.0, 0.035).fill_rect (0.0, y, w, l_lane_h).do_nothing
					end
					c.select_font (font_family, 0, 0).set_font_size ((l_lane_h * 0.42).min (13.0 * s)).set_color_hex (color_of (ic)).do_nothing
					c.move_to (8.0 * s, y + l_lane_h * 0.5 + (l_lane_h * 0.42).min (13.0 * s) * 0.35).show_text (voice_name (ic)).do_nothing
				end
				c.clip_rectangle (l_label, 0.0, w - l_label, h).do_nothing
					-- The loop.
				if a_has_loop then
					if a_loop_on then
						c.set_color_rgba (0.96, 0.65, 0.14, 0.16).do_nothing
					else
						c.set_color_rgba (0.70, 0.70, 0.75, 0.08).do_nothing
					end
					c.fill_rect (l_play + (a_loop_a - a_now) * l_pixels_per_second, 0.0, (a_loop_b - a_loop_a) * l_pixels_per_second, h).do_nothing
				end
					-- Bars and beats.
				from
					b := l_score.bar_at_seconds ((a_now - Seconds_behind).max (0.0))
				until
					b > l_score.bar_count or else l_score.bar (b).start_seconds > a_now + Seconds_ahead
				loop
					l_bar := l_score.bar (b)
					from k := 0 until k >= l_bar.numerator loop
						x := l_play + (l_score.time_map.seconds_at (l_bar.start_tick + (l_bar.end_tick - l_bar.start_tick) * k / l_bar.numerator) - a_now) * l_pixels_per_second
						if k = 0 then
							c.set_color_rgba (1.0, 1.0, 1.0, 0.30).set_line_width (1.5 * s).draw_line (x, 0.0, x, h).do_nothing
							c.select_font (font_family, 0, 0).set_font_size (11.0 * s).set_color_rgba (1.0, 1.0, 1.0, 0.55).do_nothing
							c.move_to (x + 3.0 * s, 12.0 * s).show_text (l_bar.number.out).do_nothing
						else
							c.set_color_rgba (1.0, 1.0, 1.0, 0.10).set_line_width (1.0 * s).draw_line (x, 0.0, x, h).do_nothing
						end
						k := k + 1
					end
					b := b + 1
				end
					-- Hits.
				from
					i := l_score.first_hit_from ((a_now - Seconds_behind).max (0.0))
				until
					i > l_score.hit_count or else l_score.hit (i).seconds > a_now + Seconds_ahead
				loop
					l_hit := l_score.hit (i)
					x := l_play + (l_hit.seconds - a_now) * l_pixels_per_second
					y := l_top + (l_lane [l_hit.voice] - 0.5) * l_lane_h
					l_age := a_now - l_hit.seconds
					l_alpha := 0.35 + 0.65 * l_hit.velocity / 127.0
					if l_age > Flash_seconds then
						l_alpha := l_alpha * 0.35
					end
					l_size := l_lane_h * 0.62
					if l_age >= -Flash_seconds and l_age <= Flash_seconds then
						l_size := l_size * 1.25
						c.set_color_rgba (1.0, 1.0, 1.0, 0.9).fill_circle (x, y, l_size * 0.62).do_nothing
					end
					c.set_color_hex (color_of (l_hit.voice)).do_nothing
					c.push_group.do_nothing
					if is_foot (l_hit.voice) then
						c.fill_circle (x, y, l_size * 0.45).do_nothing
					else
						c.rounded_rectangle (x - l_size * 0.22, y - l_size * 0.5, l_size * 0.44, l_size, l_size * 0.15).fill.do_nothing
					end
					c.pop_group_to_source.paint_alpha (l_alpha).do_nothing
					if x >= l_label then
						hit_marks.extend ([x, y, i])
					end
					if i = selected_hit then
						c.set_color_rgb (1.0, 1.0, 1.0).set_line_width (2.0 * s).rounded_rectangle (x - l_size * 0.42, y - l_size * 0.66, l_size * 0.84, l_size * 1.32, l_size * 0.2).stroke.do_nothing
					end
					if a_sticking.is_hand_hit (i) and x >= l_label then
						l_letter := (l_lane_h * 0.42).min (14.0 * s).max (8.0 * s)
						draw_hand_letter (c, font_family, a_sticking, i, x + l_size * 0.22 + l_letter * 0.6, y, l_letter, False)
					end
					i := i + 1
				end
					-- The play line.
				c.set_color_rgb (1.0, 1.0, 1.0).set_line_width (2.0 * s).draw_line (l_play, 0.0, l_play, h).do_nothing
			end
			c.restore.do_nothing
		end

feature -- Editing

	selected_hit: INTEGER
			-- The hit drawn with a ring; 0 when none.

	set_selected_hit (a_hit: INTEGER)
			-- Ring hit `a_hit' (0: none).
		require
			not_negative: a_hit >= 0
		do
			selected_hit := a_hit
		ensure
			set: selected_hit = a_hit
		end

	hit_near (x, y, a_reach: REAL_64): INTEGER
			-- The hit drawn nearest (`x', `y') in the view's own device pixels, within `a_reach'; 0 when none.
		local
			l_best, l_distance: REAL_64
		do
			l_best := a_reach * a_reach
			across hit_marks as ic loop
				l_distance := (ic.x - x) * (ic.x - x) + (ic.y - y) * (ic.y - y)
				if l_distance <= l_best then
					l_best := l_distance
					Result := ic.hit
				end
			end
		ensure
			not_negative: Result >= 0
		end

	voice_at (x, y: REAL_64): INTEGER
			-- The drum whose lane the last drawing put at (`x', `y'), right of the names; 0 when none.
		local
			l_lane: INTEGER
		do
			if drawn_pixels_per_second > 0.0 and drawn_lane_height > 0.0 and x >= drawn_left and y >= drawn_top then
				l_lane := ((y - drawn_top) / drawn_lane_height).floor + 1
				if l_lane >= 1 and l_lane <= drawn_voices.count then
					Result := drawn_voices [l_lane]
				end
			end
		ensure
			none_or_valid: Result = 0 or is_valid (Result)
		end

	seconds_at (x: REAL_64): REAL_64
			-- The song time the last drawing put at `x'.
		require
			drawn: voice_at (x, drawn_top) > 0
		do
			Result := drawn_now + (x - drawn_play) / drawn_pixels_per_second
		end

	drawn_top: REAL_64
			-- Where the last drawing's first lane begins.

feature -- Access

	color_of (a_voice: INTEGER): NATURAL_32
			-- The color of `a_voice'.
		do
			inspect a_voice
			when Crash, Crash_2, China, Splash then
				Result := 0xF2C14E
			when Ride, Ride_bell then
				Result := 0xE09F3E
			when Hi_hat_open, Hi_hat_closed, Hi_hat_pedal then
				Result := 0x4ECDC4
			when Rack_tom_1, Rack_tom_2, Floor_tom_1, Floor_tom_2 then
				Result := 0xF08A4B
			when Snare, Side_stick, Clap then
				Result := 0xEF476F
			when Kick then
				Result := 0xA77BEA
			else
				Result := 0xA0A4B8
			end
		end

feature -- Constants

	Seconds_ahead: REAL_64 = 3.0
			-- How much of the song is shown past the play line.

	Seconds_behind: REAL_64 = 0.8
			-- How much is shown before it.

	Play_line_at: REAL_64 = 0.2
			-- Where the play line sits, as a share of the lanes' width.

	Flash_seconds: REAL_64 = 0.07
			-- How long a hit glows on each side of the play line.

	Label_width: REAL_64 = 92.0
			-- The names' column, in logical pixels.

	Lane_max: REAL_64 = 44.0
			-- The tallest a lane gets, in logical pixels.

	Lane_background: NATURAL_32 = 0x14161C
			-- Behind the lanes.

feature {NONE} -- Implementation

	font_family: STRING_32
			-- The font for names and bar numbers.

	hit_marks: ARRAYED_LIST [TUPLE [x, y: REAL_64; hit: INTEGER]]
			-- Where the last drawing put each hit.

	drawn_voices: ARRAYED_LIST [INTEGER]
			-- The lanes of the last drawing, top to bottom.

	drawn_left, drawn_play, drawn_pixels_per_second, drawn_lane_height, drawn_now: REAL_64
			-- The last drawing's names' width, play line, scale, lane height and song time.

end
