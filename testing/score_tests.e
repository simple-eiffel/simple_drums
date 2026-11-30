note
	description: "[
		Tests of the score model (step 2b), run from the library folder. Expected numbers
		come from the Standard MIDI File arithmetic and from mido 1.3's reading of the same
		files (counts of each key, tempo, meter, last tick), not from simple_midi.
	]"
	author: "Larry Rix"

class
	SCORE_TESTS

inherit
	TEST_SET_BASE

	DRUM_VOICE
		undefine
			default_create
		end

feature -- Fixtures

	fixture (a_name: STRING): STRING_32
			-- The path of fixture `a_name'.
		do
			Result := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("testing").extended ("fixtures").extended (a_name).name
		end

	score (a_name: STRING; a_map: DRUM_KEY_MAP): DRUM_SCORE
			-- Fixture `a_name' imported through `a_map'; the test fails if it does not import.
		local
			l_import: DRUM_MIDI_IMPORT
		do
			create l_import.make
			l_import.import_file (fixture (a_name), a_map)
			assert (a_name + " imports: " + l_import.last_error.to_string_8, not l_import.has_error)
			check attached l_import.last_score as al_score then
				Result := al_score
			end
		end

	fixture_folder (a_name: STRING): STRING_32
			-- The path of fixture folder `a_name'.
		do
			Result := fixture (a_name)
		end

	near (a: REAL_32; b: REAL_64): BOOLEAN
			-- Is the float32 sample `a' within float32 rounding of `b'?
		do
			Result := (a - b).abs < 2.0e-6
		end

	three_bar_score: DRUM_SCORE
			-- An empty score of three 4/4 bars at 120 BPM, 480 ticks a quarter.
		do
			create Result.make ("three bars", create {DRUM_TIME_MAP}.make (480, 0.5))
			Result.extend_bar (4, 4)
			Result.extend_bar (4, 4)
			Result.extend_bar (4, 4)
		ensure
			six_seconds: (Result.duration - 6.0).abs < 1.0e-9
		end

	close_to (a, b: REAL_64): BOOLEAN
			-- Within a microsecond?
		do
			Result := (a - b).abs < 1.0e-6
		end

feature -- Tests

	test_score_from_midi
			-- simple_midi's two-bar groove: 120 BPM, then 100 BPM from bar 2.
		local
			s: DRUM_SCORE
		do
			s := score ("groove_format0.mid", create {DRUM_KEY_MAP}.make_general_midi)
			assert ("title", s.title.same_string ("groove_format0"))
			assert ("24 hits", s.hit_count = 24)
			assert ("voices", s.count_of_voice (Hi_hat_closed) = 16 and s.count_of_voice (Kick) = 4 and s.count_of_voice (Snare) = 4)
			assert ("two bars: " + s.bar_count.out, s.bar_count = 2)
			assert ("bar 2 from 2.0 to 4.4 s", close_to (s.bar (2).start_seconds, 2.0) and close_to (s.bar (2).end_seconds, 4.4))
			assert ("4/4", s.bar (1).numerator = 4 and s.bar (1).denominator = 4)
			assert ("the kick at tick 2880 is at 3.2 s", s.hit (s.hit_count - 5).tick = 2880 and close_to (s.hit (s.hit_count - 5).seconds, 3.2))
			assert ("3.0 s is in bar 2", s.bar_at_seconds (3.0) = 2 and s.bar_at_seconds (1.99) = 1 and s.bar_at_seconds (9.0) = 2)
			assert ("tick 1919 is in bar 1", s.bar_at_tick (1919) = 1 and s.bar_at_tick (1920) = 2)
			assert ("the first hit from 2.0 s is the 13th", s.first_hit_from (2.0) = 13 and s.first_hit_from (0.0) = 1 and s.first_hit_from (5.0) = 25)
			assert ("0.6 s a quarter in bar 2", close_to (s.time_map.seconds_per_quarter_at (2000), 0.6))
		end

	test_roland_and_general_midi_maps
			-- A real Roland TD-11 performance (Groove MIDI Dataset, 127 notes). Through the
			-- Roland map every key lands on a drum; through General MIDI the hi-hat edges
			-- (22, 26) are unknown and the crash edges (55, 52) read as splash and china.
		local
			r, g: DRUM_SCORE
		do
			r := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_roland_td)
			assert ("127 hits", r.hit_count = 127)
			assert ("nothing unknown", r.count_of_voice (Other) = 0)
			assert ("hi-hat closed 73: " + r.count_of_voice (Hi_hat_closed).out, r.count_of_voice (Hi_hat_closed) = 73)
			assert ("hi-hat open 1, pedal 2", r.count_of_voice (Hi_hat_open) = 1 and r.count_of_voice (Hi_hat_pedal) = 2)
			assert ("kick 14, snare 20, side stick 1", r.count_of_voice (Kick) = 14 and r.count_of_voice (Snare) = 20 and r.count_of_voice (Side_stick) = 1)
			assert ("rack tom 1: 7, floor tom 1: 5", r.count_of_voice (Rack_tom_1) = 7 and r.count_of_voice (Floor_tom_1) = 5)
			assert ("crash 3, ride 1", r.count_of_voice (Crash) = 3 and r.count_of_voice (Ride) = 1)
			assert ("8 bars to 20.0 s: " + r.bar_count.out + " " + r.duration.out, r.bar_count = 8 and close_to (r.duration, 20.0))
			assert ("the last hit at tick 14831 is 19.3111979 s", r.hit (127).tick = 14831 and close_to (r.hit (127).seconds, 14831 * 0.625 / 480))
			assert ("the first hit is a closed hi-hat at tick 80", r.hit (1).tick = 80 and r.hit (1).voice = Hi_hat_closed and r.hit (1).key = 42)
			g := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_general_midi)
			assert ("General MIDI: 42 unknown", g.count_of_voice (Other) = 42)
			assert ("General MIDI: splash 2, china 1", g.count_of_voice (Splash) = 2 and g.count_of_voice (China) = 1)
		end

	test_map_guess
			-- A Roland performance (hi-hat edges on 22) gets the Roland map; simple_midi's
			-- General MIDI groove gets General MIDI.
		local
			l_import: DRUM_MIDI_IMPORT
		do
			create l_import.make
			l_import.import_file_guessing_map (fixture ("groove_jazz_fusion_96.mid"))
			assert ("Roland: " + l_import.last_map_name, l_import.last_map_name.same_string ("Roland V-Drums"))
			assert ("nothing unknown", attached l_import.last_score as al_s and then al_s.count_of_voice (Other) = 0)
			l_import.import_file_guessing_map (fixture ("groove_format0.mid"))
			assert ("General MIDI: " + l_import.last_map_name, l_import.last_map_name.same_string ("General MIDI"))
		end

	test_odd_meter
			-- A merengue in 5/8 at 162 BPM (370,370 microseconds a quarter): bars of 1200
			-- ticks, 181 of them to hold tick 216319.
		local
			s: DRUM_SCORE
		do
			s := score ("groove_merengue_5_8.mid", create {DRUM_KEY_MAP}.make_roland_td)
			assert ("1641 hits", s.hit_count = 1641)
			assert ("181 bars: " + s.bar_count.out, s.bar_count = 181)
			assert ("5/8 of 1200 ticks", s.bar (7).numerator = 5 and s.bar (7).denominator = 8 and s.bar (7).end_tick - s.bar (7).start_tick = 1200)
			assert ("bar 2 at 0.925925 s", close_to (s.bar (2).start_seconds, 1200 * 0.370370 / 480))
			assert ("every hit in its bar", across 1 |..| s.hit_count as ic all s.bar (s.bar_at_tick (s.hit (ic).tick)).has_tick (s.hit (ic).tick) end)
		end

	test_time_map_from_beats
			-- Beats at 0, 0.5, 1.02 and 1.5 seconds, 480 ticks apart: straight lines
			-- between them, and the last pace carries on.
		local
			m: DRUM_TIME_MAP
		do
			create m.make (480, 0.5)
			m.extend_beat (480, 0.5)
			m.extend_beat (960, 1.02)
			m.extend_beat (1440, 1.5)
			assert ("beats land", close_to (m.seconds_at (480), 0.5) and close_to (m.seconds_at (960), 1.02) and close_to (m.seconds_at (1440), 1.5))
			assert ("halfway is halfway", close_to (m.seconds_at (720), 0.76))
			assert ("the pace carries on: " + m.seconds_at (1920).out, close_to (m.seconds_at (1920), 1.98))
			assert ("back to ticks", (m.tick_at (0.76) - 720.0).abs < 1.0e-6 and (m.tick_at (1.98) - 1920.0).abs < 1.0e-6)
			assert ("0.48 s a quarter at the end", close_to (m.seconds_per_quarter_at (1500), 0.48))
		end

	test_import_errors
			-- No file, and an SMPTE file (no beats to make bars from), give reasons.
		local
			l_import: DRUM_MIDI_IMPORT
		do
			create l_import.make
			l_import.import_file (fixture ("no_such_file.mid"), create {DRUM_KEY_MAP}.make_general_midi)
			assert ("missing: " + l_import.last_error.to_string_8, l_import.has_error and l_import.last_score = Void and l_import.last_error.has_substring ("No file"))
			l_import.import_file (fixture ("smpte25.mid"), create {DRUM_KEY_MAP}.make_general_midi)
			assert ("SMPTE: " + l_import.last_error.to_string_8, l_import.has_error and l_import.last_error.has_substring ("SMPTE"))
		end

	test_kit_reads
			-- The tiny kit: two layers of two round robins on the kick, an alias, a missing voice.
		local
			k: DRUM_KIT
		do
			create k.make_from_folder (fixture_folder ("tiny_kit"))
			assert ("reads: " + k.last_error.to_string_8, not k.has_error)
			assert ("name and rate", k.name.same_string ("Tiny test kit") and k.sample_rate = 44100)
			assert ("kick, hi-hats, snare by alias", k.has_voice (Kick) and k.has_voice (Hi_hat_open) and k.has_voice (Hi_hat_closed) and k.has_voice (Snare))
			assert ("no ride", not k.has_voice (Ride))
			assert ("two kick layers of two", k.layer_count (Kick) = 2 and k.layer (Kick, 2).samples.count = 2 and k.layer (Kick, 2).velocity = 127)
			assert ("layer choice", k.layer_for (Kick, 50) = 1 and k.layer_for (Kick, 64) = 1 and k.layer_for (Kick, 65) = 2 and k.layer_for (Kick, 127) = 2)
			assert ("frames: " + k.frame_total.out, k.frame_total = 4 * 100 + 22050 + 100)
		end

	test_kit_errors
			-- A folder without kit.txt, and a kit.txt of something else.
		local
			k: DRUM_KIT
		do
			create k.make_from_folder (fixture_folder ("no_such_kit"))
			assert ("missing: " + k.last_error.to_string_8, k.has_error and k.last_error.has_substring ("No kit.txt"))
			create k.make_from_folder (fixture_folder ("tiny_kit_bad"))
			assert ("wrong kind: " + k.last_error.to_string_8, k.has_error and k.last_error.has_substring ("Not a simple_drums kit"))
		end

	test_render_places_hits
			-- Hits land on their exact frames, with the layer and round robin and velocity
			-- scaling expected; an open hi-hat is cut by the next hi-hat hit; a voice the kit
			-- lacks is skipped.
		local
			k: DRUM_KIT
			r: DRUM_SCORE_RENDER
			s: DRUM_SCORE
			b: AUDIO_FLOAT_BUFFER
		do
			create k.make_from_folder (fixture_folder ("tiny_kit"))
			s := three_bar_score
			s.extend_hit (create {DRUM_HIT}.make (480, 0.5, Kick, 64, 36))
			s.extend_hit (create {DRUM_HIT}.make (960, 1.0, Kick, 64, 36))
			s.extend_hit (create {DRUM_HIT}.make (1440, 1.5, Kick, 127, 36))
			s.extend_hit (create {DRUM_HIT}.make (1920, 2.0, Kick, 32, 36))
			s.extend_hit (create {DRUM_HIT}.make (2400, 2.5, Snare, 64, 38))
			s.extend_hit (create {DRUM_HIT}.make (2880, 3.0, Hi_hat_open, 100, 46))
			s.extend_hit (create {DRUM_HIT}.make (2976, 3.1, Hi_hat_closed, 100, 42))
			s.extend_hit (create {DRUM_HIT}.make (3360, 3.5, Ride, 100, 51))
			create r.make (k)
			b := r.render (s)
			assert ("played 7, skipped 1", r.played = 7 and r.skipped = 1)
			assert ("not scaled", r.gain_applied = 1.0)
			assert ("9 seconds: " + b.frame_count.out, b.frame_count = 9 * 44100 and b.channels = 2)
			assert ("silent before the first", b.item (22049, 0) = 0.0)
			assert ("first kick: layer 64, first round robin", near (b.item (22050, 0), 1000 / 32768) and near (b.item (22050, 1), -1000 / 32768))
			assert ("second kick: the second round robin", near (b.item (44100, 0), 2000 / 32768))
			assert ("loud kick: layer 127", near (b.item (66150, 0), 3000 / 32768))
			assert ("soft kick: layer 64 turn 4 (round robin 2) at half", near (b.item (88200, 0), 1000 / 32768))
			assert ("ends after 100 frames", b.item (88300, 0) = 0.0)
			assert ("snare through the kick alias, its own first turn", near (b.item (110250, 0), 1000 / 32768))
			assert ("open hi-hat rings", near (b.item (136000, 0), 5000 / 32768))
			assert ("half faded halfway through the choke", near (b.item (137592, 0), 2500 / 32768 + 0.0))
			assert ("closed hi-hat on its frame", b.item (136710, 0) > (6000 / 32768).truncated_to_real)
			assert ("silent after the choke: " + b.item (138500, 0).out, b.item (138500, 0) = 0.0)
			assert ("ride skipped", b.item (154350, 0) = 0.0)
		end

	test_key_map_edit
			-- A user can move a key to another drum.
		local
			m: DRUM_KEY_MAP
		do
			create m.make_general_midi
			assert ("58 is unknown in General MIDI", m.voice (58) = Other)
			m.set (58, Floor_tom_2)
			assert ("now a floor tom", m.voice (58) = Floor_tom_2)
			assert ("six General MIDI toms on four", m.voice (50) = Rack_tom_1 and m.voice (48) = Rack_tom_1 and m.voice (47) = Rack_tom_2
				and m.voice (45) = Rack_tom_2 and m.voice (43) = Floor_tom_1 and m.voice (41) = Floor_tom_2)
			assert ("names", voice_name (Hi_hat_pedal).same_string ("Hi-hat pedal") and is_foot (Hi_hat_pedal) and is_cymbal (Ride_bell) and is_tom (Rack_tom_2) and is_tom (Floor_tom_2) and not is_tom (Snare))
		end

end
