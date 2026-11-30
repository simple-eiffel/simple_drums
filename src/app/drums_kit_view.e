note
	description: "[
		The kit view (step 2g): Larry's kit, an Alesis Nitro Max with four toms, drawn plainly with no
		maker's marks, seen from above and behind as he sits. Laid out from his photo of 2026-11-29 (the
		kit collapsed to save space): light gray mesh heads in black rims with silver lugs; black rubber
		cymbal pads with a textured edge zone; a black rack. The snare at the bottom left of center, the
		two rack toms side by side at the top, floor tom 1 right of center, floor tom 2 large at the
		bottom right; the hi-hat low at the left by the module, the crash at the top left, the ride at
		the right, crash 2 at the top right (Larry: "two crashes and 1 ride"); the kick pad and
		its pedal under the snare, the hi-hat pedal at the left, the throne at the bottom.

		Two sticks play the hits the sticking gives each hand: a stick swings in an arc from the pad it
		last struck to the next one and lands on the hit's moment, higher for a harder hit; between hits
		it rests just above the last pad; with nothing to play the right stick waits over the hi-hat and
		the left over the snare. The right foot presses the kick pedal on each kick and the beater
		swings; the left foot holds the hi-hat closed, lifts it for open notes (the top cymbal rises
		toward the viewer) and presses on pedal notes. A pad glows for a moment when struck, brighter
		for a harder hit.

		Drawn in a design space of `Design_width' by `Design_height', scaled to fit and centered.
	]"
	author: "Larry Rix"

class
	DRUMS_KIT_VIEW

inherit
	DRUM_VOICE

	DOUBLE_MATH
		export
			{NONE} all
		end

create
	make

feature {NONE} -- Initialization

	make (a_font_family: READABLE_STRING_GENERAL)
			-- A kit view writing in `a_font_family'.
		do
			font_family := a_font_family.to_string_32
			create right_hits.make (0)
			create left_hits.make (0)
			create kick_hits.make (0)
			create hat_hits.make (0)
		end

feature -- Drawing

	draw (c: CAIRO_CONTEXT; w, h: INTEGER; s: REAL_64; a_sticking: DRUM_STICKING; a_now: REAL_64)
			-- Paint the kit playing `a_sticking''s score with its hands at song time `a_now' into `w' by
			-- `h' from the context's origin.
		require
			has_size: w > 0 and h > 0
			scale_positive: s > 0.0
		local
			l_fit: REAL_64
		do
			prepare (a_sticking)
			c.save.clip_rectangle (0.0, 0.0, w, h).do_nothing
			c.set_color_hex (Background).paint.do_nothing
			l_fit := (w / Design_width).min (h / Design_height)
			c.translate ((w - Design_width * l_fit) / 2.0, (h - Design_height * l_fit) / 2.0).scale (l_fit, l_fit).do_nothing
			draw_rack (c)
			draw_module (c)
			draw_kick (c, a_now)
			draw_pedals (c, a_now)
			draw_cymbal (c, Extra_x, Extra_y, Extra_r, glow (Crash_2, a_now), 0x1F6FEB)
			draw_cymbal (c, Crash_x, Crash_y, Crash_r, glow (Crash, a_now) + glow (China, a_now) + glow (Splash, a_now), 0x1F6FEB)
			draw_pad (c, Rack_1_x, Rack_1_y, Rack_r, glow (Rack_tom_1, a_now), 0xF08A4B, "1")
			draw_pad (c, Rack_2_x, Rack_2_y, Rack_r, glow (Rack_tom_2, a_now), 0xF08A4B, "2")
			draw_pad (c, Floor_1_x, Floor_1_y, Floor_1_r, glow (Floor_tom_1, a_now), 0xF08A4B, "3")
			draw_hi_hat (c, a_now)
			draw_cymbal (c, Ride_x, Ride_y, Ride_r, glow (Ride, a_now) + glow (Ride_bell, a_now) + glow (Cowbell, a_now), 0xE0A43E)
			draw_pad (c, Snare_x, Snare_y, Snare_r, glow (Snare, a_now) + glow (Side_stick, a_now) + glow (Clap, a_now) + glow (Tambourine, a_now) + glow (Other, a_now), 0xEF476F, "")
			draw_pad (c, Floor_2_x, Floor_2_y, Floor_2_r, glow (Floor_tom_2, a_now), 0xF08A4B, "4")
			draw_throne (c)
			draw_stick (c, left_hits, a_now, Left_rest_x, Left_rest_y, Left_shoulder_x, "L")
			draw_stick (c, right_hits, a_now, Right_rest_x, Right_rest_y, Right_shoulder_x, "R")
			c.restore.do_nothing
		end

feature -- Constants

	Design_width: REAL_64 = 1000.0
	Design_height: REAL_64 = 780.0

	Background: NATURAL_32 = 0x14161C

feature {NONE} -- Layout (design space, from Larry's photo; the drummer sits at the bottom)

	Snare_x: REAL_64 = 455.0
	Snare_y: REAL_64 = 500.0
	Snare_r: REAL_64 = 100.0
	Rack_1_x: REAL_64 = 495.0
	Rack_1_y: REAL_64 = 310.0
	Rack_r: REAL_64 = 80.0
	Rack_2_x: REAL_64 = 668.0
	Rack_2_y: REAL_64 = 288.0
	Floor_1_x: REAL_64 = 708.0
	Floor_1_y: REAL_64 = 455.0
			-- On the line from rack tom 2 to floor tom 2 (Larry, 2026-11-29)
	Floor_1_r: REAL_64 = 82.0
	Floor_2_x: REAL_64 = 752.0
	Floor_2_y: REAL_64 = 636.0
	Floor_2_r: REAL_64 = 100.0
	Hi_hat_x: REAL_64 = 318.0
	Hi_hat_y: REAL_64 = 330.0
	Hi_hat_r: REAL_64 = 96.0
	Crash_x: REAL_64 = 415.0
	Crash_y: REAL_64 = 138.0
	Crash_r: REAL_64 = 96.0
	Extra_x: REAL_64 = 737.0
	Extra_y: REAL_64 = 152.0
	Extra_r: REAL_64 = 104.0
	Ride_x: REAL_64 = 865.0
	Ride_y: REAL_64 = 365.0
			-- Moved with floor tom 1, keeping its place beside it
	Ride_r: REAL_64 = 100.0
	Kick_x: REAL_64 = 555.0
	Kick_y: REAL_64 = 612.0
	Kick_pedal_x: REAL_64 = 585.0
	Kick_pedal_y: REAL_64 = 560.0
	Hat_pedal_x: REAL_64 = 330.0
	Hat_pedal_y: REAL_64 = 630.0
	Throne_x: REAL_64 = 560.0
	Throne_y: REAL_64 = 835.0
	Module_x: REAL_64 = 230.0
	Module_y: REAL_64 = 455.0

	Left_rest_x: REAL_64 = 470.0
	Left_rest_y: REAL_64 = 470.0
	Right_rest_x: REAL_64 = 350.0
	Right_rest_y: REAL_64 = 350.0
	Left_shoulder_x: REAL_64 = 150.0
	Right_shoulder_x: REAL_64 = 700.0
	Shoulder_y: REAL_64 = 1000.0
			-- Where each stick points back toward: the left stick meets the snare at about 33 degrees
			-- (Larry, 2026-11-29: "more of a 30-40-degree angle and not 0 degrees"), the right crosses
			-- over to the hi-hat at about 27.
	Stick_length: REAL_64 = 315.0
			-- About one and a half times the snare across, as a real stick is.

	Glow_seconds: REAL_64 = 0.16
			-- How long a struck pad glows.

	Travel_seconds: REAL_64 = 0.34
			-- The longest a stick takes to swing to its next hit.

feature {NONE} -- The score's hits by limb

	prepared_for: detachable DRUM_STICKING
			-- The sticking the hit lists were made from.

	prepared_change: INTEGER
			-- Its `change_count' then.

	score: detachable DRUM_SCORE
			-- The score being drawn.

	right_hits, left_hits, kick_hits, hat_hits: ARRAYED_LIST [DRUM_HIT]
			-- Each hand's hits, the kicks, and every hi-hat hit (stick or pedal), in time order.

	prepare (a_sticking: DRUM_STICKING)
			-- Split the score's hits by the limb `a_sticking' gives them, again when it changes.
		local
			l_sticking: DRUM_STICKING
			l_score: DRUM_SCORE
			i: INTEGER
		do
			if prepared_for /= a_sticking or else prepared_change /= a_sticking.change_count then
				l_sticking := a_sticking
				l_score := a_sticking.score
				create right_hits.make (l_score.hit_count // 2 + 1)
				create left_hits.make (l_score.hit_count // 4 + 1)
				create kick_hits.make (l_score.hit_count // 4 + 1)
				create hat_hits.make (l_score.hit_count // 2 + 1)
				from i := 1 until i > l_score.hit_count loop
					inspect l_sticking.limb (i)
					when {DRUM_STICKING}.Right_hand then right_hits.extend (l_score.hit (i))
					when {DRUM_STICKING}.Left_hand then left_hits.extend (l_score.hit (i))
					when {DRUM_STICKING}.Right_foot then kick_hits.extend (l_score.hit (i))
					else
					end
					if l_score.hit (i).voice = Hi_hat_open or l_score.hit (i).voice = Hi_hat_closed or l_score.hit (i).voice = Hi_hat_pedal then
						hat_hits.extend (l_score.hit (i))
					end
					i := i + 1
				end
				prepared_for := a_sticking
				prepared_change := a_sticking.change_count
				score := l_score
			end
		ensure
			prepared: prepared_for = a_sticking and prepared_change = a_sticking.change_count
		end

	last_before (a_hits: ARRAYED_LIST [DRUM_HIT]; a_now: REAL_64): INTEGER
			-- The index of the last hit at or before `a_now', 0 when none.
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 0
				l_high := a_hits.count
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high + 1) // 2
				if a_hits [l_mid].seconds <= a_now then
					l_low := l_mid
				else
					l_high := l_mid - 1
				end
			end
			Result := l_low
		ensure
			in_range: Result >= 0 and Result <= a_hits.count
		end

	glow (a_voice: INTEGER; a_now: REAL_64): REAL_64
			-- How brightly a pad playing `a_voice' glows at `a_now': 0 to 1.
		local
			i: INTEGER
			l_age: REAL_64
		do
			if attached score as al_score and then al_score.hit_count > 0 then
				from
					i := al_score.first_hit_from ((a_now - Glow_seconds).max (0.0))
				until
					i > al_score.hit_count or else al_score.hit (i).seconds > a_now
				loop
					if al_score.hit (i).voice = a_voice then
						l_age := a_now - al_score.hit (i).seconds
						Result := Result.max ((1.0 - l_age / Glow_seconds) * (0.35 + 0.65 * al_score.hit (i).velocity / 127.0))
					end
					i := i + 1
				end
			end
		ensure
			in_range: Result >= 0.0 and Result <= 1.0
		end

feature {NONE} -- Hardware

	draw_rack (c: CAIRO_CONTEXT)
			-- The black rack bars and posts behind the pads.
		do
			c.set_line_cap (1).set_color_hex (0x1A1B1E).set_line_width (16.0).do_nothing
			c.draw_line (355.0, 238.0, 780.0, 238.0).do_nothing
			c.draw_line (445.0, 238.0, 445.0, 120.0).draw_line (730.0, 238.0, 730.0, 140.0).do_nothing
			c.draw_line (360.0, 238.0, 330.0, 420.0).draw_line (780.0, 238.0, 860.0, 450.0).do_nothing
			c.set_color_hex (0x2C2E33).set_line_width (4.0).draw_line (355.0, 233.0, 780.0, 233.0).do_nothing
		end

	draw_module (c: CAIRO_CONTEXT)
			-- The drum module on its post at the left: a plain dark panel with a lit display.
		do
			c.set_color_hex (0x1A1B1E).set_line_width (12.0).set_line_cap (1).draw_line (Module_x + 40.0, Module_y + 40.0, Module_x + 70.0, 760.0).do_nothing
			c.set_color_hex (0x202226).rounded_rectangle (Module_x - 85.0, Module_y - 70.0, 170.0, 125.0, 10.0).fill.do_nothing
			c.set_color_hex (0x0E2A5C).rounded_rectangle (Module_x - 70.0, Module_y - 40.0, 75.0, 42.0, 4.0).fill.do_nothing
			c.set_color_rgba (0.35, 0.65, 1.0, 0.85).rounded_rectangle (Module_x - 64.0, Module_y - 34.0, 63.0, 30.0, 3.0).fill.do_nothing
			c.set_color_hex (0x3A3D44).fill_circle (Module_x + 30.0, Module_y - 18.0, 9.0).fill_circle (Module_x + 60.0, Module_y - 18.0, 9.0).do_nothing
			c.fill_circle (Module_x - 10.0, Module_y + 28.0, 12.0).fill_circle (Module_x + 30.0, Module_y + 28.0, 12.0).do_nothing
		end

	draw_throne (c: CAIRO_CONTEXT)
			-- The throne's seat at the bottom.
		do
			c.set_color_hex (0x18191C).rounded_rectangle (Throne_x - 165.0, Throne_y - 75.0, 330.0, 200.0, 40.0).fill.do_nothing
			c.set_color_rgba (1.0, 1.0, 1.0, 0.04).rounded_rectangle (Throne_x - 150.0, Throne_y - 65.0, 300.0, 40.0, 20.0).fill.do_nothing
		end

	draw_pad (c: CAIRO_CONTEXT; x, y, r, a_glow: REAL_64; a_color: NATURAL_32; a_label: STRING)
			-- A round mesh pad of radius `r' at (`x', `y'): a black rim with silver lugs around a light
			-- gray mesh head, and the glow when struck.
		local
			g, a: REAL_64
			i: INTEGER
		do
			g := a_glow.min (1.0)
			c.set_color_rgba (0.0, 0.0, 0.0, 0.35).fill_circle (x + 6.0, y + 8.0, r + 2.0).do_nothing
			c.set_color_hex (0x151619).fill_circle (x, y, r).do_nothing
			c.set_color_hex (0x2A2C31).set_line_width (2.0).stroke_circle (x, y, r - 9.0).do_nothing
			c.set_color_hex (0xD3D7DD).fill_circle (x, y, r - 11.0).do_nothing
				-- The mesh weave, faint, and a soft light from the upper left
			c.save.new_path.arc (x, y, r - 11.0, 0.0, 2.0 * Pi).clip.do_nothing
			c.set_color_rgba (0.0, 0.0, 0.0, 0.045).set_line_width (1.0).do_nothing
			from i := -12 until i > 12 loop
				c.draw_line (x + i * r / 12.0, y - r, x + i * r / 12.0, y + r).draw_line (x - r, y + i * r / 12.0, x + r, y + i * r / 12.0).do_nothing
				i := i + 1
			end
			c.set_color_rgba (1.0, 1.0, 1.0, 0.25).fill_circle (x - r * 0.25, y - r * 0.3, r * 0.35).do_nothing
			if g > 0.0 then
				c.set_color_hex (a_color).push_group.fill_circle (x, y, r - 11.0).pop_group_to_source.paint_alpha (0.6 * g).do_nothing
			end
			c.restore.do_nothing
			if g > 0.0 then
				c.set_color_hex (a_color).set_line_width (6.0).stroke_circle (x, y, r - 4.0).do_nothing
			end
				-- Silver lugs around the rim
			c.set_color_hex (0xA9AEB6).do_nothing
			from i := 0 until i >= 8 loop
				a := 2.0 * Pi * i / 8.0 + Pi / 8.0
				c.fill_circle (x + (r - 4.5) * cosine (a), y + (r - 4.5) * sine (a), 3.2).do_nothing
				i := i + 1
			end
			if not a_label.is_empty then
				c.select_font (font_family, 0, 1).set_font_size (18.0).set_color_rgba (0.0, 0.0, 0.0, 0.22).do_nothing
				c.move_to (x - c.text_width (a_label) / 2.0, y + 7.0).show_text (a_label).do_nothing
			end
		end

	draw_cymbal (c: CAIRO_CONTEXT; x, y, r, a_glow: REAL_64; a_color: NATURAL_32)
			-- A black rubber cymbal pad of radius `r' at (`x', `y'): the bow, a darker textured edge zone
			-- over its near side, the bell and its wing nut, and the glow when struck.
		local
			g: REAL_64
			i, j: INTEGER
		do
			g := a_glow.min (1.0)
			c.set_color_rgba (0.0, 0.0, 0.0, 0.35).fill_circle (x + 7.0, y + 9.0, r).do_nothing
			c.set_color_hex (0x232428).fill_circle (x, y, r).do_nothing
				-- The edge zone: a darker band with a dotted texture
			c.save.new_path.arc (x, y, r, 0.15 * Pi, 0.85 * Pi).arc_negative (x, y, r * 0.62, 0.85 * Pi, 0.15 * Pi).close_path.do_nothing
			c.set_color_hex (0x1A1B1E).fill_preserve.clip.do_nothing
			c.set_color_rgba (1.0, 1.0, 1.0, 0.06).do_nothing
			from i := -6 until i > 6 loop
				from j := 0 until j > 6 loop
					c.fill_circle (x + i * r / 7.0, y + r * 0.5 + j * r / 12.0, 1.6).do_nothing
					j := j + 1
				end
				i := i + 1
			end
			c.restore.do_nothing
			c.set_color_rgba (1.0, 1.0, 1.0, 0.05).set_line_width (1.5).stroke_circle (x, y, r * 0.62).do_nothing
			c.set_color_hex (0x1C1D20).fill_circle (x, y, r * 0.22).do_nothing
			c.set_color_hex (0x2E3035).fill_circle (x, y, r * 0.1).do_nothing
			c.set_color_hex (0x0F1012).rounded_rectangle (x - 5.0, y - 16.0, 10.0, 22.0, 3.0).fill.do_nothing
			if g > 0.0 then
				c.set_color_hex (a_color).push_group.fill_circle (x, y, r).pop_group_to_source.paint_alpha (0.45 * g).do_nothing
				c.set_color_hex (a_color).set_line_width (5.0).stroke_circle (x, y, r).do_nothing
			end
		end

	draw_hi_hat (c: CAIRO_CONTEXT; a_now: REAL_64)
			-- The hi-hat: when the foot lets the pedal up, the top cymbal rises toward the viewer (it
			-- grows a little and its shadow moves away).
		local
			l_open: REAL_64
		do
			l_open := hat_openness (a_now)
			if l_open > 0.0 then
				c.set_color_rgba (0.0, 0.0, 0.0, 0.25).fill_circle (Hi_hat_x + 7.0 + 12.0 * l_open, Hi_hat_y + 9.0 + 14.0 * l_open, Hi_hat_r).do_nothing
			end
			c.save.translate (Hi_hat_x, Hi_hat_y).scale (1.0 + 0.05 * l_open, 1.0 + 0.05 * l_open).translate (- Hi_hat_x, - Hi_hat_y).do_nothing
			draw_cymbal (c, Hi_hat_x, Hi_hat_y, Hi_hat_r, glow (Hi_hat_closed, a_now) + glow (Hi_hat_open, a_now) + glow (Hi_hat_pedal, a_now), 0x4ECDC4)
			c.restore.do_nothing
		end

	draw_kick (c: CAIRO_CONTEXT; a_now: REAL_64)
			-- The kick tower's white pad, mostly under the snare, with its beater.
		local
			g, l_back: REAL_64
		do
			g := glow (Kick, a_now).min (1.0)
			c.set_color_hex (0x151619).fill_circle (Kick_x, Kick_y, 78.0).do_nothing
			c.set_color_hex (0xE4E6EA).fill_circle (Kick_x, Kick_y, 70.0).do_nothing
			if g > 0.0 then
				c.set_color_hex (0xA77BEA).push_group.fill_circle (Kick_x, Kick_y, 70.0).pop_group_to_source.paint_alpha (0.6 * g).do_nothing
				c.set_color_hex (0xA77BEA).set_line_width (6.0).stroke_circle (Kick_x, Kick_y, 76.0).do_nothing
			end
				-- The beater: drawn back toward the drummer until the foot drives it to the pad
			l_back := 1.0 - kick_press (a_now)
			c.set_color_hex (0x8A8F99).set_line_width (5.0).set_line_cap (1).draw_line (Kick_pedal_x, Kick_pedal_y + 40.0, Kick_pedal_x - 8.0, Kick_pedal_y - 10.0 + 45.0 * l_back).do_nothing
			c.set_color_hex (0xC9CCD2).fill_circle (Kick_pedal_x - 8.0, Kick_pedal_y - 10.0 + 45.0 * l_back, 12.0).do_nothing
		end

	draw_pedals (c: CAIRO_CONTEXT; a_now: REAL_64)
			-- The kick pedal and the hi-hat pedal, each with a foot on it.
		do
			draw_pedal (c, Kick_pedal_x, Kick_pedal_y + 70.0, kick_press (a_now))
			draw_pedal (c, Hat_pedal_x, Hat_pedal_y, 1.0 - hat_openness (a_now))
		end

	draw_pedal (c: CAIRO_CONTEXT; x, y, a_press: REAL_64)
			-- A footboard at (`x', `y') with a shoe on it; pressed by `a_press' (0 up, 1 down) the toe end
			-- goes down, which from above shortens the board and shades it.
		local
			l_length: REAL_64
		do
			l_length := 95.0 - 14.0 * a_press
			c.set_color_hex (0x3C4048).rounded_rectangle (x - 24.0, y - l_length / 2.0, 48.0, l_length, 6.0).fill.do_nothing
			c.set_color_rgba (0.0, 0.0, 0.0, 0.25 * a_press).rounded_rectangle (x - 24.0, y - l_length / 2.0, 48.0, l_length * 0.5, 6.0).fill.do_nothing
			c.set_color_hex (0x2E2A26).rounded_rectangle (x - 21.0, y - l_length / 2.0 + 8.0, 42.0, l_length + 18.0, 18.0).fill.do_nothing
			c.set_color_rgba (1.0, 1.0, 1.0, 0.07).rounded_rectangle (x - 16.0, y - l_length / 2.0 + 14.0, 32.0, 22.0, 10.0).fill.do_nothing
		end

	kick_press (a_now: REAL_64): REAL_64
			-- How far the kick pedal is down: all the way on a kick, back up over 0.15 seconds, and lifted
			-- a little in the 0.08 seconds before the next one.
		local
			i: INTEGER
			l_age, l_ahead: REAL_64
		do
			i := last_before (kick_hits, a_now)
			if i > 0 then
				l_age := a_now - kick_hits [i].seconds
				if l_age < 0.15 then
					Result := 1.0 - l_age / 0.15
				end
			end
			if i < kick_hits.count then
				l_ahead := kick_hits [i + 1].seconds - a_now
				if l_ahead < 0.08 then
					Result := (Result - 0.25 * (1.0 - l_ahead / 0.08)).max (0.0)
				end
			end
		ensure
			in_range: Result >= 0.0 and Result <= 1.0
		end

	hat_openness (a_now: REAL_64): REAL_64
			-- How open the hi-hat is: 1 from an open hi-hat note until the next hi-hat note, a short lift
			-- before a pedal note, 0 otherwise.
		local
			i: INTEGER
			l_ahead: REAL_64
		do
			i := last_before (hat_hits, a_now)
			if i > 0 and then hat_hits [i].voice = Hi_hat_open then
				Result := 1.0
			end
			if i < hat_hits.count and then hat_hits [i + 1].voice = Hi_hat_pedal then
				l_ahead := hat_hits [i + 1].seconds - a_now
				if l_ahead < 0.12 then
					Result := Result.max (0.6 * (1.0 - l_ahead / 0.12) + 0.1)
				end
			end
		ensure
			in_range: Result >= 0.0 and Result <= 1.0
		end

feature {NONE} -- Sticks

	draw_stick (c: CAIRO_CONTEXT; a_hits: ARRAYED_LIST [DRUM_HIT]; a_now, a_rest_x, a_rest_y, a_shoulder_x: REAL_64; a_hand: STRING)
			-- The stick of one hand at `a_now', playing `a_hits'.
		local
			i: INTEGER
			l_from_x, l_from_y, l_start, l_u, l_lift, l_tip_x, l_tip_y, l_dx, l_dy, l_length, l_butt_x, l_butt_y, l_mx, l_my, l_nx, l_ny, l_strike: REAL_64
			l_color: NATURAL_32
			l_point: TUPLE [x, y: REAL_64]
		do
			i := last_before (a_hits, a_now)
			if i > 0 then
				l_point := target (a_hits [i].voice)
				l_from_x := l_point.x
				l_from_y := l_point.y
				l_lift := 30.0 * ((a_now - a_hits [i].seconds) / 0.12).min (1.0)
			else
				l_from_x := a_rest_x
				l_from_y := a_rest_y
				l_lift := 30.0
			end
			l_tip_x := l_from_x
			l_tip_y := l_from_y
			if i < a_hits.count then
				l_point := target (a_hits [i + 1].voice)
				if i > 0 then
					l_start := a_hits [i].seconds.max (a_hits [i + 1].seconds - Travel_seconds)
				else
					l_start := a_hits [i + 1].seconds - Travel_seconds
				end
				if a_now >= l_start then
					l_u := ((a_now - l_start) / (a_hits [i + 1].seconds - l_start).max (0.001)).max (0.0).min (1.0)
					l_tip_x := l_from_x + (l_point.x - l_from_x) * eased (l_u)
					l_tip_y := l_from_y + (l_point.y - l_from_y) * eased (l_u)
						-- Up and over, then down onto the pad: higher for a harder hit
					l_lift := (l_lift + (40.0 + 60.0 * a_hits [i + 1].velocity / 127.0) * sine (Pi * l_u)) * (1.0 - l_u ^ 6)
				end
			end
				-- Where it lands, as a shadow
			c.set_color_rgba (0.0, 0.0, 0.0, 0.35).fill_circle (l_tip_x + 4.0, l_tip_y + 4.0, 7.0).do_nothing
				-- Seen from above, a raised stick reaches toward the viewer: its tip moves up the picture
			l_tip_y := l_tip_y - l_lift * 0.8
			l_dx := a_shoulder_x - l_tip_x
			l_dy := Shoulder_y - l_tip_y
			l_length := sqrt (l_dx * l_dx + l_dy * l_dy).max (1.0)
			l_butt_x := l_tip_x + l_dx / l_length * Stick_length
			l_butt_y := l_tip_y + l_dy / l_length * Stick_length
			l_mx := (l_butt_x * 2.0 + l_tip_x) / 3.0
			l_my := (l_butt_y * 2.0 + l_tip_y) / 3.0
			l_nx := (l_butt_x + l_tip_x * 2.0) / 3.0
			l_ny := (l_butt_y + l_tip_y * 2.0) / 3.0
				-- The hand's color (Larry, 2026-11-29: green left, blue right), turning red on the strike:
				-- over the last 0.03 seconds before a hit and back over the 0.12 after
			l_strike := 0.0
			if i > 0 and then a_now - a_hits [i].seconds < 0.12 then
				l_strike := 1.0 - (a_now - a_hits [i].seconds) / 0.12
			end
			if i < a_hits.count and then a_hits [i + 1].seconds - a_now < 0.03 then
				l_strike := l_strike.max (1.0 - (a_hits [i + 1].seconds - a_now) / 0.03)
			end
			if a_hand.same_string ("L") then
				l_color := mixed (Left_color, Strike_color, l_strike)
			else
				l_color := mixed (Right_color, Strike_color, l_strike)
			end
				-- A tapered stick: thick and darker at the butt, thin and lighter at the tip, a bead on the end
			c.set_color_rgba (0.0, 0.0, 0.0, 0.25).set_line_cap (1).set_line_width (12.0).draw_line (l_butt_x + 6.0, l_butt_y + 8.0, l_tip_x + 6.0, l_tip_y + 8.0).do_nothing
			c.set_color_hex (mixed (l_color, 0x000000, 0.30)).set_line_width (13.0).draw_line (l_butt_x, l_butt_y, l_mx, l_my).do_nothing
			c.set_color_hex (mixed (l_color, 0x000000, 0.12)).set_line_width (10.0).draw_line (l_mx, l_my, l_nx, l_ny).do_nothing
			c.set_color_hex (l_color).set_line_width (7.0).draw_line (l_nx, l_ny, l_tip_x, l_tip_y).do_nothing
			c.set_color_hex (mixed (l_color, 0xFFFFFF, 0.25)).fill_circle (l_tip_x, l_tip_y, 5.5).do_nothing
				-- The hand's letter at the grip
			c.set_color_hex (0x1A1B1F).fill_circle (l_butt_x, l_butt_y, 15.0).do_nothing
			c.select_font (font_family, 0, 1).set_font_size (16.0).set_color_rgb (0.92, 0.93, 0.96).do_nothing
			c.move_to (l_butt_x - c.text_width (a_hand) / 2.0, l_butt_y + 6.0).show_text (a_hand).do_nothing
		end

	target (a_voice: INTEGER): TUPLE [x, y: REAL_64]
			-- Where a stick strikes to play `a_voice'.
		do
			inspect a_voice
			when Hi_hat_open, Hi_hat_closed, Hi_hat_pedal then Result := [Hi_hat_x + 50.0, Hi_hat_y + 30.0]
			when Crash, China, Splash then Result := [Crash_x + 20.0, Crash_y + 60.0]
			when Ride then Result := [Ride_x - 40.0, Ride_y + 45.0]
			when Ride_bell, Cowbell then Result := [Ride_x - 6.0, Ride_y + 10.0]
			when Crash_2 then Result := [Extra_x - 25.0, Extra_y + 60.0]
			when Rack_tom_1 then Result := [Rack_1_x + 5.0, Rack_1_y + 15.0]
			when Rack_tom_2 then Result := [Rack_2_x - 5.0, Rack_2_y + 15.0]
			when Floor_tom_1 then Result := [Floor_1_x, Floor_1_y + 15.0]
			when Floor_tom_2 then Result := [Floor_2_x - 10.0, Floor_2_y + 5.0]
			when Side_stick then Result := [Snare_x + 55.0, Snare_y - 70.0]
			else Result := [Snare_x + 15.0, Snare_y + 5.0]
			end
		end

	mixed (a, b: NATURAL_32; t: REAL_64): NATURAL_32
			-- The color `t' of the way from `a' to `b' (0xRRGGBB).
		require
			share: t >= 0.0 and t <= 1.0
		local
			r, g, bl: INTEGER
		do
			r := ((a |>> 16) & 0xFF).to_integer_32 + (((((b |>> 16) & 0xFF).to_integer_32 - ((a |>> 16) & 0xFF).to_integer_32) * t).rounded)
			g := ((a |>> 8) & 0xFF).to_integer_32 + (((((b |>> 8) & 0xFF).to_integer_32 - ((a |>> 8) & 0xFF).to_integer_32) * t).rounded)
			bl := (a & 0xFF).to_integer_32 + ((((b & 0xFF).to_integer_32 - (a & 0xFF).to_integer_32) * t).rounded)
			Result := (r.to_natural_32 |<< 16) | (g.to_natural_32 |<< 8) | bl.to_natural_32
		end

	Left_color: NATURAL_32 = 0x3FB950
			-- The left stick: green.

	Right_color: NATURAL_32 = 0x388BFD
			-- The right stick: blue.

	Strike_color: NATURAL_32 = 0xF85149
			-- A stick on its strike: red.

	eased (u: REAL_64): REAL_64
			-- A smooth start and stop from 0 to 1.
		do
			Result := u * u * (3.0 - 2.0 * u)
		end

	font_family: STRING_32
			-- The font for labels.

end
