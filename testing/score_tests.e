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

	temporary_file (a_name: STRING): STRING_32
			-- `a_name' in simple_drums_tests in the temporary folder.
		local
			l_folder: PATH
			l_dir: DIRECTORY
		do
			if attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
				l_folder := al_temp.extended ("simple_drums_tests")
			else
				create l_folder.make_from_string ("simple_drums_tests")
			end
			create l_dir.make_with_path (l_folder)
			if not l_dir.exists then
				l_dir.recursive_create_dir
			end
			Result := l_folder.extended (a_name).name.to_string_32
		end

	same_hits (a, b: DRUM_SCORE): BOOLEAN
			-- Do `a' and `b' have the same hits (tick, drum, velocity), in any order at one tick?
		local
			l_counts: HASH_TABLE [INTEGER, STRING_8]
			l_key: STRING_8
			i: INTEGER
		do
			create l_counts.make (a.hit_count)
			from i := 1 until i > a.hit_count loop
				l_key := a.hit (i).tick.out + " " + a.hit (i).voice.out + " " + a.hit (i).velocity.out
				l_counts.force (l_counts [l_key] + 1, l_key)
				i := i + 1
			end
			Result := a.hit_count = b.hit_count
			from i := 1 until i > b.hit_count or not Result loop
				l_key := b.hit (i).tick.out + " " + b.hit (i).voice.out + " " + b.hit (i).velocity.out
				Result := l_counts [l_key] > 0
				l_counts.force (l_counts [l_key] - 1, l_key)
				i := i + 1
			end
		end

	assert_measures_fill (a_export: DRUM_MUSICXML_EXPORT; a_measures: INTEGER)
			-- `a_export''s text parses, has `a_measures' measures, each voice of each fills its bar,
			-- and its sounding notes are `note_count'.
		local
			l_xml: SIMPLE_XML
			l_document: SIMPLE_XML_DOCUMENT
			l_voices: ARRAY [INTEGER]
			l_bar, l_notes, v, l_start: INTEGER
			l_text: STRING_8
		do
			create l_xml.make
				-- Gobo's parser does not take the external DTD MusicXML files name: parse without that line
			l_text := a_export.text.twin
			l_start := l_text.substring_index ("<!DOCTYPE", 1)
			assert ("names the MusicXML DTD", l_start > 0)
			l_text.remove_substring (l_start, l_text.index_of ('%N', l_start))
			l_document := l_xml.parse (l_text)
			assert ("parses: " + l_document.error_message, l_document.is_valid)
			check attached l_document.root as al_root and then attached al_root.element ("part") as al_part then
				assert ("measures: " + al_part.elements ("measure").count.out, al_part.elements ("measure").count = a_measures)
				across al_part.elements ("measure") as ic_measure loop
					create l_voices.make_filled (0, 1, 2)
					l_bar := 0
					across ic_measure.elements ("note") as ic_note loop
						if not ic_note.has_element ("chord") then
							v := ic_note.text_at ("voice").to_integer
							l_voices [v] := l_voices [v] + ic_note.text_at ("duration").to_integer
						end
						if not ic_note.has_element ("rest") then
							l_notes := l_notes + 1
						end
					end
					if attached ic_measure.element ("backup") as al_backup then
						l_bar := al_backup.text_at ("duration").to_integer
					end
					assert ("measure " + (@ic_measure.target_index).out + " hands fill: " + l_voices [1].out + " of " + l_bar.out, l_voices [1] = l_bar and l_bar > 0)
					assert ("measure " + (@ic_measure.target_index).out + " feet fill: " + l_voices [2].out + " of " + l_bar.out, l_voices [2] = l_bar)
				end
				assert ("sounding notes " + l_notes.out + " of " + a_export.note_count.out, l_notes = a_export.note_count)
			end
		end

	has_hit (a_score: DRUM_SCORE; a_tick: INTEGER_64; a_voice, a_velocity: INTEGER): BOOLEAN
			-- Has `a_score' a hit at `a_tick' on `a_voice' with `a_velocity'?
		do
			Result := across 1 |..| a_score.hit_count as ic some a_score.hit (ic).tick = a_tick and a_score.hit (ic).voice = a_voice and a_score.hit (ic).velocity = a_velocity end
		end

	hit_at (a_score: DRUM_SCORE; a_tick: INTEGER_64; a_voice: INTEGER): DRUM_HIT
			-- The first hit at `a_tick' on `a_voice' (the test fails when there is none).
		local
			i: INTEGER
			l_found: detachable DRUM_HIT
		do
			from i := 1 until i > a_score.hit_count or l_found /= Void loop
				if a_score.hit (i).tick = a_tick and a_score.hit (i).voice = a_voice then
					l_found := a_score.hit (i)
				end
				i := i + 1
			end
			assert ("a hit at " + a_tick.out, l_found /= Void)
			check attached l_found as al_found then
				Result := al_found
			end
		end

	render_test_score: DRUM_SCORE
			-- Three bars with hits on the tiny kit: kicks of two layers, the snare through its alias, an
			-- open hi-hat cut by a closed one, and a ride the kit lacks.
		do
			Result := three_bar_score
			Result.extend_hit (create {DRUM_HIT}.make (480, 0.5, Kick, 64, 36))
			Result.extend_hit (create {DRUM_HIT}.make (960, 1.0, Kick, 64, 36))
			Result.extend_hit (create {DRUM_HIT}.make (1440, 1.5, Kick, 127, 36))
			Result.extend_hit (create {DRUM_HIT}.make (1920, 2.0, Kick, 32, 36))
			Result.extend_hit (create {DRUM_HIT}.make (2400, 2.5, Snare, 64, 38))
			Result.extend_hit (create {DRUM_HIT}.make (2880, 3.0, Hi_hat_open, 100, 46))
			Result.extend_hit (create {DRUM_HIT}.make (2976, 3.1, Hi_hat_closed, 100, 42))
			Result.extend_hit (create {DRUM_HIT}.make (3360, 3.5, Ride, 100, 51))
		end

	frame_value (a_buffer: MANAGED_POINTER; a_frame: INTEGER): REAL_32
			-- The left sample of stereo float32 frame `a_frame' in `a_buffer'.
		do
			Result := a_buffer.read_real_32 (a_frame * 8)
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

	add_hit (a_score: DRUM_SCORE; a_tick: INTEGER; a_voice: INTEGER)
			-- Add a hit on `a_voice' at `a_tick' (velocity 100) to `a_score'.
		do
			a_score.extend_hit (create {DRUM_HIT}.make (a_tick, a_score.time_map.seconds_at (a_tick), a_voice, 100, 0))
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
			assert ("crash 2 (key 55), crash 2: 1 (key 52), ride 1", r.count_of_voice (Crash) = 2 and r.count_of_voice (Crash_2) = 1 and r.count_of_voice (Ride) = 1)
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
			s := render_test_score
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

	test_sampler_matches_render
			-- At speed 1, the sampler played in 512-frame blocks gives the one-block render sample for
			-- sample: hits on their frames, samples carried across blocks, the open hi-hat's choke.
		local
			k: DRUM_KIT
			s: DRUM_SCORE
			r: DRUM_SCORE_RENDER
			b: AUDIO_FLOAT_BUFFER
			p: DRUM_PERFORMANCE
			l_sampler: DRUM_SAMPLER
			l_out: MANAGED_POINTER
			l_done, l_count, i: INTEGER
			l_same: BOOLEAN
		do
			create k.make_from_folder (fixture_folder ("tiny_kit"))
			s := render_test_score
			create r.make (k)
			b := r.render (s)
			create p.make_from_score (s, k.folder.name)
			create l_sampler.make (k, p, r.Tail_seconds)
			assert ("same length: " + l_sampler.frame_total.out, l_sampler.frame_total = b.frame_count)
			create l_out.make (b.frame_count * 8)
			from until l_done >= b.frame_count loop
				l_count := (b.frame_count - l_done).min (512)
				l_sampler.render (l_out.item + l_done * 8, l_count)
				l_done := l_done + l_count
			end
			l_same := True
			from i := 0 until i >= b.frame_count * 2 or not l_same loop
				if l_out.read_real_32 (i * 4) /= b.data.read_real_32 (i * 4) then
					l_same := False
				else
					i := i + 1
				end
			end
			assert ("sample for sample (first difference at sample " + i.out + ")", l_same)
			assert ("played 7, skipped 1, at the end", l_sampler.played = 7 and l_sampler.skipped = 1 and l_sampler.is_at_end)
		end

	test_sampler_exact_at_half_speed
			-- At half speed the hits come twice as far apart, and each is still its own sample, as long
			-- as it was recorded: nothing is stretched. The open hi-hat is cut by the closed one at its
			-- new place.
		local
			k: DRUM_KIT
			p: DRUM_PERFORMANCE
			l_sampler: DRUM_SAMPLER
			l_out: MANAGED_POINTER
			l_done, l_frames: INTEGER
		do
			create k.make_from_folder (fixture_folder ("tiny_kit"))
			create p.make_from_score (render_test_score, k.folder.name)
			create l_sampler.make (k, p, 3.0)
			l_sampler.set_speed (0.5)
			l_frames := l_sampler.frame_total * 2 + 1024
			create l_out.make (l_frames * 8)
			from until l_sampler.is_at_end or l_done >= l_frames - 512 loop
				l_sampler.render (l_out.item + l_done * 8, 512)
				assert ("the song advances half a frame per frame", l_sampler.is_at_end or l_sampler.timeline_position = (l_done + 512) * 0.5)
				l_done := l_done + 512
			end
			assert ("ends after twice the song: " + l_done.out, l_sampler.is_at_end and l_done >= l_sampler.frame_total * 2 and l_done < l_sampler.frame_total * 2 + 512)
			assert ("silent before the first kick", frame_value (l_out, 44099) = 0.0)
			assert ("first kick at 1 second, not 0.5", near (frame_value (l_out, 44100), 1000 / 32768))
			assert ("second kick at 2 seconds", near (frame_value (l_out, 88200), 2000 / 32768))
			assert ("still 100 frames long, not 200", near (frame_value (l_out, 88299), 2000 / 32768) and frame_value (l_out, 88300) = 0.0)
			assert ("loud kick at 3 seconds", near (frame_value (l_out, 132300), 3000 / 32768))
			assert ("open hi-hat rings from 6 seconds", near (frame_value (l_out, 270000), 5000 / 32768))
			assert ("closed hi-hat at 6.2 seconds", frame_value (l_out, 273420) > (6000 / 32768).truncated_to_real)
			assert ("the open one cut 40 milliseconds later", frame_value (l_out, 275200) = 0.0)
			assert ("played 7, skipped 1", l_sampler.played = 7 and l_sampler.skipped = 1)
		end

	test_sampler_loop
			-- A loop of one second, from second 1: each pass starts its hits again on the pass's frames,
			-- the round robins going on, and after three passes the song is back at the loop start.
		local
			k: DRUM_KIT
			p: DRUM_PERFORMANCE
			l_sampler: DRUM_SAMPLER
			l_out: MANAGED_POINTER
			l_done: INTEGER
		do
			create k.make_from_folder (fixture_folder ("tiny_kit"))
			create p.make_from_score (render_test_score, k.folder.name)
			create l_sampler.make (k, p, 3.0)
			l_sampler.set_loop (44100, 88200)
			l_sampler.seek (44100)
			create l_out.make (132300 * 8)
			from until l_done >= 132300 loop
				l_sampler.render (l_out.item + l_done * 8, (132300 - l_done).min (512))
				l_done := l_done + (132300 - l_done).min (512)
			end
				-- The kick's round robins count every kick: turns 1 and 2 in pass 1, 3 and 4 in pass 2, 5 in pass 3
			assert ("pass 1: kick, round robin 1", near (frame_value (l_out, 0), 1000 / 32768))
			assert ("pass 1: loud kick, round robin 2", near (frame_value (l_out, 22050), 4000 / 32768))
			assert ("silent before pass 2", frame_value (l_out, 44099) = 0.0)
			assert ("pass 2: kick, round robin 1", near (frame_value (l_out, 44100), 1000 / 32768))
			assert ("pass 2: loud kick, round robin 2", near (frame_value (l_out, 66150), 4000 / 32768))
			assert ("pass 3: kick", near (frame_value (l_out, 88200), 1000 / 32768))
			assert ("back at the loop start: " + l_sampler.timeline_position.out, l_sampler.timeline_position = 44100.0 and not l_sampler.is_at_end)
			assert ("six hits", l_sampler.played = 6)
			l_sampler.seek (0)
			assert ("a seek silences and goes back to the first hit", l_sampler.sounding_count = 0 and l_sampler.next_hit = 1)
		end

	test_performance_text
			-- A performance written as text reads back the same, and bad text says what is wrong.
		local
			s: DRUM_SCORE
			p, q: DRUM_PERFORMANCE
			l_folder: STRING_32
		do
			s := render_test_score
			l_folder := {STRING_32} "C:\Dr%/252/ms\kit"
			create p.make_from_score (s, l_folder)
			create q.make_from_text (p.text)
			assert ("reads: " + q.last_error.to_string_8, not q.has_error)
			assert ("same kit folder", q.kit_folder.same_string (l_folder))
			assert ("same duration", q.duration = s.duration)
			assert ("same hits", q.hit_count = 8 and across 1 |..| 8 as ic all q.seconds (ic) = s.hit (ic).seconds and q.voice (ic) = s.hit (ic).voice and q.velocity (ic) = s.hit (ic).velocity end)
			create q.make_from_text ("a shopping list%N")
			assert ("not a performance: " + q.last_error.to_string_8, q.has_error and q.last_error.has_substring ("Not a simple_drums performance"))
			create q.make_from_text ("simple_drums performance 1%Nhit 2.0 100 Kick%Nhit 1.0 100 Kick%N")
			assert ("out of order: " + q.last_error.to_string_8, q.has_error and q.last_error.has_substring ("time order"))
			create q.make_from_text ("simple_drums performance 1%Nhit 1.0 100 Gong%N")
			assert ("no such drum: " + q.last_error.to_string_8, q.has_error and q.last_error.has_substring ("Gong"))
		end

	test_worker_plays_performance
			-- The worker loads a performance file (the kit read, the song rendered for the waveform) and at
			-- 50 percent plays the sampler's own output bit for bit, with no stretch: the first kick lands
			-- one second in.
		local
			k: DRUM_KIT
			p: DRUM_PERFORMANCE
			r: DRUM_SCORE_RENDER
			l_reference: DRUM_SAMPLER
			l_session: DRUMS_SESSION
			l_path: STRING_32
			l_total, l_done, l_count: INTEGER
			l_scratch, l_reference_pcm, l_recorded: MANAGED_POINTER
			l_kernels: DRUMS_KERNELS
			l_loaded, l_advanced: BOOLEAN
		do
			create k.make_from_folder (fixture_folder ("tiny_kit"))
			create p.make_from_score (render_test_score, k.folder.name)
			l_path := fixture ("worker_test.drums_performance")
			p.save (l_path)
			assert ("saved: " + p.last_error.to_string_8, not p.has_error)
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_speed (50)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_loaded := l_session.wait_for_song (1, 20.0)
			assert ("loaded: " + l_session.client.last_error.to_string_8, l_loaded and l_session.client.is_loaded)
			assert ("nine seconds: " + l_session.client.duration.out, (l_session.client.duration - 9.0).abs < 1.0e-6)
			l_total := 4 * 44100
			l_advanced := l_session.advance_to (l_total.to_integer_64, 2205, 4410)
			create l_recorded.make (l_total * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_total)
			create r.make (k)
			create l_reference.make (k, p, r.Tail_seconds)
			r.render_performance (p).do_nothing
			l_reference.set_gain (r.gain_applied)
			l_reference.set_speed (0.5)
			create l_scratch.make (512 * 8)
			create l_reference_pcm.make (l_total * 4)
			create l_kernels
			from until l_done >= l_total loop
				l_count := (l_total - l_done).min (512)
				l_reference.render (l_scratch.item, l_count)
				l_kernels.float_to_pcm16 (l_scratch.item, l_count.to_integer_64 * 2, l_reference_pcm.item + l_done * 4)
				l_done := l_done + l_count
			end
			assert ("advanced and recorded: " + l_session.recorded_frames.out, l_advanced and l_session.recorded_frames >= l_total)
			assert ("the sampler's output bit for bit (first difference " + l_kernels.first_difference (l_recorded.item, l_reference_pcm.item, l_total.to_integer_64 * 2).out + ")",
				l_kernels.first_difference (l_recorded.item, l_reference_pcm.item, l_total.to_integer_64 * 2) = -1)
			assert ("first kick one second in", l_recorded.read_integer_16 (44099 * 4) = 0 and l_recorded.read_integer_16 (44100 * 4) /= 0)
			assert ("stopped", l_session.finish)
			;(create {RAW_FILE}.make_with_name (l_path)).delete
		end

	test_nitro_max_map
			-- Larry's Alesis Nitro Max: its four tom rims and hi-hat extras, and the guess from a file
			-- that uses the foot splash (21).
		local
			m: DRUM_KEY_MAP
			l_midi: SIMPLE_MIDI
			f: MIDI_FILE
			t: MIDI_TRACK
			l_path: STRING_32
			l_import: DRUM_MIDI_IMPORT
		do
			create m.make_alesis_nitro_max
			assert ("toms and rims", m.voice (48) = Rack_tom_1 and m.voice (50) = Rack_tom_1 and m.voice (45) = Rack_tom_2 and m.voice (47) = Rack_tom_2
				and m.voice (43) = Floor_tom_1 and m.voice (58) = Floor_tom_1 and m.voice (41) = Floor_tom_2 and m.voice (39) = Floor_tom_2)
			assert ("hi-hat", m.voice (46) = Hi_hat_open and m.voice (23) = Hi_hat_open and m.voice (42) = Hi_hat_closed and m.voice (44) = Hi_hat_pedal and m.voice (21) = Hi_hat_pedal)
			assert ("cymbals", m.voice (49) = Crash and m.voice (57) = Crash_2 and m.voice (51) = Ride)
			create l_midi.make
			f := l_midi.new_file (0, 480)
			create t.make
			t.extend (create {MIDI_EVENT}.make_channel (0, 0x99, 36, 100))
			t.extend (create {MIDI_EVENT}.make_channel (120, 0x89, 36, 0))
			t.extend (create {MIDI_EVENT}.make_channel (480, 0x99, 21, 90))
			t.extend (create {MIDI_EVENT}.make_channel (600, 0x89, 21, 0))
			t.extend (create {MIDI_EVENT}.make_channel (960, 0x99, 39, 80))
			t.extend (create {MIDI_EVENT}.make_channel (1080, 0x89, 39, 0))
			f.extend (t)
			l_path := fixture ("written_nitro_test.mid")
			l_midi.write_file (f, l_path)
			create l_import.make
			l_import.import_file_guessing_map (l_path)
			assert ("guessed: " + l_import.last_map_name, l_import.last_map_name.same_string ("Alesis Nitro Max"))
			assert ("the rim of tom 4 is floor tom 2", attached l_import.last_score as al_s and then al_s.hit (3).voice = Floor_tom_2)
			;(create {RAW_FILE}.make_with_name (l_path)).delete
		end

	test_sticking_groove
			-- Eighth-note hi-hat, kick on 1 and 3, snare on 2 and 4: hi-hat right hand, snare left
			-- (crossed), kick right foot.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			i: INTEGER
		do
			s := three_bar_score
			from i := 0 until i > 7 loop
				if i = 0 or i = 4 then
					add_hit (s, i * 240, Kick)
				end
				add_hit (s, i * 240, Hi_hat_closed)
				if i = 2 or i = 6 then
					add_hit (s, i * 240, Snare)
				end
				i := i + 1
			end
			add_hit (s, 1920, Hi_hat_pedal)
			create k.make (s)
			from i := 1 until i > s.hit_count loop
				inspect s.hit (i).voice
				when Hi_hat_closed then assert ("hi-hat right " + i.out, k.limb (i) = k.Right_hand)
				when Snare then assert ("snare left " + i.out, k.limb (i) = k.Left_hand)
				when Kick then assert ("kick right foot", k.limb (i) = k.Right_foot)
				when Hi_hat_pedal then assert ("pedal left foot", k.limb (i) = k.Left_foot)
				else
				end
				i := i + 1
			end
		end

	test_sticking_fill
			-- Sixteenths down the four toms then a crash: alternating hands, right hand leading, the
			-- crash continuing the alternation (right).
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			i, l_expected: INTEGER
			l_toms: ARRAY [INTEGER]
		do
			s := three_bar_score
			add_hit (s, 0, Snare)
			l_toms := <<Rack_tom_1, Rack_tom_2, Floor_tom_1, Floor_tom_2>>
			from i := 0 until i > 15 loop
				add_hit (s, 1920 + i * 120, l_toms [i // 4 + 1])
				i := i + 1
			end
			add_hit (s, 3840, Kick)
			add_hit (s, 3840, Crash)
			create k.make (s)
			from i := 2 until i > 17 loop
				if (i - 2) \\ 2 = 0 then l_expected := k.Right_hand else l_expected := k.Left_hand end
				assert ("tom " + (i - 1).out + " " + k.limb_letter (i), k.limb (i) = l_expected)
				i := i + 1
			end
			assert ("crash right after 16 alternating", k.limb (19) = k.Right_hand and s.hit (19).voice = Crash)
		end

	test_sticking_pairs_and_fast_hats
			-- Ride with open hi-hat: right on the ride; fast hi-hat sixteenths alone alternate.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			i: INTEGER
		do
			s := three_bar_score
			add_hit (s, 0, Hi_hat_open)
			add_hit (s, 0, Ride)
			from i := 0 until i > 7 loop
				add_hit (s, 1920 + i * 90, Hi_hat_closed)
				i := i + 1
			end
			create k.make (s)
			assert ("ride right", (s.hit (1).voice = Ride and k.limb (1) = k.Right_hand) or (s.hit (2).voice = Ride and k.limb (2) = k.Right_hand))
			assert ("hi-hat left", (s.hit (1).voice = Hi_hat_open and k.limb (1) = k.Left_hand) or (s.hit (2).voice = Hi_hat_open and k.limb (2) = k.Left_hand))
			from i := 3 until i > 10 loop
				assert ("fast hi-hat alternates " + i.out + " " + k.limb_letter (i), (k.limb (i) = k.Right_hand) = ((i - 3) \\ 2 = 0))
				i := i + 1
			end
		end

	test_sticking_real_performance
			-- A real TD-11 performance: every hit gets a limb, feet play only kick and pedal, and no
			-- hand plays two separate hits closer than DRUM_STICKING.Fastest_seconds.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			i, j, l_too_fast: INTEGER
		do
			s := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_roland_td)
			create k.make (s)
			from i := 1 until i > s.hit_count loop
				if k.limb (i) = k.Right_foot then
					assert ("right foot only on the kick", s.hit (i).voice = Kick)
				elseif k.limb (i) = k.Left_foot then
					assert ("left foot only on the pedal", s.hit (i).voice = Hi_hat_pedal)
				else
					from j := i - 1 until j < 1 or else k.limb (j) = k.limb (i) loop
						j := j - 1
					end
					if j >= 1 and then s.hit (i).seconds - s.hit (j).seconds < k.Fastest_seconds and then s.hit (i).seconds - s.hit (j).seconds > k.Chord_seconds then
						l_too_fast := l_too_fast + 1
					end
				end
				i := i + 1
			end
			assert ("no hand too fast: " + l_too_fast.out, l_too_fast = 0)
		end

	test_sticking_family_down_the_toms
			-- Sixteenths down the four toms are one passage; singles leading right cost least (no
			-- crossing), so they are suggested and played; the family has all eight stickings.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			i: INTEGER
			l_toms: ARRAY [INTEGER]
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
		do
			s := three_bar_score
			l_toms := <<Rack_tom_1, Rack_tom_2, Floor_tom_1, Floor_tom_2>>
			from i := 0 until i > 15 loop
				add_hit (s, 1920 + i * 120, l_toms [i // 4 + 1])
				i := i + 1
			end
			create k.make (s)
			assert ("one passage of 16", k.passages.count = 1 and k.passages.first.count = 16)
			l_family := k.family (k.passages.first)
			assert ("eight stickings: " + l_family.count.out, l_family.count = 8)
			assert ("singles right lead suggested: " + l_family.first.name, l_family.first.name.same_string ("Singles, right lead") and l_family.first.is_suggested)
			assert ("and played", l_family.first.is_current and l_family.first.letters.same_string ("RLRL RLRL RLRL RLRL"))
			assert ("passage found by time", k.passage_at (2.5) = k.passages.first and k.passage_at (0.5) = Void)
		end

	test_sticking_family_up_the_toms_leads_left
			-- Sixteenths up from the floor toms: leading right crosses the arms on every move, so the
			-- passage is played leading left, and that is suggested.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			i: INTEGER
			l_toms: ARRAY [INTEGER]
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
			l_right_lead: REAL_64
		do
			s := three_bar_score
			l_toms := <<Floor_tom_2, Floor_tom_1, Rack_tom_2, Rack_tom_1>>
			from i := 0 until i > 7 loop
				add_hit (s, 1920 + i * 120, l_toms [i // 2 + 1])
				i := i + 1
			end
			create k.make (s)
			assert ("one passage", k.passages.count = 1)
			l_family := k.family (k.passages.first)
			assert ("left lead suggested: " + l_family.first.name + " " + l_family.first.cost.out, l_family.first.name.same_string ("Singles, left lead"))
			assert ("and played: " + k.limb_letter (1), k.limb (1) = k.Left_hand and l_family.first.is_current)
			across l_family as ic loop
				if ic.name.same_string ("Singles, right lead") then
					l_right_lead := ic.cost
				end
			end
			assert ("right lead costs more: " + l_right_lead.out, l_right_lead > l_family.first.cost + 3.0)
		end

	test_sticking_user_choices_kept
			-- A flipped hit and a chosen family member are played, go out as text, and come back on a
			-- fresh sticking of the same score; a line for no hit is counted, not taken.
		local
			s: DRUM_SCORE
			k, k2: DRUM_STICKING
			i: INTEGER
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
			l_text: STRING_8
		do
			s := three_bar_score
			from i := 0 until i > 7 loop
				add_hit (s, i * 240, Hi_hat_closed)
				i := i + 1
			end
			from i := 0 until i > 7 loop
				add_hit (s, 1920 + i * 120, Snare)
				i := i + 1
			end
			create k.make (s)
			assert ("hi-hat right", k.limb (1) = k.Right_hand)
			k.flip_hand (1)
			assert ("flipped to left", k.limb (1) = k.Left_hand and k.is_user_choice (1))
			l_family := k.family (k.passages.first)
			across l_family as ic loop
				if ic.name.same_string ("Paradiddles, right lead") then
					k.choose (k.passages.first, ic)
				end
			end
			assert ("paradiddles played", k.limb (9) = k.Right_hand and k.limb (10) = k.Left_hand and k.limb (11) = k.Right_hand and k.limb (12) = k.Right_hand)
			assert ("nine choices", k.user_choice_count = 9)
			l_text := k.user_choices_text
			l_text.append ("99999 R Snare%N")
			create k2.make (s)
			assert ("fresh: rules", k2.limb (1) = k2.Right_hand and k2.user_choice_count = 0)
			k2.load_user_choices (l_text)
			assert ("loaded 9, 1 unmatched: " + k2.last_loaded_count.out + " " + k2.last_unmatched_count.out, k2.last_loaded_count = 9 and k2.last_unmatched_count = 1)
			from i := 1 until i > s.hit_count loop
				assert ("same hand " + i.out, k2.limb (i) = k.limb (i))
				i := i + 1
			end
			assert ("current is the paradiddle", across k2.family (k2.passages.first) as ic some ic.is_current and ic.name.same_string ("Paradiddles, right lead") end)
			k2.forget_choices (k2.passages.first)
			assert ("back to the default", k2.limb (12) = k2.Left_hand and k2.user_choice_count = 1)
		end

	test_sticking_families_in_a_real_performance
			-- The TD-11 performance: every passage's family is ranked cheapest first with one current,
			-- and the default never costs more than the suggestion by more than the bias.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
		do
			s := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_roland_td)
			create k.make (s)
			print ("       passages in groove_jazz_fusion_96: " + k.passages.count.out + "%N")
			across k.passages as ic loop
				l_family := k.family (ic)
				assert ("ranked", across l_family as ic_choice all ic_choice.cost >= l_family.first.cost end)
				assert ("one current", across l_family as ic_choice some ic_choice.is_current end)
				assert ("passage in order", ic.start_seconds <= ic.end_seconds and ic.count >= k.Least_strokes)
				print ("       fill at " + ic.start_seconds.truncated_to_real.out + " s:")
				across ic.strokes as ic_stroke loop
					print (" " + s.hit (ic_stroke).seconds.truncated_to_real.out + "=" + voice_name (s.hit (ic_stroke).voice))
				end
				print ("%N         ")
				across l_family as ic_choice loop
					print (ic_choice.name + " " + ic_choice.letters + " " + ic_choice.cost.truncated_to_real.out + "; ")
				end
				print ("%N")
			end
		end

	test_bar_lines_for_loops
			-- Loops snap to the nearest bar line; the line after a time is the next one.
		local
			s: DRUM_SCORE
		do
			s := three_bar_score
			assert ("0.9 to 0", close_to (s.nearest_bar_line (0.9), 0.0))
			assert ("1.1 to 2", close_to (s.nearest_bar_line (1.1), 2.0))
			assert ("5.9 to the end", close_to (s.nearest_bar_line (5.9), 6.0))
			assert ("past the end to the end", close_to (s.nearest_bar_line (9.0), 6.0))
			assert ("after 2.0 is 4", close_to (s.bar_line_after (2.0), 4.0))
			assert ("after 2.1 is 4", close_to (s.bar_line_after (2.1), 4.0))
			assert ("after the end is the end", close_to (s.bar_line_after (6.0), 6.0))
		end

	test_midi_export_round_trip
			-- A real performance exported as MIDI reads back (General MIDI keys) as the same hits, bars
			-- and meters.
		local
			s, l_back: DRUM_SCORE
			l_export: DRUM_MIDI_EXPORT
			l_import: DRUM_MIDI_IMPORT
			l_path: STRING_32
			i: INTEGER
		do
			s := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_roland_td)
			create l_export.make (s)
			l_path := temporary_file ("export_round_trip.mid")
			l_export.write (l_path)
			assert ("written: " + l_export.last_error.to_string_8, not l_export.has_error)
			create l_import.make
			l_import.import_file (l_path, create {DRUM_KEY_MAP}.make_general_midi)
			assert ("reads back: " + l_import.last_error.to_string_8, not l_import.has_error)
			check attached l_import.last_score as al_back then
				l_back := al_back
			end
			assert ("same hits " + l_back.hit_count.out + " of " + s.hit_count.out, l_back.hit_count = s.hit_count)
			assert ("same bars", l_back.bar_count = s.bar_count and l_back.bar (l_back.bar_count).numerator = s.bar (s.bar_count).numerator)
			assert ("same hits, tick, drum and velocity", same_hits (s, l_back))
			from i := 1 until i > s.hit_count loop
				assert ("same seconds " + i.out, (s.hit (i).seconds - l_back.hit (i).seconds).abs < 1.0e-4)
				i := i + 1
			end
		end

	test_musicxml_export
			-- A groove, a fill with its sticking, and triplets as MusicXML: it parses; every measure's
			-- hands and feet each fill the bar; every hit is a note once; R and L ride on the fill.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			l_export: DRUM_MUSICXML_EXPORT
			i: INTEGER
			l_fill: ARRAY [INTEGER]
		do
			s := three_bar_score
			l_fill := <<Snare, Snare, Rack_tom_1, Rack_tom_1, Rack_tom_2, Rack_tom_2, Floor_tom_1, Floor_tom_1>>
			from i := 0 until i > 7 loop
				if i = 0 or i = 4 then
					add_hit (s, i * 240, Kick)
				end
				add_hit (s, i * 240, Hi_hat_closed)
				if i = 2 or i = 6 then
					add_hit (s, i * 240, Snare)
				end
				i := i + 1
			end
			from i := 0 until i > 7 loop
				add_hit (s, 1920 + i * 120, l_fill [i + 1])
				i := i + 1
			end
			add_hit (s, 2880, Ride)
			add_hit (s, 3040, Ride)
			add_hit (s, 3200, Ride)
			add_hit (s, 3840, Crash)
			add_hit (s, 3840, Kick)
			create k.make (s)
			create l_export.make (s, k)
			assert ("every hit a note: " + l_export.note_count.out, l_export.note_count = s.hit_count)
			assert ("the fill lettered: " + l_export.lettered_count.out, l_export.lettered_count >= 8)
			assert_measures_fill (l_export, 3)
			assert ("a triplet", l_export.text.has_substring ("<actual-notes>3</actual-notes>") and l_export.text.has_substring ("<tuplet type=%"start%""))
			assert ("sixteenth beams", l_export.text.has_substring ("<beam number=%"2%">begin</beam>"))
			assert ("x heads and a fingering", l_export.text.has_substring ("<notehead>x</notehead>") and l_export.text.has_substring ("<fingering>R</fingering>"))
		end

	test_musicxml_export_real_performance
			-- The TD-11 performance as MusicXML: it parses, every measure fills, every hit is a note.
		local
			s: DRUM_SCORE
			l_export: DRUM_MUSICXML_EXPORT
		do
			s := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_roland_td)
			create l_export.make (s, create {DRUM_STICKING}.make (s))
			assert ("every hit a note: " + l_export.note_count.out + " of " + s.hit_count.out, l_export.note_count = s.hit_count)
			assert_measures_fill (l_export, s.bar_count)
			l_export.write (temporary_file ("export_jazz_fusion.musicxml"))
			assert ("written", not l_export.has_error)
		end

	test_musicxml_import_kit_chart
			-- A hand-written chart in Finale's drum layout: repeats with endings and a measure repeat
			-- played out, instruments by MIDI key and by name, the flam, ghost, tie, accent and
			-- dynamics, the tempo change, and the chart's sticking.
		local
			l_import: DRUM_MUSICXML_IMPORT
			s: DRUM_SCORE
			k: DRUM_STICKING
		do
			create l_import.make
			l_import.import_file (fixture ("musicxml/kit_chart.musicxml"))
			assert ("imports: " + l_import.last_error.to_string_8, not l_import.has_error)
			check attached l_import.last_score as al_score then
				s := al_score
			end
			assert ("5 written, 6 played: " + l_import.written_measures.out + " " + l_import.played_measures.out, l_import.written_measures = 5 and l_import.played_measures = 6)
			assert ("six 4/4 bars", s.bar_count = 6 and across 1 |..| 6 as ic all s.bar (ic).numerator = 4 and s.bar (ic).denominator = 4 end)
			assert ("46 hits: " + s.hit_count.out, s.hit_count = 46)
			assert ("100 BPM, then 140 in the second ending", close_to (s.bar (2).start_seconds, 2.4) and close_to (s.bar (6).start_seconds, 12.0)
				and close_to (s.bar (6).end_seconds, 12.0 + 4 * 60.0 / 140.0))
			assert ("open hi-hat by MIDI key: " + s.count_of_voice (Hi_hat_open).out, s.count_of_voice (Hi_hat_open) = 2)
			assert ("high tom by its name: " + s.count_of_voice (Rack_tom_1).out, s.count_of_voice (Rack_tom_1) = 4)
			assert ("crash 3, kick 5", s.count_of_voice (Crash) = 3 and s.count_of_voice (Kick) = 5)
			assert ("the measure repeat copied bar 1: " + s.count_of_voice (Hi_hat_closed).out, s.count_of_voice (Hi_hat_closed) = 14)
			assert ("kick from its dynamics attribute", has_hit (s, 0, Kick, 45))
			assert ("the flam's grace note before bar 3", has_hit (s, 3810, Snare, 60) and has_hit (s, 7650, Snare, 60))
			assert ("the ghost note", has_hit (s, 3840 + 480, Snare, 35))
			assert ("the accented tom", has_hit (s, 5760, Rack_tom_1, 120))
			assert ("the tie makes one hit", not has_hit (s, 3840 + 1440, Snare, 90) and has_hit (s, 3840 + 960, Snare, 90))
			create k.make (s)
			k.load_user_choices (l_import.sticking_text)
			assert ("18 sticking marks: " + k.last_loaded_count.out + " and " + k.last_unmatched_count.out, k.last_loaded_count = 18 and k.last_unmatched_count = 0)
			assert ("bar 3 sixteenths R L", k.limb (k.index_of (hit_at (s, 3840, Snare))) = k.Right_hand and k.limb (k.index_of (hit_at (s, 3960, Snare))) = k.Left_hand)
		end

	test_musicxml_import_lilypond_percussion
			-- The MusicXML test suite's 73a (MIT, Reinhold Kainhofer): the timpani part is pitched and
			-- left out; the cymbal and triangle staves have no instruments, so their part names say
			-- what they are.
		local
			l_import: DRUM_MUSICXML_IMPORT
			s: DRUM_SCORE
		do
			create l_import.make
			l_import.import_file (fixture ("musicxml/73a-Percussion.xml"))
			assert ("imports: " + l_import.last_error.to_string_8, not l_import.has_error)
			check attached l_import.last_score as al_score then
				s := al_score
			end
			assert ("two parts: " + l_import.part_names.count.out, l_import.part_names.count = 2 and l_import.part_names.first.same_string ("Cymbals"))
			assert ("two bars at 120", s.bar_count = 2 and close_to (s.bar (2).start_seconds, 2.0))
			assert ("six hits: " + s.hit_count.out, s.hit_count = 6)
			assert ("cymbals are crashes", s.count_of_voice (Crash) = 3 and has_hit (s, 0, Crash, 90) and has_hit (s, 1440, Crash, 90) and has_hit (s, 1920, Crash, 90))
			assert ("the triangle is another instrument", s.count_of_voice (Other) = 3)
		end

	test_musicxml_round_trip
			-- simple_drums' own MusicXML reads back as the same hits (tick, drum, velocity: each note
			-- carries its dynamics) and the same sticking letters.
		local
			s: DRUM_SCORE
			k: DRUM_STICKING
			l_export: DRUM_MUSICXML_EXPORT
			l_import: DRUM_MUSICXML_IMPORT
			i: INTEGER
		do
			s := three_bar_score
			from i := 0 until i > 7 loop
				if i = 0 or i = 4 then
					add_hit (s, i * 240, Kick)
				end
				add_hit (s, i * 240, Hi_hat_closed)
				if i = 2 or i = 6 then
					add_hit (s, i * 240, Snare)
				end
				i := i + 1
			end
			from i := 0 until i > 7 loop
				add_hit (s, 1920 + i * 120, Rack_tom_2)
				i := i + 1
			end
			add_hit (s, 2880, Ride)
			add_hit (s, 3040, Ride)
			add_hit (s, 3200, Ride)
			add_hit (s, 3840, Crash)
			add_hit (s, 3840, Kick)
			create k.make (s)
			create l_export.make (s, k)
			create l_import.make
			l_import.import_text (l_export.text, "round trip")
			assert ("reads back: " + l_import.last_error.to_string_8, not l_import.has_error)
			check attached l_import.last_score as al_back then
				assert ("same bars", al_back.bar_count = 3)
				assert ("same hits", same_hits (s, al_back))
			end
			assert ("same letters: " + l_import.sticking_text.occurrences ('%N').out + " of " + l_export.lettered_count.out, l_import.sticking_text.occurrences ('%N') = l_export.lettered_count)
		end

	test_notation_groove
			-- Eighth-note hi-hat, snare on 2 and 4, kick on 1 and 3: each beat's hands are two eighths
			-- (the backbeat's first a chord of hi-hat and snare); the feet a quarter note or a quarter rest.
		local
			s: DRUM_SCORE
			n: DRUM_NOTATION
			b: DRUM_NOTATION_BEAT
			i: INTEGER
		do
			s := three_bar_score
			from i := 0 until i > 7 loop
				if i = 0 or i = 4 then
					add_hit (s, i * 240, Kick)
				end
				add_hit (s, i * 240, Hi_hat_closed)
				if i = 2 or i = 6 then
					add_hit (s, i * 240, Snare)
				end
				i := i + 1
			end
			create n.make (s)
			assert ("three bars of four beats", n.bars.count = 3 and n.bars [1].beats.count = 4 and n.bars [1].length_in_sixteenths = 16)
			across n.bars [1].beats as ic loop
				assert ("straight", not ic.is_triplet)
				assert ("two eighths", ic.hands.count = 2 and ic.hands [1].at = 0 and ic.hands [1].length = 2 and ic.hands [2].at = 2 and ic.hands [2].length = 2)
			end
			b := n.bars [1].beats [2]
			assert ("backbeat chord", b.hands [1].hits.count = 2)
			assert ("kick a quarter", n.bars [1].beats [1].feet.count = 1 and not n.bars [1].beats [1].feet [1].is_rest and n.bars [1].beats [1].feet [1].length = 4)
			assert ("then a quarter rest", n.bars [1].beats [2].feet.count = 1 and n.bars [1].beats [2].feet [1].is_rest and n.bars [1].beats [2].feet [1].length = 4)
			assert ("an empty bar is rests", across n.bars [3].beats as ic all ic.hands.count = 1 and ic.hands [1].is_rest end)
		end

	test_notation_rhythms
			-- Sixteenths; an off-beat eighth after an eighth rest; a dotted eighth and a sixteenth.
		local
			s: DRUM_SCORE
			n: DRUM_NOTATION
			b: DRUM_NOTATION_BEAT
			i: INTEGER
		do
			s := three_bar_score
			from i := 0 until i > 3 loop
				add_hit (s, i * 120, Snare)
				i := i + 1
			end
			add_hit (s, 720, Snare)
			add_hit (s, 960, Snare)
			add_hit (s, 1320, Snare)
			create n.make (s)
			b := n.bars [1].beats [1]
			assert ("four sixteenths", b.hands.count = 4 and across b.hands as ic all ic.length = 1 and not ic.is_rest end)
			b := n.bars [1].beats [2]
			assert ("eighth rest, eighth", b.hands.count = 2 and b.hands [1].is_rest and b.hands [1].length = 2 and not b.hands [2].is_rest and b.hands [2].length = 2)
			b := n.bars [1].beats [3]
			assert ("dotted eighth, sixteenth", b.hands.count = 2 and b.hands [1].length = 3 and b.hands [2].at = 3 and b.hands [2].length = 1)
		end

	test_notation_triplets
			-- Exact eighth-note triplets, and a swung pair (330 ticks, nearer 320 than 360), are written
			-- as triplets; straight eighths are not.
		local
			s: DRUM_SCORE
			n: DRUM_NOTATION
			b: DRUM_NOTATION_BEAT
		do
			s := three_bar_score
			add_hit (s, 0, Ride)
			add_hit (s, 160, Ride)
			add_hit (s, 320, Ride)
			add_hit (s, 480, Ride)
			add_hit (s, 810, Ride)
			add_hit (s, 960, Ride)
			add_hit (s, 1200, Ride)
			create n.make (s)
			b := n.bars [1].beats [1]
			assert ("triplet", b.is_triplet and b.units = 3 and b.hands.count = 3 and across b.hands as ic all ic.length = 1 end)
			b := n.bars [1].beats [2]
			assert ("swung: triplet quarter then triplet eighth", b.is_triplet and b.hands.count = 2 and b.hands [1].length = 2 and b.hands [2].at = 2 and b.hands [2].length = 1)
			b := n.bars [1].beats [3]
			assert ("straight eighths stay straight", not b.is_triplet and b.hands.count = 2 and b.hands [1].length = 2)
		end

	test_notation_odd_meter_and_real_performance
			-- 5/8 bars are a dotted quarter and a quarter; in a real performance every hit is written
			-- exactly once and every voice fills its beat.
		local
			s: DRUM_SCORE
			n: DRUM_NOTATION
			l_written: INTEGER
		do
			s := score ("groove_merengue_5_8.mid", create {DRUM_KEY_MAP}.make_roland_td)
			create n.make (s)
			assert ("5/8: 6 and 4 sixteenths", n.bars [3].beats.count = 2 and n.bars [3].beats [1].length_in_sixteenths = 6 and n.bars [3].beats [2].length_in_sixteenths = 4)
			s := score ("groove_jazz_fusion_96.mid", create {DRUM_KEY_MAP}.make_roland_td)
			create n.make (s)
			across n.bars as ic_bar loop
				across ic_bar.beats as ic_beat loop
					assert ("hands fill", ic_beat.units_of (ic_beat.hands) = ic_beat.units)
					assert ("feet fill", ic_beat.units_of (ic_beat.feet) = ic_beat.units)
					across ic_beat.hands as ic loop
						l_written := l_written + ic.hits.count
					end
					across ic_beat.feet as ic loop
						l_written := l_written + ic.hits.count
					end
				end
			end
			assert ("every hit once: " + l_written.out + " of " + s.hit_count.out, l_written = s.hit_count)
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

	test_kit_install
			-- A kit zip whose SHA-256 matches unpacks into its home, every file byte for byte, and reads as a kit
			-- there. A zip whose hash differs installs nothing.
		local
			l_download: DRUM_KIT_DOWNLOAD
			l_zip: STRING_8
			l_home: PATH
			l_kit: DRUM_KIT
			l_source: DIRECTORY
			l_same: BOOLEAN
		do
			l_zip := kit_zip (Void, True)
			l_home := scratch_folder ("kit_install", False).extended ("big_rusty")
			create l_download.make
			l_download.set_home (l_home)
			assert ("not there yet", not l_download.is_installed)
			l_download.install (l_zip, (create {SIMPLE_HASH}.make).sha256 (l_zip))
			assert ("installed: " + l_download.last_error.to_string_8, not l_download.has_error and l_download.is_installed)
			assert ("seven files: " + l_download.installed_count.out, l_download.installed_count = 7)
			create l_source.make_with_path (create {PATH}.make_from_string (fixture_folder ("tiny_kit")))
			l_same := True
			across l_source.entries as ic loop
				if not ic.is_current_symbol and not ic.is_parent_symbol then
					l_same := l_same and file_bytes (l_home.extended_path (ic)).same_string (file_bytes (l_source.path.extended_path (ic)))
				end
			end
			assert ("byte for byte", l_same)
			create l_kit.make_from_folder (l_home.name)
			assert ("reads as a kit: " + l_kit.last_error.to_string_8, not l_kit.has_error)
			l_home := scratch_folder ("kit_install_damaged", False).extended ("big_rusty")
			l_download.set_home (l_home)
			l_download.install (l_zip, "0000000000000000000000000000000000000000000000000000000000000000")
			assert ("damaged: " + l_download.last_error.to_string_8, l_download.has_error and l_download.last_error.has_substring ("damaged"))
			assert ("nothing installed", not l_download.is_installed and l_download.installed_count = 0 and not (create {DIRECTORY}.make_with_path (l_home)).exists)
		end

	test_kit_install_refuses_bad_zips
			-- Entry names come from outside: only plain files inside the kit's folder are written, and a zip
			-- with anything else, or with no kit.txt, installs nothing.
		local
			l_download: DRUM_KIT_DOWNLOAD
			l_zip: STRING_8
			l_home: PATH
		do
			create l_download.make
			assert ("a plain sample", l_download.is_plain_entry ("big_rusty/kick_v064_r1.wav") and l_download.is_plain_entry ("big_rusty/kit.txt"))
			assert ("nothing that climbs out or hides", not l_download.is_plain_entry ("big_rusty/../evil.txt") and not l_download.is_plain_entry ("big_rusty/sub/x.wav")
				and not l_download.is_plain_entry ("big_rusty/a%/92/b.wav") and not l_download.is_plain_entry ("big_rusty/.hidden")
				and not l_download.is_plain_entry ("big_rusty/") and not l_download.is_plain_entry ("other/kick.wav") and not l_download.is_plain_entry ("big_rusty/c:x.wav"))
			l_zip := kit_zip ("big_rusty/../evil.txt", True)
			l_home := scratch_folder ("kit_refuse", False).extended ("big_rusty")
			l_download.set_home (l_home)
			l_download.install (l_zip, (create {SIMPLE_HASH}.make).sha256 (l_zip))
			assert ("outside the folder: " + l_download.last_error.to_string_8, l_download.has_error and l_download.last_error.has_substring ("outside"))
			assert ("nothing written", not (create {DIRECTORY}.make_with_path (l_home)).exists and not (create {RAW_FILE}.make_with_path (l_home.extended ("..").extended ("evil.txt"))).exists)
			l_zip := kit_zip (Void, False)
			l_download.install (l_zip, (create {SIMPLE_HASH}.make).sha256 (l_zip))
			assert ("no kit.txt: " + l_download.last_error.to_string_8, l_download.has_error and l_download.last_error.has_substring ("kit.txt") and not l_download.is_installed)
		end

	test_models_manifest
			-- Each model has its own file, size, SHA-256 and https address in release models-1; only the
			-- transcriber waits for its license, and accepting it is remembered. A file of the wrong size
			-- is not an installed model.
		local
			l_models: DRUM_MODELS
			l_check: DRUMS_FILE_DOWNLOAD
			l_file: PLAIN_TEXT_FILE
		do
			create l_models.make
			create l_check.make
			l_models.set_home (scratch_folder ("models", False))
			assert ("three models", across 1 |..| 3 as ic all l_models.is_model (ic) end and not l_models.is_model (0) and not l_models.is_model (4))
			assert ("own files", not l_models.file_name (1).same_string (l_models.file_name (2)) and not l_models.file_name (2).same_string (l_models.file_name (3)))
			assert ("hashes", across 1 |..| 3 as ic all l_check.is_sha256 (l_models.sha256 (ic)) end)
			assert ("addresses", across 1 |..| 3 as ic all l_models.url (ic).starts_with ("https://github.com/simple-eiffel/simple_drums/releases/download/models-1/") end)
			assert ("sizes", l_models.megabytes (l_models.Separator) = 317 and l_models.megabytes (l_models.Beats) = 191 and l_models.megabytes (l_models.Transcriber) = 2)
			assert ("only the transcriber has a license to accept", not l_models.needs_license (l_models.Separator) and not l_models.needs_license (l_models.Beats) and l_models.needs_license (l_models.Transcriber))
			assert ("not yet accepted", not l_models.is_license_accepted and l_models.may_fetch (l_models.Beats) and not l_models.may_fetch (l_models.Transcriber))
			assert ("names its license", l_models.license_text.has_substring ("NonCommercial") and l_models.license_text.has_substring ("Zehren"))
			l_models.accept_license
			assert ("accepted", l_models.is_license_accepted and l_models.may_fetch (l_models.Transcriber))
			create l_file.make_with_path (l_models.path (l_models.Transcriber))
			l_file.open_write
			l_file.put_string ("not a model")
			l_file.close
			assert ("the wrong size is not installed", not l_models.is_installed (l_models.Transcriber) and not l_models.is_installed (l_models.Separator))
		end

	test_file_download_refuses
			-- A download needs an https address and a SHA-256, checked when it runs; nothing is written without
			-- them. The bytes wait under the target's name plus .part.
		local
			l_download: DRUMS_FILE_DOWNLOAD
			l_target: PATH
		do
			create l_download.make
			l_target := scratch_folder ("refuse", True).extended ("model.onnx")
			assert ("part name", l_download.part_path (l_target).name.ends_with ("model.onnx.part"))
			l_download.fetch ("The test file", "http://example.com/model.onnx", 10, "40d69a7dfad530914c359ec048363e1025eb038581926b17db813db7c3cfb7f7", l_target)
			assert ("not https: " + l_download.last_error.to_string_8, l_download.has_error and not l_download.is_offline and l_download.last_error.has_substring ("The test file"))
			l_download.fetch ("The test file", "https://example.com/model.onnx", 10, "40D69A7D", l_target)
			assert ("no proper hash", l_download.has_error)
			assert ("nothing written", not (create {RAW_FILE}.make_with_path (l_target)).exists and not (create {RAW_FILE}.make_with_path (l_download.part_path (l_target))).exists)
			assert ("hash form", l_download.is_sha256 ("40d69a7dfad530914c359ec048363e1025eb038581926b17db813db7c3cfb7f7") and not l_download.is_sha256 ("40D69A7DFAD530914C359EC048363E1025EB038581926B17DB813DB7C3CFB7F7"))
		end

	test_stem_overlap_add
			-- Step 3b: the window ramps as numpy linspace does, and when each segment's "stem" is the segment
			-- itself the overlap-add gives the song back (the weights divide out), over three segments with a
			-- short last one.
		local
			l_kernels: DRUMS_STEM_KERNELS
			l_song, l_out: DRUMS_STEREO_AUDIO
			l_window, l_weight, l_segment: MANAGED_POINTER
			l_random: RANDOM
			l_n, l_t, l_stride: INTEGER
			l_start, l_count: INTEGER_64
			i: INTEGER
		do
			create l_kernels
			l_n := {DRUMS_STEM_SEPARATOR}.Segment_frames
			l_t := {DRUMS_STEM_SEPARATOR}.Overlap_frames
			l_stride := {DRUMS_STEM_SEPARATOR}.Stride
			create l_window.make (l_n * 4)
			l_kernels.stem_window (l_window.item, l_n, l_t)
			assert ("ramp starts at 0", l_window.read_real_32 (0) = 0.0)
			assert ("ramp step", l_window.read_real_32 (4) = (1.0 / (l_t - 1)).truncated_to_real)
			assert ("top at the ramp's end", l_window.read_real_32 ((l_t - 1) * 4) = 1.0 and l_window.read_real_32 (l_t * 4) = 1.0)
			assert ("falls to 0", l_window.read_real_32 ((l_n - 1) * 4) = 0.0 and l_window.read_real_32 ((l_n - l_t) * 4) = 1.0)
			create l_song.make (700_000, 44_100)
			create l_random.set_seed (7)
			from i := 1 until i >= 1_400_000 loop
				if i /= 700_000 then
					l_song.samples.put_real_32 ((l_random.double_item - 0.5).truncated_to_real, i * 4)
				end
				l_random.forth
				i := i + 1
			end
			create l_out.make (700_000, 44_100)
			create l_weight.make (700_000 * 4)
			l_weight.item.memory_set (0, l_weight.count)
			create l_segment.make (l_n * 8)
			from i := 0 until i * l_stride >= 700_000 loop
				l_start := i.to_integer_64 * l_stride
				l_count := (700_000 - l_start).min (l_n)
				l_kernels.stem_cut (l_segment.item, l_song.samples.item, 700_000, l_start, l_count, l_n)
				l_kernels.stem_add (l_out.samples.item, l_weight.item, 700_000, l_start, l_count, l_segment.item, l_n, l_window.item)
				i := i + 1
			end
			assert ("three segments", i = 3)
			l_kernels.stem_divide (l_out.samples.item, l_weight.item, 700_000)
			assert ("the song back: " + l_out.difference (l_song).percent_of_peak.out, l_out.difference (l_song).percent_of_peak < 0.0001)
		end

	test_stereo_audio_read
			-- Step 3b: a float WAV reads back exactly at its own rate; at another rate it is resampled to the
			-- right length with its level kept; a mono file reads to both sides.
		local
			l_audio, l_back: DRUMS_STEREO_AUDIO
			l_mono: AUDIO_FLOAT_BUFFER
			l_folder, l_path: PATH
			i: INTEGER
		do
			l_folder := scratch_folder ("stereo_audio", True)
			create l_audio.make (48_000, 48_000)
			from i := 0 until i >= 48_000 loop
				l_audio.samples.put_real_32 ((0.8 * {DOUBLE_MATH}.sine (2 * {DOUBLE_MATH}.pi * 1000 * i / 48_000)).truncated_to_real, i * 4)
				l_audio.samples.put_real_32 ((0.4 * {DOUBLE_MATH}.sine (2 * {DOUBLE_MATH}.pi * 1000 * i / 48_000)).truncated_to_real, (48_000 + i) * 4)
				i := i + 1
			end
			l_path := l_folder.extended ("tone.wav")
			l_audio.save (l_path)
			assert ("saved: " + l_audio.last_error.to_string_8, not l_audio.has_error)
			create l_back.make (0, 44_100)
			l_back.read (l_path, 48_000)
			assert ("read: " + l_back.last_error.to_string_8, not l_back.has_error and l_back.frames = 48_000 and l_back.sample_rate = 48_000)
			assert ("exact at its own rate", l_back.difference (l_audio).percent_of_peak = 0.0)
			l_back.read (l_path, 44_100)
			assert ("resampled length " + l_back.frames.out, not l_back.has_error and l_back.frames = 44_100 and l_back.sample_rate = 44_100)
			assert ("level kept " + l_back.peak.out, (l_back.peak - 0.8).abs < 0.01)
			assert ("right is half the left", (l_back.item (22_050, 1) - l_back.item (22_050, 0) / 2).abs < 0.001)
			create l_mono.make (1000, 1, 44_100)
			from i := 0 until i >= 1000 loop
				l_mono.put ((i / 1000).truncated_to_real, i, 0)
				i := i + 1
			end
			l_mono.save_to_wav (l_folder.extended ("mono.wav").name)
			l_back.read (l_folder.extended ("mono.wav"), 44_100)
			assert ("mono to both sides", not l_back.has_error and l_back.frames = 1000 and l_back.item (500, 0) = l_back.item (500, 1) and l_back.item (500, 0) = 0.5)
			l_back.read (l_folder.extended ("missing.wav"), 44_100)
			assert ("a missing file is an error", l_back.has_error)
		end

	test_gpu_plugin_manifest
			-- Step 3b: the graphics card plug-in comes from NVIDIA's release over https by its SHA-256, every file
			-- in its zip is a plain entry of its folder, and nothing is installed in an empty home.
		local
			l_plugin: DRUMS_GPU_PLUGIN
			l_check: DRUMS_FILE_DOWNLOAD
			l_unpacker: DRUMS_ZIP_FOLDER
		do
			create l_plugin.make
			create l_check.make
			l_plugin.set_home (scratch_folder ("gpu_plugin", False))
			assert ("https", l_plugin.Url.starts_with ("https://github.com/NVIDIA/TensorRT-RTX-EP-ABI/releases/download/v0.5.0/"))
			assert ("hash", l_check.is_sha256 (l_plugin.Sha256))
			assert ("size", l_plugin.Size = 112_819_790 and l_plugin.Megabytes = 113)
			assert ("not installed", not l_plugin.is_installed)
			assert ("cache beside it", l_plugin.cache.parent.same_as (l_plugin.home.parent))
			create l_unpacker.make ({STRING_32} "The graphics card plug-in", l_plugin.Folder_name, l_plugin.Provider_file)
			assert ("its files are plain", across <<"LICENSE", "GIT_COMMIT_ID", "onnxruntime_providers_nv_tensorrt_rtx.dll", "tensorrt_rtx_1_7.dll", "tensorrt_onnxparser_rtx_1_7.dll", "tensorrt_plugins.dll", "Privacy.md", "ThirdPartyNotices.txt", "TRT_RTX_Acknowledgements.txt", "TRT_RTX_README.txt", "tensorrt_rtx_provider_options.h">> as ic all l_unpacker.is_plain_entry (l_plugin.Folder_name + "/" + ic) end)
			assert ("nothing that climbs out", not l_unpacker.is_plain_entry (l_plugin.Folder_name + "/../x.dll") and not l_unpacker.is_plain_entry ("other/x.dll"))
		end

feature {NONE} -- Kit zips

	kit_zip (a_extra: detachable STRING_8; a_with_kit_txt: BOOLEAN): STRING_8
			-- The bytes of the tiny kit zipped as the published kit is (its files under big_rusty/), kit.txt only when
			-- `a_with_kit_txt', and an entry named `a_extra' holding "x" when there is one.
		local
			l_zip: SIMPLE_ZIP
			l_path: PATH
			l_source: DIRECTORY
		do
			l_path := scratch_folder ("kit_zip", True).extended ("kit.zip")
			create l_source.make_with_path (create {PATH}.make_from_string (fixture_folder ("tiny_kit")))
			create l_zip.make
			l_zip.begin_create (l_path.utf_8_name)
			across l_source.entries as ic loop
				if not ic.is_current_symbol and not ic.is_parent_symbol and (a_with_kit_txt or not ic.name.same_string ("kit.txt")) then
					l_zip.add_entry_from_string ("big_rusty/" + ic.utf_8_name, file_bytes (l_source.path.extended_path (ic)))
				end
			end
			if attached a_extra as al_extra then
				l_zip.add_entry_from_string (al_extra, "x")
			end
			l_zip.end_create
			assert ("zipped: " + l_zip.last_error, not l_zip.has_error)
			Result := file_bytes (l_path)
		end

	file_bytes (a_path: PATH): STRING_8
			-- Everything in the file at `a_path'.
		local
			l_file: RAW_FILE
		do
			create l_file.make_with_path (a_path)
			l_file.open_read
			l_file.read_stream (l_file.count)
			Result := l_file.last_string.twin
			l_file.close
		end

	scratch_folder (a_name: STRING_8; a_create: BOOLEAN): PATH
			-- simple_drums_tests/`a_name' in the temporary folder, emptied, and made again when `a_create'.
		local
			l_folder: DIRECTORY
		do
			check attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
				Result := al_temp.extended ("simple_drums_tests").extended (a_name)
			end
			create l_folder.make_with_path (Result)
			if l_folder.exists then
				l_folder.recursive_delete
			end
			if a_create then
				l_folder.recursive_create_dir
			end
		end

end
