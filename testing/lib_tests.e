note
	description: "[
		Tests for simple_drums step 1b. Self-contained: songs are generated here (a groove of kick,
		snare and hi-hat with a quiet tone) into a temporary folder that `remove_fixtures' deletes.
		Every pass mark prints its numbers and PASS or FAIL through `report_mark'; `mark_failures'
		lists the failed ones. Nothing is played aloud: the worker tests write to a memory sink, and
		the device test plays digital silence.
	]"
	author: "Larry Rix"

class
	LIB_TESTS

inherit
	TEST_SET_BASE

feature -- Pass marks

	mark_passes: INTEGER
			-- Marks reported as PASS so far.

	mark_failures: ARRAYED_LIST [STRING]
			-- Marks reported as FAIL so far, each with its detail.
		attribute
			create Result.make (8)
		end

	mark_skipped: ARRAYED_LIST [STRING]
			-- Marks skipped for want of a device or a fixture, each with the reason.
		attribute
			create Result.make (4)
		end

	report_mark (a_id: STRING; a_ok: BOOLEAN; a_detail: STRING)
			-- Print one mark with its verdict and keep the count.
		do
			if a_ok then
				mark_passes := mark_passes + 1
				print ("  MARK " + a_id + ": PASS  " + a_detail + "%N")
			else
				mark_failures.extend (a_id + "  " + a_detail)
				print ("  MARK " + a_id + ": FAIL  " + a_detail + "%N")
			end
		end

	report_skip (a_id: STRING; a_reason: STRING)
			-- Print a mark that could not run, and why.
		do
			mark_skipped.extend (a_id + "  " + a_reason)
			print ("  MARK " + a_id + ": SKIPPED  " + a_reason + "%N")
		end

feature -- Pass mark 1: loading songs

	test_song_loading
			-- 16-bit and float WAV, six channels, a missing file, a file that is not audio, an MP3.
		local
			l_buffer, l_six: AUDIO_FLOAT_BUFFER
			l_pcm: AUDIO_BUFFER
			l_song: DRUMS_SONG
			l_path: STRING
			f, c: INTEGER
			l_worst_stored, l_worst_original, l_difference: REAL_64
			l_mismatches: INTEGER
			l_expected_left, l_expected_right, l_k: REAL_64
			l_mix_worst: REAL_64
			l_ok: BOOLEAN
		do
			l_buffer := fixtures.groove (44100, 2, 88200)
				-- 16-bit
			l_path := fixtures.write_pcm16 (l_buffer, "groove16.wav")
			create l_song.make
			l_song.load (l_path)
			create l_pcm.make_from_wav (l_path)
			l_ok := l_song.is_loaded and l_song.frame_count = 88200 and l_song.sample_rate = 44100 and l_song.channels = 2
			if l_ok then
				from f := 0 until f >= 88200 loop
					from c := 0 until c >= 2 loop
						l_difference := (l_song.source.item (f, c) - l_pcm.sample_at (f, c)).abs
						if l_difference > l_worst_stored then
							l_worst_stored := l_difference
						end
						l_difference := (l_song.source.item (f, c) - l_buffer.item (f, c)).abs
						if l_difference > l_worst_original then
							l_worst_original := l_difference
						end
						c := c + 1
					end
					f := f + 1
				end
			end
			report_mark ("1a 16-bit WAV", l_ok and l_worst_stored <= 1.0 / 32768.0 and l_worst_original <= 1.0 / 32768.0,
				"frames " + l_song.frame_count.out + " (written 88200), rate " + l_song.sample_rate.out + " (44100), channels " + l_song.channels.out + " (2); worst difference from the stored 16-bit value " + (l_worst_stored * 32768.0).out + " of 1/32768, from the original float " + (l_worst_original * 32768.0).out + " of 1/32768")
				-- float
			l_path := fixtures.write_float (l_buffer, "groove32.wav")
			create l_song.make
			l_song.load (l_path)
			l_ok := l_song.is_loaded and l_song.frame_count = 88200 and l_song.sample_rate = 44100 and l_song.channels = 2
			if l_ok then
				from f := 0 until f >= 88200 loop
					from c := 0 until c >= 2 loop
						if l_song.source.item (f, c) /= l_buffer.item (f, c) then
							l_mismatches := l_mismatches + 1
						end
						c := c + 1
					end
					f := f + 1
				end
			end
			report_mark ("1b float WAV", l_ok and l_mismatches = 0,
				"frames " + l_song.frame_count.out + ", rate " + l_song.sample_rate.out + ", channels " + l_song.channels.out + "; samples that differ: " + l_mismatches.out + " of 176400 (exact)")
				-- six channels
			create l_six.make (1000, 6, 44100)
			from f := 0 until f >= 1000 loop
				from c := 0 until c >= 6 loop
					l_six.put ((((f * 7 + c * 13) \\ 200 - 100) / 200.0).truncated_to_real, f, c)
					c := c + 1
				end
				f := f + 1
			end
			l_path := fixtures.write_float (l_six, "six.wav")
			create l_song.make
			l_song.load (l_path)
			l_ok := l_song.is_loaded and l_song.frame_count = 1000 and l_song.channels = 2 and l_song.sample_rate = 44100
			l_k := 0.70710678118654752
			if l_ok then
				from f := 0 until f >= 1000 loop
					l_expected_left := (l_six.item (f, 0) + l_k * l_six.item (f, 2) + l_k * l_six.item (f, 4)) / (1.0 + 2.0 * l_k)
					l_expected_right := (l_six.item (f, 1) + l_k * l_six.item (f, 2) + l_k * l_six.item (f, 5)) / (1.0 + 2.0 * l_k)
					l_difference := (l_song.source.item (f, 0) - l_expected_left).abs.max ((l_song.source.item (f, 1) - l_expected_right).abs)
					if l_difference > l_mix_worst then
						l_mix_worst := l_difference
					end
					f := f + 1
				end
			end
			report_mark ("1c six channels to stereo", l_ok and l_mix_worst <= 1.0e-6,
				"loaded " + l_song.is_loaded.out + ", channels " + l_song.channels.out + " (file had " + l_song.file_channels.out + "), frames " + l_song.frame_count.out + "; worst difference from the film-order mix-down " + l_mix_worst.out)
				-- missing file
			create l_song.make
			l_song.load (fixtures.path_of ("does_not_exist.wav"))
			report_mark ("1d missing file", l_song.has_error and not l_song.is_loaded and not l_song.last_error.is_empty,
				"has_error " + l_song.has_error.out + ", message: " + l_song.last_error.to_string_8)
				-- not audio
			l_path := fixtures.write_text ("not_audio.wav", "This is not audio at all, only words.")
			create l_song.make
			l_song.load (l_path)
			report_mark ("1e file that is not audio", l_song.has_error and not l_song.is_loaded and not l_song.last_error.is_empty,
				"has_error " + l_song.has_error.out + ", message: " + l_song.last_error.to_string_8)
				-- mp3
			l_path := mp3_fixture_path
			if l_path.is_empty then
				report_skip ("1f MP3", "simple_audio's fixture tone_440_2s.mp3 was not found from the working folder, SIMPLE_EIFFEL or the usual roots")
			else
				create l_song.make
				l_song.load (l_path)
				report_mark ("1f MP3 (simple_audio's tone_440_2s.mp3)", l_song.is_loaded and l_song.sample_rate = 44100 and (l_song.duration - 2.0).abs < 0.15,
					"loaded " + l_song.is_loaded.out + ", rate " + l_song.sample_rate.out + ", channels " + l_song.channels.out + ", frames " + l_song.frame_count.out + ", duration " + l_song.duration.out + " s (the fixture is 2 s)")
			end
		end

feature -- Pass mark 2: peaks

	test_peaks
			-- Waveform peaks equal a brute-force computation for 1, 7 and 1000 buckets.
		local
			l_buffer: AUDIO_FLOAT_BUFFER
			l_song: DRUMS_SONG
			l_peaks: MANAGED_POINTER
			l_buckets: ARRAY [INTEGER]
			i, b, n: INTEGER
			l_start, l_end, k: INTEGER_64
			l_low, l_high, l_value: REAL_32
			l_wrong: INTEGER
		do
			l_buffer := fixtures.groove (44100, 2, 88200)
			create l_song.make
			l_song.load (fixtures.write_float (l_buffer, "peaks.wav"))
			assert_true ("loaded", l_song.is_loaded)
			l_buckets := <<1, 7, 1000>>
			from i := 1 until i > l_buckets.count loop
				n := l_buckets [i]
				l_peaks := l_song.peaks (n)
				l_wrong := 0
				from b := 0 until b >= n loop
					l_start := (b.to_integer_64 * l_song.frame_count) // n
					l_end := ((b + 1).to_integer_64 * l_song.frame_count) // n
					l_low := l_song.source.mono.read_real_32 (l_start.to_integer_32 * 4)
					l_high := l_low
					from k := l_start + 1 until k >= l_end loop
						l_value := l_song.source.mono.read_real_32 (k.to_integer_32 * 4)
						if l_value < l_low then
							l_low := l_value
						end
						if l_value > l_high then
							l_high := l_value
						end
						k := k + 1
					end
					if l_peaks.read_real_32 (b * 8) /= l_low or l_peaks.read_real_32 (b * 8 + 4) /= l_high then
						l_wrong := l_wrong + 1
					end
					b := b + 1
				end
				report_mark ("2 peaks, " + n.out + " buckets", l_wrong = 0, "buckets that differ from the brute-force minimum and maximum: " + l_wrong.out + " of " + n.out + " (exact comparison)")
				i := i + 1
			end
		end

feature -- Pass mark 3: practice state

	test_practice_state
			-- Speed, ladder, loop and count-in settings, and the tapped tempo.
		local
			l_state: PRACTICE_STATE
			l_sequence: STRING
			i, l_steps: INTEGER
			l_ok: BOOLEAN
			l_jitter: ARRAY [INTEGER]
			l_bpm, l_worst, l_trial_worst, l_time, l_seed_real: REAL_64
			l_seed: NATURAL_64
			l_within, l_trial, k: INTEGER
		do
			create l_state.make (60.0)
				-- speed: clamps and steps
			l_state.set_speed_percent (25)
			l_state.slower
			l_ok := l_state.speed_percent = 25
			l_state.set_speed_percent (150)
			l_state.faster
			l_ok := l_ok and l_state.speed_percent = 150
			l_state.set_speed_percent (100)
			from l_steps := 0 until l_state.speed_percent <= 25 loop
				l_state.slower
				l_steps := l_steps + 1
			end
			l_ok := l_ok and l_steps = 15
			from l_steps := 0 until l_state.speed_percent >= 150 loop
				l_state.faster
				l_steps := l_steps + 1
			end
			l_ok := l_ok and l_steps = 25
			l_state.set_speed_percent (100)
			l_state.faster
			l_ok := l_ok and l_state.speed_percent = 105
			l_state.slower
			l_state.slower
			l_ok := l_ok and l_state.speed_percent = 95
			report_mark ("3a speed clamps and steps of 5", l_ok and not l_state.is_valid_speed (22) and not l_state.is_valid_speed (24) and not l_state.is_valid_speed (155) and l_state.is_valid_speed (25) and l_state.is_valid_speed (150),
				"25 slower stays 25, 150 faster stays 150, 100 down to 25 in 15 steps, 25 up to 150 in 25 steps, 100 faster 105, then two slower 95")
				-- ladder
			l_state.set_speed_percent (55)
			create l_sequence.make (30)
			from i := 1 until i > 7 loop
				l_state.climb_ladder
				l_sequence.append (l_state.speed_percent.out + " ")
				i := i + 1
			end
			l_state.set_speed_percent (25)
			l_ok := l_state.next_ladder_step = 50
			l_state.set_speed_percent (150)
			l_ok := l_ok and l_state.next_ladder_step = 150
			report_mark ("3b ladder from 55", l_sequence.same_string ("60 70 80 90 100 100 100 ") and l_ok,
				"from 55 seven climbs give: " + l_sequence + "(expected 60 70 80 90 100 100 100); from 25 the next rung is 50; at 150 it stays")
				-- loop
			l_state.clear_loop
			l_state.set_loop_a (10.0)
			l_state.set_loop_b (20.0)
			l_ok := l_state.has_loop and l_state.loop_a = 10.0 and l_state.loop_b = 20.0
			l_ok := l_ok and not l_state.is_valid_loop (10.0, 10.2) and not l_state.is_valid_loop (20.0, 10.0) and not l_state.is_valid_loop (50.0, 61.0) and not l_state.is_valid_loop (-1.0, 5.0) and l_state.is_valid_loop (0.0, 0.25) and l_state.is_valid_loop (59.0, 60.0)
			l_state.clear_loop
			l_ok := l_ok and not l_state.has_loop
			l_state.set_loop_b (30.0)
			l_state.set_loop_a (5.0)
			l_ok := l_ok and l_state.has_loop
			l_state.clear_loop
			l_state.set_loop_a (40.0)
			report_mark ("3c loop rules", l_ok and not l_state.has_loop and raises (agent l_state.set_loop_b (40.1)),
				"valid loops accepted and cleared; A or B alone is not a loop; is_valid_loop refuses less than 0.25 s, B before A, outside 0 .. 60 s; set_loop_b (40.1) after A at 40.0 breaks its contract: " + raises (agent l_state.set_loop_b (40.1)).out)
				-- count-in defaults
			create l_state.make (60.0)
			report_mark ("3d count-in defaults", l_state.count_in_beats = 4 and l_state.count_in_each_pass and l_state.count_in_tempo = 120.0,
				"beats " + l_state.count_in_beats.out + ", each pass " + l_state.count_in_each_pass.out + ", tempo with no taps " + l_state.count_in_tempo.out)
				-- tapped tempo: 8 taps at 100 BPM with a fixed jitter of plus or minus 10 ms
			l_jitter := <<7, -9, 4, -2, 10, -6, 1, -8>>
			create l_state.make (60.0)
			from i := 1 until i > 8 loop
				l_state.tap (1.0 + (i - 1) * 0.6 + l_jitter [i] / 1000.0)
				i := i + 1
			end
			l_bpm := l_state.tempo_bpm
			report_mark ("3e tapped tempo, 8 taps at 100 BPM, jitter +7 -9 +4 -2 +10 -6 +1 -8 ms", l_state.has_tempo and (l_bpm - 100.0).abs <= 0.5 and l_state.tap_count = 8,
				"tempo " + l_bpm.out + " BPM (limit 100 plus or minus 0.5); taps kept " + l_state.tap_count.out + " (least-squares line through all 8)")
				-- the same, over many random jitters (information, no mark)
			l_seed := 987654321
			from l_trial := 1 until l_trial > 1000 loop
				create l_state.make (60.0)
				from k := 1 until k > 8 loop
					l_seed := (l_seed * {NATURAL_64} 1103515245 + {NATURAL_64} 12345) \\ {NATURAL_64} 2147483648
					l_seed_real := l_seed.to_real_64 / 1073741824.0 - 1.0
					l_state.tap (1.0 + (k - 1) * 0.6 + l_seed_real * 0.010)
					k := k + 1
				end
				l_trial_worst := (l_state.tempo_bpm - 100.0).abs
				if l_trial_worst <= 0.5 then
					l_within := l_within + 1
				end
				if l_trial_worst > l_worst then
					l_worst := l_trial_worst
				end
				l_trial := l_trial + 1
			end
			report_mark ("3g random jitter, 1000 seeded trials of 8 taps at 100 BPM, uniform plus or minus 10 ms", l_within >= 990,
				l_within.out + " of 1000 within 0.5 BPM (at least 990 needed), worst error " + l_worst.out + " BPM (least-squares line through the last 8 taps)")
				-- a doubled tap: an extra tap 40 ms after the fifth beat
			create l_state.make (60.0)
			from i := 1 until i > 8 loop
				l_state.tap (1.0 + (i - 1) * 0.6)
				if i = 5 then
					l_state.tap (1.0 + (i - 1) * 0.6 + 0.04)
				end
				i := i + 1
			end
			l_bpm := l_state.tempo_bpm
			report_mark ("3h doubled tap", l_state.has_tempo and (l_bpm - 100.0).abs <= 1.0,
				"9 taps (8 beats at 100 BPM and an extra tap 40 ms after beat 5, kept " + l_state.tap_count.out + " taps, " + l_state.steady_run.count.out + " in the steady run): " + l_bpm.out + " BPM (limit 100 plus or minus 1)")
				-- a 3-second gap starts over
			create l_state.make (60.0)
			l_time := 1.0
			l_state.tap (l_time)
			l_state.tap (l_time + 0.6)
			l_state.tap (l_time + 1.2)
			l_ok := l_state.has_tempo
			l_state.tap (l_time + 4.2)
			l_ok := l_ok and not l_state.has_tempo and l_state.tap_count = 1 and l_state.count_in_tempo = 120.0
			l_state.tap (l_time + 4.8)
			l_state.tap (l_time + 5.4)
			l_ok := l_ok and l_state.has_tempo and (l_state.tempo_bpm - 100.0).abs <= 0.001
			report_mark ("3f a 3-second gap resets", l_ok, "after taps at 1.0, 1.6 and 2.2 s plus a tap at 5.2 s the taps start over (count " + l_state.tap_count.out + "); two more at 100 BPM give " + l_state.tempo_bpm.out)
		end

feature -- Pass mark 4: the worker (a-b: output and audible position)

	test_worker_output_and_position
			-- 4a: at 50 percent, 20 seconds of output equal STRETCH_PLAYER's own rendering bit for bit.
			-- 4b: the audible position equals the player's timeline position at the fake clock, at 50 checkpoints.
		local
			l_session: DRUMS_SESSION
			l_reference_song: DRUMS_SONG
			l_reference: DRUMS_STRETCHED_PLAYER
			l_reference_pcm, l_recorded: MANAGED_POINTER
			l_rendered, l_total, l_checkpoint: INTEGER
			k: INTEGER
			l_worst, l_difference, l_expected: REAL_64
			l_first_difference: INTEGER_64
			l_ok, l_loaded, l_finished: BOOLEAN
			l_path: STRING
			l_checkpoint_ok: BOOLEAN
			l_checkpoints: INTEGER
			l_waited: REAL_64
		do
			l_total := 882000
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 30), "worker30.wav")
			create l_reference_song.make
			l_reference_song.load (l_path)
			create l_reference.make (l_reference_song.source)
			l_reference.set_speed (0.5)
			create l_reference_pcm.make (l_total * 4)
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_speed (50)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_loaded := l_session.wait_for_song (1, 20.0)
			assert_true ("song loaded by the worker", l_loaded and l_session.client.is_loaded)
			l_ok := True
			l_checkpoint_ok := True
			from k := 1 until k > 50 loop
				l_checkpoint := k * 17000 + (k * 7919) \\ 997
				if not l_session.advance_to (l_checkpoint.to_integer_64, 2205, 4410) then
					l_ok := False
				end
				l_session.wait_for_played (l_checkpoint, 5.0).do_nothing
				render_into (l_reference, l_checkpoint - l_rendered, 2, l_reference_pcm, l_rendered)
				l_rendered := l_checkpoint
				l_expected := l_reference.timeline_position / 44100.0
				l_difference := (l_session.client.raw_position_seconds - l_expected).abs
				if k <= 3 or k = 50 then
				end
				if l_session.client.played_frames /= l_checkpoint then
					l_checkpoint_ok := False
				end
				if l_difference > l_worst then
					l_worst := l_difference
				end
				if l_difference > 0.001 then
					l_ok := False
				end
				l_checkpoints := l_checkpoints + 1
				k := k + 1
			end
			report_mark ("4b audible position (raw reading) at 50 checkpoints", l_ok and l_checkpoint_ok and l_checkpoints = 50,
				"checkpoints " + l_checkpoints.out + ", every status read at its own fake clock value: " + l_checkpoint_ok.out + ", worst distance to the player's timeline_position / rate " + (l_worst * 1000.0).out + " ms (limit 1 ms); last raw position " + l_session.client.raw_position_seconds.out + " s")
			if not l_session.advance_to (l_total.to_integer_64, 2205, 4410) then
				l_ok := False
			end
			render_into (l_reference, l_total - l_rendered, 2, l_reference_pcm, l_rendered)
			create l_recorded.make (l_total * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_total)
			l_first_difference := kernels.first_difference (l_recorded.item, l_reference_pcm.item, l_total.to_integer_64 * 2)
			report_mark ("4a 20 s at 50 percent bit-identical to STRETCH_PLAYER", l_first_difference = -1 and l_session.recorded_frames >= l_total,
				"frames compared " + l_total.out + " (" + (l_total * 2).out + " samples), first differing sample " + l_first_difference.out + " (-1 means none); frames recorded " + l_session.recorded_frames.out + ", underruns " + l_session.client.underrun_count.out)
			l_finished := l_session.finish
			l_waited := l_session.last_wait_seconds
			report_mark ("4f quit stops the worker (output run)", l_finished and l_session.client.has_stopped and not l_session.client.is_playing,
				"run returned " + l_finished.out + ", has_stopped " + l_session.client.has_stopped.out + ", is_playing " + l_session.client.is_playing.out)
		end

feature -- Pass mark 4c: count-in

	test_count_in
			-- A loop with a 4-beat count-in at 96 BPM and 75 percent, over 3 passes.
		local
			l_session: DRUMS_SESSION
			l_song: DRUMS_SONG
			l_reference: DRUMS_STRETCHED_PLAYER
			l_recorded, l_expected_count_in, l_pass_pcm, l_scratch: MANAGED_POINTER
			l_click: DRUMS_CLICK
			l_path: STRING
			l_interval, l_count_in_frames, l_pass_frames, l_cycle, l_recorded_frames, l_beat_fade: INTEGER
			l_cycles, l_pass, b, f: INTEGER
			l_a_frame, l_b_frame: INTEGER
			l_difference: INTEGER_64
			l_start: INTEGER_64
			l_ok, l_clicks_exact, l_silent_between, l_song_exact, l_tail_ok, l_shift_differs, l_finished: BOOLEAN
			l_first: INTEGER_64
			l_worst_click_offset: INTEGER_64
			l_tail_worst, l_value: INTEGER
			l_nonzero: INTEGER_64
			l_song_start_error: INTEGER
			l_diff_note: STRING
		do
			create l_diff_note.make_empty
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 30), "count30.wav")
			create l_song.make
			l_song.load (l_path)
			create l_click.make (44100, 2)
			l_interval := l_click.beat_interval (96.0, 0.75)
			l_count_in_frames := 4 * l_interval
			l_a_frame := 88200
			l_b_frame := 220500
			l_pass_frames := (((l_b_frame - l_a_frame) / 0.75) - 0.000001).ceiling
			l_cycle := l_count_in_frames + l_pass_frames
			l_cycles := 3
			l_beat_fade := 220
				-- the expected sound
			create l_expected_count_in.make (l_count_in_frames * 4)
			l_expected_count_in.item.memory_set (0, l_expected_count_in.count)
			create l_scratch.make (l_count_in_frames * 8)
			l_scratch.item.memory_set (0, l_scratch.count)
			from b := 0 until b >= 4 loop
				l_click.mix_into (l_scratch.item, l_count_in_frames, b * l_interval, b = 0)
				b := b + 1
			end
			kernels.float_to_pcm16 (l_scratch.item, l_count_in_frames.to_integer_64 * 2, l_expected_count_in.item)
			create l_reference.make (l_song.source)
			l_reference.set_speed (0.75)
			create l_pass_pcm.make (l_pass_frames * l_cycles * 4)
			from l_pass := 0 until l_pass >= l_cycles loop
				l_reference.seek (l_a_frame)
				render_into (l_reference, l_pass_frames, 2, l_pass_pcm, l_pass * l_pass_frames)
				l_pass := l_pass + 1
			end
				-- the worker
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_peak_buckets (200)
			l_session.client.set_speed (75)
			l_session.client.set_count_in (4, True, 96.0)
			l_session.client.set_loop (2.0, 5.0)
			l_session.client.seek (2.0)
			l_session.client.play
			l_ok := l_session.wait_for_song (1, 20.0)
			assert_true ("song loaded by the worker", l_ok)
			l_recorded_frames := l_cycle * l_cycles + 60000
			l_ok := l_session.advance_to (l_recorded_frames.to_integer_64, 2205, 4410)
			assert_true ("the worker kept writing for 3 passes", l_ok)
			create l_recorded.make (l_recorded_frames * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_recorded_frames)
			l_clicks_exact := True
			l_silent_between := True
			l_song_exact := True
			l_tail_ok := True
			l_shift_differs := True
			from l_pass := 0 until l_pass > l_cycles loop
				l_start := l_pass.to_integer_64 * l_cycle
					-- the count-in: clicks and silence, bit for bit
				if l_pass < l_cycles then
					l_difference := kernels.first_difference (l_recorded.item + (l_start * 4).to_integer_32, l_expected_count_in.item, l_count_in_frames.to_integer_64 * 2)
				else
					l_difference := kernels.first_difference (l_recorded.item + (l_start * 4).to_integer_32, l_expected_count_in.item, 60000 * 2)
				end
				if l_difference /= -1 then
					l_clicks_exact := False
					if l_diff_note.is_empty then
						l_diff_note := "pass " + l_pass.out + " first differing sample " + l_difference.out + " (frame " + (l_difference // 2).out + ") recorded " + l_recorded.read_integer_16 ((l_start * 4).to_integer_32 + l_difference.to_integer_32 * 2).out + " expected " + l_expected_count_in.read_integer_16 (l_difference.to_integer_32 * 2).out
					end
				end
					-- each click starts on its frame (first nonzero frame after the quiet before it)
				from b := 0 until b >= 4 or (l_pass = l_cycles and b >= 1) loop
					if b = 0 then
						l_first := kernels.first_nonzero_frame (l_recorded.item, l_start, l_start + l_interval, 2)
					else
						l_first := kernels.first_nonzero_frame (l_recorded.item, l_start + (b - 1) * l_interval + l_click.click_frames, l_start + (b + 1) * l_interval, 2)
					end
					l_diff_note.append (" [" + l_pass.out + "," + b.out + ":" + (l_first - (l_start + b * l_interval)).out + "]")
					if (l_first - (l_start + b * l_interval)).abs > l_worst_click_offset then
						l_worst_click_offset := (l_first - (l_start + b * l_interval)).abs
					end
					if b > 0 then
						l_nonzero := kernels.nonzero_count (l_recorded.item, l_start + (b - 1) * l_interval + l_click.click_frames, l_start + b * l_interval, 2)
						if l_nonzero /= 0 then
							l_silent_between := False
						end
					end
					b := b + 1
				end
				if l_pass < l_cycles then
						-- the song: bit-identical to the player's own pass, up to the 5 ms fade at its end
					l_difference := kernels.first_difference (l_recorded.item + ((l_start + l_count_in_frames) * 4).to_integer_32, l_pass_pcm.item + l_pass * l_pass_frames * 4, (l_pass_frames - l_beat_fade).to_integer_64 * 2)
					if l_difference /= -1 then
						l_song_exact := False
						l_song_start_error := l_song_start_error + 1
					end
						-- one frame earlier or later must not match
					if kernels.first_difference (l_recorded.item + ((l_start + l_count_in_frames + 1) * 4).to_integer_32, l_pass_pcm.item + l_pass * l_pass_frames * 4, 4000) = -1 or
						kernels.first_difference (l_recorded.item + ((l_start + l_count_in_frames - 1) * 4).to_integer_32, l_pass_pcm.item + l_pass * l_pass_frames * 4, 4000) = -1 then
						l_shift_differs := False
					end
						-- the fade at the end of the pass: within 2 steps of a single ramp on the reference
					from f := l_pass_frames - l_beat_fade until f >= l_pass_frames loop
						l_value := (l_recorded.read_integer_16 (((l_start + l_count_in_frames + f) * 2).to_integer_32 * 2) - ref_faded (l_pass_pcm, l_pass * l_pass_frames + f, f - (l_pass_frames - l_beat_fade), l_beat_fade)).abs
						if l_value > l_tail_worst then
							l_tail_worst := l_value
						end
						f := f + 1
					end
					if l_tail_worst > 2 then
						l_tail_ok := False
					end
				end
				l_pass := l_pass + 1
			end
			report_mark ("4c clicks on the beat", l_clicks_exact and l_worst_click_offset <= 1 and l_silent_between,
				"interval " + l_interval.out + " frames (60 / 96 / 0.75 s); count-in region bit-identical to the expected clicks in all " + (l_cycles + 1).out + " count-ins (3 passes plus the start of a fourth): " + l_clicks_exact.out + "; worst click start offset " + l_worst_click_offset.out + " frames (limit 1); samples between the clicks that are not zero: " + (not l_silent_between).out + "; " + l_diff_note)
			report_mark ("4c no song during the count-in, song starts one beat after the last click", l_song_exact and l_shift_differs,
				"song audio of each pass (" + (l_pass_frames - l_beat_fade).out + " frames) bit-identical to the player's own pass starting exactly " + l_interval.out + " frames after the last click (count-in " + l_count_in_frames.out + " frames): " + l_song_exact.out + "; shifted one frame either way it differs: " + l_shift_differs.out)
			report_mark ("4c repeats before each of 3 passes", l_clicks_exact and l_song_exact and l_tail_ok,
				"cycle " + l_cycle.out + " frames = count-in " + l_count_in_frames.out + " + pass " + l_pass_frames.out + "; 5 ms fade at the end of each pass within " + l_tail_worst.out + " of 32768 (limit 2) of the reference ramp")
			l_finished := l_session.finish
			report_mark ("4f quit stops the worker (count-in run)", l_finished and l_session.client.has_stopped, "run returned " + l_finished.out)
		end

feature -- Pass mark S2: the smoothed clock against bursts

	test_smoothed_clock_bursts
			-- A fake output clock that alternates, every 50 ms of a fake wall clock, between standing still and running at twice
			-- the true rate: the smoothed position stays within 30 ms of the true position after the first 500 ms.
		local
			l_session: DRUMS_SESSION
			l_path: STRING
			l_step, l_slice: INTEGER
			l_wall, l_error, l_worst, l_raw_worst, l_raw_error: REAL_64
			l_played: INTEGER_64
			l_serial: INTEGER
			l_ok, l_finished: BOOLEAN
			l_checked: INTEGER
		do
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 10), "burst10.wav")
			create l_session.make
			l_session.set_wall (0.0)
			l_session.client.load (l_path)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_ok := l_session.wait_for_song (1, 20.0)
			l_ok := l_ok and l_session.wait_for_written (4410, 5.0)
			from
				l_step := 1
			until
				l_step > 400 or not l_ok
			loop
				l_wall := l_step * 0.01
				l_slice := ((l_step - 1) // 5) \\ 2
				if l_slice = 1 then
					l_played := l_played + 882
				end
				l_session.set_clock (l_played)
				l_session.set_wall (l_wall)
				l_ok := l_session.wait_for_written (l_played + 4410, 5.0)
				l_session.client.refresh
				l_serial := l_session.client.status_serial
				l_ok := l_ok and l_session.wait_for_serial (l_serial + 2, 5.0)
				if l_wall > 0.5 then
					l_error := (l_session.client.position_seconds - l_wall).abs
					l_raw_error := (l_session.client.raw_position_seconds - l_wall).abs
					if l_error > l_worst then
						l_worst := l_error
					end
					if l_raw_error > l_raw_worst then
						l_raw_worst := l_raw_error
					end
					l_checked := l_checked + 1
				end
				l_step := l_step + 1
			end
			report_mark ("S2 smoothed clock against bursts", l_ok and l_worst <= 0.030 and l_checked > 300,
				"fake wall 4 s in steps of 10 ms, fake output clock alternating 50 ms still and 50 ms at twice the rate; " + l_checked.out + " readings after 500 ms; worst distance of the smoothed position to the true position " + (l_worst * 1000.0).out + " ms (limit 30 ms); the raw reading was off by up to " + (l_raw_worst * 1000.0).out + " ms")
			l_finished := l_session.finish
			report_mark ("4f quit stops the worker (burst run)", l_finished and l_session.client.has_stopped, "run returned " + l_finished.out)
		end

feature -- Pass mark 4d: pause and resume

	test_pause_resume
			-- Pause then resume: no jump larger than the song's own largest.
		local
			l_session: DRUMS_SESSION
			l_song: DRUMS_SONG
			l_reference: DRUMS_STRETCHED_PLAYER
			l_reference_pcm, l_recorded: MANAGED_POINTER
			l_path: STRING
			l_total, l_jump_stream, l_jump_song, l_recorded_frames, l_after_pause: INTEGER
			l_ok, l_finished: BOOLEAN
			l_gap_frames: INTEGER_64
		do
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 30), "pause30.wav")
			create l_song.make
			l_song.load (l_path)
			create l_reference.make (l_song.source)
			l_reference.set_speed (0.5)
			l_total := 441000
			create l_reference_pcm.make (l_total * 4)
			render_into (l_reference, l_total, 2, l_reference_pcm, 0)
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_speed (50)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_ok := l_session.wait_for_song (1, 20.0)
			assert_true ("song loaded by the worker", l_ok)
			l_ok := l_session.advance_to (132300, 2205, 4410)
			l_session.client.pause
			l_session.wait_for_idle.do_nothing
			l_after_pause := l_session.recorded_frames.to_integer_32
			l_session.set_clock (l_session.recorded_frames)
			l_session.wait_for_idle.do_nothing
			l_gap_frames := l_session.recorded_frames
			l_session.client.play
			l_session.wait_for_written (l_gap_frames + 4410, 5.0).do_nothing
			l_ok := l_ok and l_session.advance_to (l_session.recorded_frames + 88200, 2205, 4410)
			l_recorded_frames := l_session.recorded_frames.to_integer_32
			create l_recorded.make (l_recorded_frames * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_recorded_frames)
			l_jump_stream := kernels.largest_jump (l_recorded.item, l_recorded_frames, 2, 0).max (kernels.largest_jump (l_recorded.item, l_recorded_frames, 2, 1))
			l_jump_song := kernels.largest_jump (l_reference_pcm.item, l_total, 2, 0).max (kernels.largest_jump (l_reference_pcm.item, l_total, 2, 1))
			report_mark ("4d pause then resume, no jump", l_ok and l_jump_stream <= l_jump_song and l_after_pause < l_recorded_frames and l_after_pause - 132300 <= 5142,
				"paused after " + (l_after_pause - 132300).out + " more frames (at most 5142: the lead of 4410, a block of 512 and the fade of 220), then resumed; largest sample-to-sample jump in the output " + l_jump_stream.out + ", in the song itself " + l_jump_song.out + " (of 32768); frames recorded " + l_recorded_frames.out)
			l_finished := l_session.finish
			report_mark ("4f quit stops the worker (pause run)", l_finished and l_session.client.has_stopped, "run returned " + l_finished.out)
		end

feature -- Pass mark 4e: command latency

	test_command_latency
			-- Commands take effect within one block of 512 frames.
		local
			l_session: DRUMS_SESSION
			l_song: DRUMS_SONG
			l_reference: DRUMS_STRETCHED_PLAYER
			l_reference_pcm, l_recorded: MANAGED_POINTER
			l_path: STRING
			l_written_before: INTEGER_64
			l_pause_frames, l_speed_frames, l_seek_difference: INTEGER_64
			l_speed_delay: INTEGER
			l_audible_note: STRING
			l_ok, l_finished: BOOLEAN
			l_started, l_worst_ms, l_ms: REAL_64
			l_clock: INTEGER_64
			l_trial, l_block, l_recorded_count: INTEGER
		do
			l_block := 512
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 30), "latency30.wav")
			create l_song.make
			l_song.load (l_path)
			create l_reference.make (l_song.source)
			l_reference.set_speed (0.5)
			create l_reference_pcm.make (60000 * 4)
			render_into (l_reference, 60000, 2, l_reference_pcm, 0)
				-- pause
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_speed (50)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_ok := l_session.wait_for_song (1, 20.0)
			l_ok := l_ok and l_session.advance_to (44100, 2205, 4410)
			l_session.wait_for_idle.do_nothing
			l_written_before := l_session.recorded_frames
			l_session.client.pause
			l_session.set_clock (l_session.current_played + 512)
			l_session.wait_for_idle.do_nothing
			l_recorded_count := l_session.recorded_frames.to_integer_32
			create l_recorded.make (l_recorded_count * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_recorded_count)
			l_pause_frames := first_difference_frame (l_recorded, l_reference_pcm, l_recorded_count.min (60000)) - 1 - l_written_before
			l_finished := l_session.finish
				-- speed
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_speed (50)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_ok := l_ok and l_session.wait_for_song (1, 20.0)
			l_ok := l_ok and l_session.advance_to (44100, 2205, 4410)
			l_session.wait_for_idle.do_nothing
			l_written_before := l_session.recorded_frames
			l_session.client.set_speed (100)
			l_session.set_clock (l_session.current_played + 4410)
			l_session.wait_for_idle.do_nothing
			l_session.client.refresh
			l_speed_delay := l_session.client.speed_change_delay
			l_recorded_count := l_session.recorded_frames.to_integer_32
			create l_recorded.make (l_recorded_count * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_recorded_count)
			l_speed_frames := first_difference_frame (l_recorded, l_reference_pcm, l_recorded_count.min (60000)) - l_written_before
			l_finished := l_finished and l_session.finish
				-- seek
			create l_session.make
			l_session.client.load (l_path)
			l_session.client.set_speed (50)
			l_session.client.set_count_in (0, True, 0.0)
			l_session.client.play
			l_ok := l_ok and l_session.wait_for_song (1, 20.0)
			l_ok := l_ok and l_session.advance_to (44100, 2205, 4410)
			l_session.wait_for_idle.do_nothing
			l_clock := l_session.current_played
			l_written_before := l_session.client.written_frames
			l_session.client.seek (2.0)
			l_session.wait_for_idle.do_nothing
			create l_reference.make (l_song.source)
			l_reference.set_speed (0.5)
			create l_reference_pcm.make (l_written_before.to_integer_32 * 4)
			render_into (l_reference, l_written_before.to_integer_32, 2, l_reference_pcm, 0)
			l_reference.seek (88200)
			create l_reference_pcm.make (4000 * 4)
			render_into (l_reference, 4000, 2, l_reference_pcm, 0)
			create l_recorded.make (4000 * 4)
			l_session.copy_recorded (l_recorded.item, l_clock, 4000)
			l_seek_difference := first_difference_frame (l_recorded, l_reference_pcm, 4000)
				-- wall time from the command to the written effect, 30 commands
			from
				l_trial := 1
			until
				l_trial > 30
			loop
				l_session.wait_for_idle.do_nothing
				l_written_before := l_session.client.written_frames
				l_started := kernels.now_seconds
				if l_trial \\ 3 = 0 then
					l_session.client.set_speed (50 + (l_trial \\ 2) * 5)
				elseif l_trial \\ 3 = 1 then
					l_session.client.seek (1.0 + l_trial * 0.01)
				else
					l_session.client.set_loop (0.5, 1.0 + l_trial * 0.5)
				end
				l_session.set_clock (l_session.current_played + l_block)
				l_ok := l_ok and l_session.wait_for_written (l_written_before + l_block, 2.0)
				l_ms := (kernels.now_seconds - l_started) * 1000.0
				if l_ms > l_worst_ms then
					l_worst_ms := l_ms
				end
				l_trial := l_trial + 1
			end
			l_audible_note := "BEYOND"
			if l_speed_frames <= l_block then
				l_audible_note := "within"
			end
			l_finished := l_finished and l_session.finish
			report_mark ("4e commands take effect within one block", l_ok and l_pause_frames >= 0 and l_pause_frames <= l_block and l_speed_delay >= 0 and l_speed_delay <= l_block and l_speed_frames >= 0 and l_seek_difference = -1,
				"block " + l_block.out + " frames (" + (l_block * 1000.0 / 44100.0).out + " ms); pause: the fade-out begins " + l_pause_frames.out + " frames after the last frame written (the first sample that differs is one frame into the fade, which starts at full gain); set_speed 50 to 100: the player reports that the new speed takes effect " + l_speed_delay.out + " frames after the last frame written (its frame boundary; limit 512), and the written audio first departs from the old speed " + l_speed_frames.out + " frames after it (the 50 percent overlap-add carries old-speed audio past the boundary: this audible departure is " + l_audible_note + " one block); seek: the first 4000 frames written after the command equal the reference from the new position, first difference " + l_seek_difference.out + " (-1 means none; the new audio begins at the fake clock, nothing waits behind the lead)")
			report_mark ("4e worst response time", l_ok and l_worst_ms < 100.0,
				"worst time from a command to its effect written, over 30 commands (set_speed, seek, set_loop): " + l_worst_ms.out + " ms (a worker turn is about 5 ms, plus the render of a block)")
			report_mark ("4f quit stops the worker (latency runs)", l_finished, "all four runs returned: " + l_finished.out)
		end

feature -- Pass mark 5: the device

	test_device_silence
			-- Digital silence through the real worker and the default output device.
		local
			l_session: DRUMS_SESSION
			l_path: STRING
			l_start, l_now: REAL_64
			l_played_start, l_played_end: INTEGER_64
			l_delta, l_clock_start_delay: REAL_64
			l_loaded, l_finished: BOOLEAN
		do
			l_path := fixtures.write_float (fixtures.silence (44100, 2, 44100 * 16), "silence.wav")
			create l_session.make_device
			l_session.client.load (l_path)
			l_session.client.set_count_in (0, True, 0.0)
			l_loaded := l_session.wait_for_song (1, 20.0)
			if not l_loaded then
				report_mark ("5 device smoke test", False, "the worker published no song")
			elseif not l_session.client.is_loaded then
				report_mark ("5 device smoke test", False, "load failed: " + l_session.client.last_error.to_string_8)
			elseif l_session.client.last_error.to_string_8.has_substring ("output device") then
				report_skip ("5 device smoke test", "no output device could be opened here (" + l_session.client.last_error.to_string_8 + ")")
			else
				l_session.client.play
				from
					l_start := kernels.now_seconds
					l_session.client.refresh
				until
					l_session.client.is_playing or kernels.now_seconds - l_start > 5.0
				loop
					l_session.client.refresh
				end
				l_start := kernels.now_seconds
				l_played_start := l_session.client.played_frames
					-- the stream's clock may start some time after play (the platform opens it); the window starts when it runs
				from
				until
					l_session.client.played_frames > l_played_start or kernels.now_seconds - l_start > 3.0
				loop
					sleeper.sleep (5000000)
					l_session.client.refresh
				end
				l_clock_start_delay := kernels.now_seconds - l_start
				l_start := kernels.now_seconds
				l_played_start := l_session.client.played_frames
				from
					l_now := l_start
				until
					l_now - l_start >= 10.0
				loop
					sleeper.sleep (20000000)
					l_session.client.refresh
					l_now := kernels.now_seconds
				end
				l_played_end := l_session.client.played_frames
				l_delta := (l_played_end - l_played_start) / 44100.0
				report_mark ("5 device smoke test", l_delta >= 9.0 and l_delta <= 11.0 and l_session.client.underrun_count = 0,
					"default output opened at 44100 hertz; the stream clock began to move " + l_clock_start_delay.out + " s after the first status showing play; over " + (l_now - l_start).out + " s of wall time played_frames advanced " + (l_played_end - l_played_start).out + " frames = " + l_delta.out + " s (10.0 plus or minus 10 percent; window lengthened from 2 s to 10 s, Larry 2026-11-28); underrun_count " + l_session.client.underrun_count.out + "; frames written " + l_session.client.written_frames.out)
			end
			l_finished := l_session.finish
			report_mark ("5 device run stops cleanly", l_finished and l_session.client.has_stopped, "run returned " + l_finished.out + ", has_stopped " + l_session.client.has_stopped.out)
		end

feature -- Pass mark 6: speed

	test_speed
			-- Load of a 240-second song, and the cost of a 10-millisecond block.
		local
			l_path: STRING
			l_song: DRUMS_SONG
			l_start, l_load_seconds: REAL_64
			l_control: separate DRUMS_PLAYER_CONTROL
			l_probe: separate DRUMS_MEMORY_PROBE
			l_worker: DRUMS_TEST_WORKER
			l_times, l_mix_times: ARRAYED_LIST [REAL_64]
			l_click: DRUMS_CLICK
			l_block: MANAGED_POINTER
			l_value: REAL_64
			i: INTEGER
			l_median, l_mix_median: REAL_64
		do
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 240), "long240.wav")
			create l_song.make
			l_start := kernels.now_seconds
			l_song.load (l_path)
			l_load_seconds := kernels.now_seconds - l_start
			report_mark ("6a load (decode plus analyze) of 240 s stereo", l_song.is_loaded and l_load_seconds <= 3.0,
				"loaded " + l_song.is_loaded.out + ", frames " + l_song.frame_count.out + ", " + l_load_seconds.out + " s (limit 3 s)")
			l_song := Void_song
			create l_control.make
			create l_probe.make
			create l_worker.make
			wire (l_worker, l_control, l_probe)
			l_worker.load_now (l_path)
			assert_true ("worker loaded", l_worker.is_loaded)
			create l_times.make (300)
			from i := 1 until i > 300 loop
				l_value := l_worker.time_block (441)
				l_times.extend (l_value)
				i := i + 1
			end
			l_median := median (l_times)
			create l_click.make (44100, 2)
			create l_block.make (441 * 8)
			create l_mix_times.make (300)
			from i := 1 until i > 300 loop
				l_block.item.memory_set (0, l_block.count)
				l_start := kernels.now_seconds
				l_click.mix_into (l_block.item, 441, 100, i = 1)
				l_mix_times.extend (kernels.now_seconds - l_start)
				i := i + 1
			end
			l_mix_median := median (l_mix_times)
			report_mark ("6b render, mix and convert of 10 ms (441 frames)", l_median + l_mix_median <= 0.0002,
				"median render plus convert " + (l_median * 1000.0).out + " ms over 300 blocks at speed 100, median of a click mixed into a block " + (l_mix_median * 1000.0).out + " ms, together " + ((l_median + l_mix_median) * 1000.0).out + " ms (limit 0.2 ms); worst block " + (maximum (l_times) * 1000.0).out + " ms")
			measure_sampler (0.5)
			measure_sampler (1.5)
		end

	test_kit_download
			-- Mark 6d: the published kit downloads on first use, matches its SHA-256, unpacks into a home of its
			-- own (in the temporary folder, removed afterwards) and reads as a kit. Skipped when no server can be
			-- reached.
		local
			l_download: DRUM_KIT_DOWNLOAD
			l_kit: DRUM_KIT
			l_home: PATH
			l_folder: DIRECTORY
			l_start, l_seconds: REAL_64
		do
			check attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
				l_home := al_temp.extended ("simple_drums_tests").extended ("kit_download").extended ({DRUM_KIT_DOWNLOAD}.Folder_name)
			end
			create l_folder.make_with_path (l_home)
			if l_folder.exists then
				l_folder.recursive_delete
			end
			create l_download.make
			l_download.set_home (l_home)
			l_start := kernels.now_seconds
			l_download.fetch
			l_seconds := kernels.now_seconds - l_start
			if l_download.is_offline then
				report_skip ("6d kit download", "no network: " + l_download.last_error.to_string_8)
			else
				create l_kit.make_from_folder (l_home.name)
				report_mark ("6d kit downloaded on first use", not l_download.has_error and l_download.is_installed and not l_kit.has_error and l_download.installed_count = 252,
					"download " + l_download.seconds_downloading.out + " s, with the hash check and unpacking " + l_seconds.out + " s; "
					+ l_download.installed_count.out + " files; " + l_download.last_error.to_string_8 + l_kit.last_error.to_string_8)
			end
			if l_folder.exists then
				l_folder.recursive_delete
			end
		end

	test_model_download
			-- Mark 6e: the transcriber downloads from release models-1 in pieces, stops after three, picks up
			-- from its .part file and matches its SHA-256; a wrong hash keeps nothing; the server gives each
			-- model's size as the manifest has it (the two large ones are not downloaded here). Skipped when no
			-- server can be reached.
		local
			l_models: DRUM_MODELS
			l_download: DRUMS_FILE_DOWNLOAD
			l_folder: DIRECTORY
			l_target: PATH
			l_m: INTEGER
			l_first, l_part_bytes, l_second: INTEGER_64
			l_first_pieces, l_progress_calls: INTEGER
			l_sizes, l_hash_ok, l_damaged_ok: BOOLEAN
			l_sizes_text: STRING_8
			l_calls: CELL [INTEGER]
		do
			create l_calls.put (0)
			check attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
				create l_folder.make_with_path (al_temp.extended ("simple_drums_tests").extended ("model_download"))
			end
			if l_folder.exists then
				l_folder.recursive_delete
			end
			create l_models.make
			l_models.set_home (l_folder.path)
			l_target := l_models.path (l_models.Transcriber)
			create l_download.make
			l_download.set_piece_bytes (262_144)
			l_download.set_piece_limit (3)
			l_download.fetch ("The drum transcription model", l_models.url (l_models.Transcriber), l_models.size (l_models.Transcriber), l_models.sha256 (l_models.Transcriber), l_target)
			if l_download.is_offline then
				report_skip ("6e model download", "no network: " + l_download.last_error.to_string_8)
			else
				l_first := l_download.bytes_done
				l_first_pieces := l_download.pieces_fetched
				l_part_bytes := (create {RAW_FILE}.make_with_path (l_download.part_path (l_target))).count
				l_download.set_piece_limit (0)
				l_download.set_progress_action (agent (a_cell: CELL [INTEGER]; a_done, a_size: INTEGER_64) do a_cell.put (a_cell.item + 1) end (l_calls, ?, ?))
				l_download.fetch ("The drum transcription model", l_models.url (l_models.Transcriber), l_models.size (l_models.Transcriber), l_models.sha256 (l_models.Transcriber), l_target)
				l_second := l_download.pieces_fetched
				l_progress_calls := l_calls.item
				l_download.set_progress_action (Void)
				l_hash_ok := not l_download.has_error and l_download.was_resumed and l_models.is_installed (l_models.Transcriber)
					and not (create {RAW_FILE}.make_with_path (l_download.part_path (l_target))).exists
				l_target := l_folder.path.extended ("damaged.onnx")
				l_download.fetch ("The drum transcription model", l_models.url (l_models.Transcriber), l_models.size (l_models.Transcriber),
					"0000000000000000000000000000000000000000000000000000000000000000", l_target)
				l_damaged_ok := l_download.has_error and l_download.last_error.has_substring ("damaged")
					and not (create {RAW_FILE}.make_with_path (l_target)).exists and not (create {RAW_FILE}.make_with_path (l_download.part_path (l_target))).exists
				l_sizes := True
				l_sizes_text := ""
				from l_m := 1 until l_m > 3 loop
					l_sizes := l_sizes and l_download.remote_size (l_models.url (l_m)) = l_models.size (l_m)
					l_sizes_text := l_sizes_text + " " + l_download.remote_size (l_models.url (l_m)).out
					l_m := l_m + 1
				end
				report_mark ("6e model downloads in pieces and resumes", l_first = 786_432 and l_part_bytes = 786_432 and l_first_pieces = 3
					and l_second = 4 and l_progress_calls = 4 and l_hash_ok and l_damaged_ok and l_sizes,
					"first fetch " + l_first.out + " bytes in " + l_first_pieces.out + " pieces; resumed in " + l_second.out
					+ " pieces (" + l_progress_calls.out + " progress calls), " + l_download.seconds_downloading.out
					+ " s for the last; hash checked " + l_hash_ok.out + ", wrong hash refused " + l_damaged_ok.out
					+ "; sizes on the server" + l_sizes_text + "; " + l_download.last_error.to_string_8)
			end
			if l_folder.exists then
				l_folder.recursive_delete
			end
		end

	measure_sampler (a_speed: REAL_64)
			-- Mark 6c: the cost of 10 ms of a real drum part (groove_jazz_fusion_96, 4,000 frames into its busiest
			-- stretch) mixed live from the Big Rusty kit at `a_speed', under the same limit as 6b. Skipped when the
			-- built kit (test_media/kits_built/big_rusty, not in git) is not here.
		local
			l_folder: PATH
			l_kit: DRUM_KIT
			l_import: DRUM_MIDI_IMPORT
			l_sampler: DRUM_SAMPLER
			l_block: MANAGED_POINTER
			l_times: ARRAYED_LIST [REAL_64]
			l_start, l_load: REAL_64
			i, l_most: INTEGER
		do
			l_folder := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media").extended ("kits_built").extended ("big_rusty")
			if not (create {RAW_FILE}.make_with_path (l_folder.extended ("kit.txt"))).exists then
				report_skip ("6c sampler at " + a_speed.out, "the built Big Rusty kit is not in test_media/kits_built (tools/kit_builder makes it)")
			else
				l_start := kernels.now_seconds
				create l_kit.make_from_folder (l_folder.name)
				l_load := kernels.now_seconds - l_start
				create l_import.make
				l_import.import_file_guessing_map ((create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("testing").extended ("fixtures").extended ("groove_jazz_fusion_96.mid").name)
				if l_kit.has_error or l_import.last_score = Void then
					report_mark ("6c sampler at " + a_speed.out, False, "kit: " + l_kit.last_error.to_string_8 + "; part: " + l_import.last_error.to_string_8)
				elseif attached l_import.last_score as al_score then
					create l_sampler.make (l_kit, create {DRUM_PERFORMANCE}.make_from_score (al_score, l_folder.name), 3.0)
					l_sampler.set_speed (a_speed)
					l_sampler.seek (4000)
					create l_block.make (441 * 8)
					create l_times.make (300)
					from i := 1 until i > 300 loop
						l_start := kernels.now_seconds
						l_sampler.render (l_block.item, 441)
						kernels.float_to_pcm16 (l_block.item, 882, l_block.item)
						l_times.extend (kernels.now_seconds - l_start)
						l_most := l_most.max (l_sampler.sounding_count)
						i := i + 1
					end
					report_mark ("6c drum part mixed live from the kit, 10 ms at speed " + a_speed.out, median (l_times) <= 0.0002,
						"median render plus convert " + (median (l_times) * 1000.0).out + " ms over 300 blocks of 441 frames (limit 0.2 ms, as 6b); worst block "
						+ (maximum (l_times) * 1000.0).out + " ms; up to " + l_most.out + " samples sounding at once; " + l_sampler.played.out + " hits started; kit read in " + l_load.out + " s")
				end
			end
		end

feature -- Pass mark 7: drum stems

	test_stems
			-- Marks 7a and 7b (step 3b): the drum separation model is fetched into the data folder if it is
			-- not there yet (timed: the first real download), and the graphics card plug-in too where it is
			-- wanted. 7a: the drums of MusicDelta Rock match infer.py's reference stem (largest difference at
			-- most 1 percent of the reference's peak, or at least 40 decibels), on the processor and on the card.
			-- 7b: a 4-minute song (three MDB songs joined, spike S2) separates within 30 seconds on the card and
			-- within its own length on the processor, and matches its reference the same way. Skipped without
			-- the network or without the songs in test_media/stems (not in git).
		local
			l_models: DRUM_MODELS
			l_plugin: DRUMS_GPU_PLUGIN
			l_media: PATH
			l_mix, l_reference, l_long, l_long_reference: DRUMS_STEREO_AUDIO
			l_ready: BOOLEAN
			l_notes: STRING_8
		do
			create l_models.make
			create l_plugin.make
			l_notes := ""
			l_ready := True
			if not l_models.is_installed (l_models.Separator) then
				l_models.fetch (l_models.Separator)
				if l_models.is_offline then
					report_skip ("7 drum stems", "the separation model is not installed and there is no network: " + l_models.last_error.to_string_8)
					l_ready := False
				elseif l_models.has_error then
					report_mark ("7 separation model downloaded", False, l_models.last_error.to_string_8)
					l_ready := False
				else
					l_notes.append ("first download of the separation model (" + l_models.megabytes (l_models.Separator).out + " MB) " + l_models.seconds_downloading.out + " s; ")
				end
			end
			if l_ready and l_plugin.is_wanted and not l_plugin.is_installed then
				l_plugin.fetch
				if l_plugin.has_error then
					l_notes.append ("plug-in download failed: " + l_plugin.last_error.to_string_8 + "; ")
				else
					l_notes.append ("first download of the plug-in (" + l_plugin.Megabytes.out + " MB) " + l_plugin.seconds_downloading.out + " s; ")
				end
			end
			if not l_notes.is_empty then
				print ("  7 downloads: " + l_notes + "%N")
			end
			l_media := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media")
			if l_ready then
				create l_mix.make (0, 44_100)
				l_mix.read (l_media.extended ("mdb_drums").extended ("audio").extended ("full_mix").extended ("MusicDelta_Rock_MIX.wav"), 44_100)
				create l_reference.make (0, 44_100)
				l_reference.read (l_media.extended ("stems").extended ("MusicDelta_Rock_reference_drumstem.wav"), 44_100)
				create l_long.make (0, 44_100)
				l_long.read (l_media.extended ("stems").extended ("long_4min.wav"), 44_100)
				create l_long_reference.make (0, 44_100)
				l_long_reference.read (l_media.extended ("stems").extended ("long_4min_reference_drumstem.wav"), 44_100)
				if l_mix.has_error or l_reference.has_error or l_long.has_error or l_long_reference.has_error then
					report_skip ("7 drum stems", "the songs are not in test_media (mdb_drums/audio/full_mix/MusicDelta_Rock_MIX.wav and stems/; not in git)")
				else
					measure_stems ("processor", l_models.path (l_models.Separator), Void, Void, l_mix, l_reference, l_long, l_long_reference, 4.0 * 60.0)
					if l_plugin.is_wanted then
						if l_plugin.is_installed then
							measure_stems ("graphics card", l_models.path (l_models.Separator), l_plugin.home, l_plugin.cache, l_mix, l_reference, l_long, l_long_reference, 30.0)
						else
							report_mark ("7 graphics card plug-in installed", False, l_plugin.last_error.to_string_8)
						end
					else
						report_skip ("7 drum stems on the graphics card", "no NVIDIA driver here (Windows only so far)")
					end
				end
			end
		end

	measure_stems (a_where: STRING_8; a_model: PATH; a_plugin, a_cache: detachable PATH; a_mix, a_reference, a_long, a_long_reference: DRUMS_STEREO_AUDIO; a_limit: REAL_64)
			-- Marks 7a and 7b on `a_where'.
		local
			l_separator: DRUMS_STEM_SEPARATOR
			l_difference: TUPLE [percent_of_peak, decibels: REAL_64]
			l_progress: CELL [INTEGER]
		do
			create l_separator.make
			create l_progress.put (0)
			l_separator.open (a_model, a_plugin, a_cache)
			if l_separator.has_error or (attached a_plugin and not l_separator.is_on_gpu) then
				report_mark ("7 separator opens on the " + a_where, False, l_separator.last_error.to_string_8 + l_separator.gpu_error.to_string_8)
			else
				print ("  7 " + a_where + ": session " + l_separator.provider_name + " built in " + l_separator.load_seconds.out + " s%N")
				l_separator.extract_drums (a_mix, agent (a_cell: CELL [INTEGER]; a_done, a_all: INTEGER) do a_cell.put (a_done) end (l_progress, ?, ?))
				if attached l_separator.last_stem as al_stem and then al_stem.frames = a_reference.frames then
					l_difference := al_stem.difference (a_reference)
					report_mark ("7a drum stem matches the reference (" + a_where + ")", l_difference.percent_of_peak <= 1.0 or l_difference.decibels >= 40.0,
						"MusicDelta Rock " + al_stem.frames.out + " frames: largest difference " + l_difference.percent_of_peak.out + " percent of peak, "
						+ l_difference.decibels.out + " dB; " + l_separator.last_segments.out + " segments (progress told " + l_progress.item.out + "), "
						+ l_separator.last_seconds.out + " s")
				else
					report_mark ("7a drum stem matches the reference (" + a_where + ")", False, "no stem of the right length: " + l_separator.last_error.to_string_8)
				end
				l_separator.extract_drums (a_long, Void)
				if attached l_separator.last_stem as al_stem and then al_stem.frames = a_long_reference.frames then
					l_difference := al_stem.difference (a_long_reference)
					report_mark ("7b 4-minute song separated (" + a_where + ")", l_separator.last_seconds <= a_limit and (l_difference.percent_of_peak <= 1.0 or l_difference.decibels >= 40.0),
						a_long.duration.out + " s song in " + l_separator.last_seconds.out + " s (limit " + a_limit.out + " s), " + l_separator.last_segments.out
						+ " segments; largest difference " + l_difference.percent_of_peak.out + " percent of peak, " + l_difference.decibels.out + " dB")
				else
					report_mark ("7b 4-minute song separated (" + a_where + ")", False, "no stem of the right length: " + l_separator.last_error.to_string_8)
				end
				l_separator.close
			end
		end

	test_analyzer
			-- Mark 7c (step 3b): the analyzer on its own processor, asked through its control the way the window
			-- asks, writes the drums of MusicDelta Rock to a stem file matching infer.py's reference, telling notes
			-- as it goes, on the graphics card wherever the plug-in is installed; asked again, it answers from the stem already written at once. Skipped without the song.
		local
			l_control: separate DRUMS_ANALYSIS_CONTROL
			l_analyzer: separate DRUMS_ANALYZER
			l_client: DRUMS_ANALYSIS_CLIENT
			l_media, l_folder, l_song: PATH
			l_clock: DRUMS_KERNELS
			l_started, l_first, l_second: REAL_64
			l_stem, l_reference: DRUMS_STEREO_AUDIO
			l_notes: INTEGER
			l_first_ok, l_second_ok, l_on_gpu, l_has_model, l_first_hits_ok: BOOLEAN
			l_first_hits: INTEGER
			l_kick_f, l_third, l_apart: REAL_64
			l_later_control: separate DRUMS_ANALYSIS_CONTROL
			l_later_analyzer: separate DRUMS_ANALYZER
			l_later: DRUMS_ANALYSIS_CLIENT
			l_same: BOOLEAN
			l_detail: STRING_8
			l_difference: TUPLE [percent_of_peak, decibels: REAL_64]
			l_plugin: DRUMS_GPU_PLUGIN
		do
			create l_plugin.make
			l_media := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media")
			l_song := l_media.extended ("mdb_drums").extended ("audio").extended ("full_mix").extended ("MusicDelta_Rock_MIX.wav")
			create l_reference.make (0, 44_100)
			l_reference.read (l_media.extended ("stems").extended ("MusicDelta_Rock_reference_drumstem.wav"), 44_100)
			if not (create {RAW_FILE}.make_with_path (l_song)).exists or l_reference.has_error then
				report_skip ("7c analyzer on its own processor", "MusicDelta Rock or its reference stem is not in test_media (not in git)")
			else
				check attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
					l_folder := al_temp.extended ("simple_drums_tests").extended ("stems")
				end
				if (create {DIRECTORY}.make_with_path (l_folder)).exists then
					(create {DIRECTORY}.make_with_path (l_folder)).recursive_delete
				end
				create l_clock
				create l_control.make
				create l_analyzer.make_with_stems_folder (l_folder.name)
				create l_client.make (l_control)
				l_has_model := (create {RAW_FILE}.make_with_path (test_transcriber_model)).exists
				if l_has_model then
					give_transcription_model (l_analyzer, test_transcriber_model.name)
				end
				launch_analyzer (l_analyzer, l_control)
				l_started := l_clock.now_seconds
				l_client.analyze (l_song.name)
				from l_client.refresh until l_client.is_current or l_clock.now_seconds - l_started > 300.0 loop
					if not l_client.status_note.is_empty then
						l_notes := l_notes + 1
					end
					(create {EXECUTION_ENVIRONMENT}).sleep (20_000_000)
					l_client.refresh
				end
				l_first := l_clock.now_seconds - l_started
				l_on_gpu := l_client.is_on_gpu
				l_detail := "first answer in " + l_first.out + " s (separation " + l_client.seconds.out + " s, card " + l_on_gpu.out + ", " + l_notes.out + " looks saw a note)"
				if l_client.is_current and l_client.last_error.is_empty and not l_client.stem_path.is_empty then
					create l_stem.make (0, 44_100)
					l_stem.read (create {PATH}.make_from_string (l_client.stem_path), 44_100)
					if not l_stem.has_error and l_stem.frames = l_reference.frames then
						l_difference := l_stem.difference (l_reference)
						l_first_hits := l_client.hits.count
					l_first_hits_ok := l_client.has_current_hits
					l_first_ok := l_notes > 0 and (l_difference.percent_of_peak <= 1.0 or l_difference.decibels >= 40.0)
							and l_on_gpu = (l_plugin.is_wanted and l_plugin.is_installed)
						l_detail.append ("; stem " + l_difference.decibels.out + " dB from the reference")
					else
						l_detail.append ("; the stem file did not read back: " + l_stem.last_error.to_string_8)
					end
					l_started := l_clock.now_seconds
					l_client.analyze (l_song.name)
					from l_client.refresh until l_client.is_current or l_clock.now_seconds - l_started > 60.0 loop
						(create {EXECUTION_ENVIRONMENT}).sleep (5_000_000)
						l_client.refresh
					end
					l_second := l_clock.now_seconds - l_started
					l_second_ok := l_client.is_current and l_client.seconds = 0.0 and l_second < 2.0
					l_detail.append ("; asked again, answered from the stem file in " + l_second.out + " s")
				else
					l_detail.append ("; " + l_client.last_error.to_string_8)
				end
				l_client.quit
				wait_for_analyzer (l_analyzer)
					-- mark 12 (step 3g): another analyzer, as in a later run of the app, finds the song's stem, beats and hits kept
				create l_later_control.make
				create l_later_analyzer.make_with_stems_folder (l_folder.name)
				create l_later.make (l_later_control)
				if l_has_model then
					give_transcription_model (l_later_analyzer, test_transcriber_model.name)
				end
				launch_analyzer (l_later_analyzer, l_later_control)
				l_started := l_clock.now_seconds
				l_later.analyze (l_song.name)
				from l_later.refresh until l_later.is_current or l_clock.now_seconds - l_started > 60.0 loop
					(create {EXECUTION_ENVIRONMENT}).sleep (5_000_000)
					l_later.refresh
				end
				l_third := l_clock.now_seconds - l_started
				l_later.quit
				wait_for_analyzer (l_later_analyzer)
				l_same := l_later.beats.count = l_client.beats.count and l_later.downbeats.count = l_client.downbeats.count and l_later.hits.count = l_client.hits.count
				if l_same then
					across 1 |..| l_later.beats.count as ic loop
						l_apart := l_apart.max ((l_later.beats [ic] - l_client.beats [ic]).abs)
					end
					across 1 |..| l_later.hits.count as ic loop
						l_apart := l_apart.max ((l_later.hits.seconds [ic] - l_client.hits.seconds [ic]).abs)
						l_same := l_same and l_later.hits.voices [ic] = l_client.hits.voices [ic] and l_later.hits.velocities [ic] = l_client.hits.velocities [ic]
					end
					l_same := l_same and l_apart <= 1.0e-9
				end
				report_mark ("12 a song opens from what was kept", l_later.is_current and l_later.last_error.is_empty and l_later.seconds = 0.0 and l_later.has_current_beats
					and (l_has_model implies l_later.has_current_hits and l_later.hits.count > 0) and l_same and l_third <= 1.0 and not l_later.are_beats_on_gpu,
					"a new analyzer answered in " + l_third.out + " s (limit 1 s; the first look took " + l_first.out + " s): " + l_later.beats.count.out + " beats, "
					+ l_later.downbeats.count.out + " downbeats and " + l_later.hits.count.out + " hits, the same drums and strengths as found the first time and the times within a billionth of a second " + l_same.out + " (times at most " + l_apart.out + " s apart); no model opened")
				report_mark ("7c analyzer on its own processor", l_first_ok and l_second_ok, l_detail)
				report_mark ("9c the analyzer's beats come with each request", l_client.has_current_beats and l_client.beat_error.is_empty
					and l_client.are_beats_on_gpu = (l_plugin.is_wanted and l_plugin.is_installed)
					and (l_client.beats.count - 24).abs <= 2 and (l_client.downbeats.count - 6).abs <= 1,
					"request " + l_client.request_serial.out + ": " + l_client.beats.count.out + " beats and " + l_client.downbeats.count.out
					+ " downbeats (the annotations have 24 and 6), card " + l_client.are_beats_on_gpu.out + "; " + l_client.beat_error.to_string_8)
				if l_has_model then
					l_kick_f := f_measure (mdb_class_hits ({STRING_32} "MusicDelta_Rock_MIX", "KD"), l_client.hits.seconds_of_voice ({DRUM_VOICE}.Kick), 0.050)
					report_mark ("11d the analyzer's hits come with each request", l_first_hits_ok and l_client.has_current_hits and l_client.hit_error.is_empty
						and not l_client.is_license_needed and l_client.hits.count = l_first_hits and l_first_hits > 0 and l_kick_f >= 0.94,
						"request 1: " + l_first_hits.out + " hits; request " + l_client.request_serial.out + " (the same song again): " + l_client.hits.count.out + " hits, "
						+ l_client.hits.count_of_voice ({DRUM_VOICE}.Kick).out + " kick, " + l_client.hits.count_of_voice ({DRUM_VOICE}.Snare).out + " snare, "
						+ l_client.hits.count_of_voice ({DRUM_VOICE}.Hi_hat_closed).out + " hi-hat; kick F at 50 ms " + rounded_text (l_kick_f) + " (11a: 0.957; limit 0.94); "
						+ l_client.hit_error.to_string_8)
				else
					report_skip ("11d the analyzer's hits", "the transcription model is not in test_media/models (test_transcription fetches it)")
				end
				if (create {DIRECTORY}.make_with_path (l_folder)).exists then
					(create {DIRECTORY}.make_with_path (l_folder)).recursive_delete
				end
			end
		end

	give_transcription_model (a_analyzer: separate DRUMS_ANALYZER; a_path: READABLE_STRING_GENERAL)
			-- Have `a_analyzer' use the transcription model at `a_path'.
		require
			named: not a_path.is_empty
		do
			a_analyzer.set_transcription_model (a_path)
		end

	launch_analyzer (a_analyzer: separate DRUMS_ANALYZER; a_control: separate DRUMS_ANALYSIS_CONTROL)
			-- Start `a_analyzer' on its own processor.
		do
			a_analyzer.attach_control (a_control)
			a_analyzer.run
		end

	wait_for_analyzer (a_analyzer: separate DRUMS_ANALYZER)
			-- Wait until `a_analyzer''s run has returned (the query waits for the processor).
		do
			check returned: a_analyzer.has_finished end
		end

feature -- Clock study (run with the argument `clock'; evidence, no marks)

	study_clock
			-- Play 30 seconds of digital silence through the real worker and print the output's played_frames against wall time.
		local
			l_session: DRUMS_SESSION
			l_path: STRING
			l_walls: ARRAYED_LIST [REAL_64]
			l_played: ARRAYED_LIST [INTEGER_64]
			l_origin, l_wall, l_next_print, l_longest_flat, l_flat_start, l_window_start_wall: REAL_64
			l_first_played, l_last_played, l_largest_step, l_step: INTEGER_64
			l_largest_step_wall: REAL_64
			l_smooth, l_raw: ARRAYED_LIST [REAL_64]
			l_windows_ok, l_steps_ok, l_forward_ok, l_close_ok: BOOLEAN
			l_worst_gap, l_worst_window, l_worst_step_ratio, l_ratio, l_sm_start, l_sm_end, l_raw_advance: REAL_64
			l_last_print_wall, l_last_print_sm, l_status_origin, l_worst_age: REAL_64
			l_window, i, l_start_index: INTEGER
			l_rate: INTEGER
			l_end_wall: REAL_64
		do
			l_rate := 44100
			l_path := fixtures.write_float (fixtures.silence (l_rate, 2, l_rate * 36), "clock36.wav")
			create l_session.make_device
			l_session.client.load (l_path)
			l_session.client.set_count_in (0, True, 0.0)
			if not l_session.wait_for_song (1, 20.0) or not l_session.client.is_loaded then
				print ("clock study: the song did not load: " + l_session.client.last_error.to_string_8 + "%N")
			else
				l_session.client.play
				l_origin := kernels.now_seconds
				l_first_played := l_session.client.played_frames
				from
					l_session.client.refresh
				until
					(l_session.client.is_playing and l_session.client.played_frames > 0) or kernels.now_seconds - l_origin > 5.0
				loop
					sleeper.sleep (2000000)
					l_session.client.refresh
				end
				print ("CLOCK STUDY, 30 s of digital silence through the real worker, rate " + l_rate.out + " hertz, stereo, 16 bit%N")
				print ("play to first clock movement: " + (kernels.now_seconds - l_origin).out + " s%N")
				print ("wall_s  played_frames  played_s  raw_position_s  smoothed_position_s  written  available  underruns%N")
				l_origin := kernels.now_seconds
				l_session.client.refresh
				l_status_origin := l_session.client.status_wall
				l_first_played := l_session.client.played_frames
				create l_walls.make (4000)
				create l_played.make (4000)
				create l_smooth.make (4000)
				create l_raw.make (4000)
				l_forward_ok := True
				l_next_print := 0.0
				l_wall := 0.0
				from
				until
					l_wall >= 30.0
				loop
					l_session.client.refresh
					l_wall := l_session.client.status_wall - l_status_origin
					if kernels.now_seconds - l_origin - l_wall > l_worst_age then
						l_worst_age := kernels.now_seconds - l_origin - l_wall
					end
					l_walls.extend (l_wall)
					l_played.extend (l_session.client.played_frames - l_first_played)
					l_smooth.extend (l_session.client.position_seconds)
					l_raw.extend (l_session.client.raw_position_seconds)
					if l_smooth.count > 1 and then l_smooth.last < l_smooth.i_th (l_smooth.count - 1) then
						l_forward_ok := False
					end
					if (l_smooth.last - l_raw.last).abs > l_worst_gap then
						l_worst_gap := (l_smooth.last - l_raw.last).abs
					end
					if l_wall >= l_next_print then
						if l_next_print > 0.0 and l_wall - l_last_print_wall > 0.0 then
							l_ratio := (l_session.client.position_seconds - l_last_print_sm) / (l_wall - l_last_print_wall)
							if l_ratio > l_worst_step_ratio then
								l_worst_step_ratio := l_ratio
							end
						end
						l_last_print_wall := l_wall
						l_last_print_sm := l_session.client.position_seconds
						print (l_wall.out + "  " + (l_session.client.played_frames - l_first_played).out + "  " + ((l_session.client.played_frames - l_first_played) / l_rate).out + "  " + l_session.client.raw_position_seconds.out + "  " + l_session.client.position_seconds.out + "  " + l_session.client.written_frames.out + "  " + l_session.client.available_frames.out + "  " + l_session.client.underrun_count.out + "%N")
						l_next_print := l_next_print + 0.25
					end
					sleeper.sleep (10000000)
				end
				l_last_played := l_played.last
				l_end_wall := l_walls.last
					-- windows of 5 seconds
				print ("%Nper 5-second window of wall time (played seconds / wall seconds):%N")
				from l_window := 0 until l_window >= 6 loop
					l_start_index := 1
					from i := 1 until i > l_walls.count or l_walls.i_th (i) >= l_window * 5.0 loop
						l_start_index := i
						i := i + 1
					end
					l_window_start_wall := l_walls.i_th (l_start_index)
					from i := l_start_index until i >= l_walls.count or l_walls.i_th (i) >= (l_window + 1) * 5.0 loop
						i := i + 1
					end
					l_sm_start := l_smooth.i_th (l_start_index)
					l_sm_end := l_smooth.i_th (i)
					l_raw_advance := l_raw.i_th (i) - l_raw.i_th (l_start_index)
					if ((l_sm_end - l_sm_start) / l_raw_advance - 1.0).abs > l_worst_window then
						l_worst_window := ((l_sm_end - l_sm_start) / l_raw_advance - 1.0).abs
					end
					print ("  window " + (l_window + 1).out + " smoothed advance " + (l_sm_end - l_sm_start).out + " s, raw advance " + l_raw_advance.out + " s;" + " (" + (l_window * 5).out + " to " + ((l_window + 1) * 5).out + " s): played " + ((l_played.i_th (i) - l_played.i_th (l_start_index)) / l_rate).out + " s in " + (l_walls.i_th (i) - l_window_start_wall).out + " s wall%N")
					l_window := l_window + 1
				end
					-- steps and flat stretches
				l_flat_start := l_walls.first
				from i := 2 until i > l_walls.count loop
					l_step := l_played.i_th (i) - l_played.i_th (i - 1)
					if l_step > l_largest_step then
						l_largest_step := l_step
						l_largest_step_wall := l_walls.i_th (i) - l_walls.i_th (i - 1)
					end
					if l_step /= 0 then
						if l_walls.i_th (i) - l_flat_start > l_longest_flat then
							l_longest_flat := l_walls.i_th (i) - l_flat_start
						end
						l_flat_start := l_walls.i_th (i)
					end
					i := i + 1
				end
				if l_walls.last - l_flat_start > l_longest_flat then
					l_longest_flat := l_walls.last - l_flat_start
				end
				l_session.client.refresh
				print ("%NSUMMARY over the whole run: played " + (l_last_played / l_rate).out + " s in " + l_end_wall.out + " s wall (" + (l_last_played / l_rate / l_end_wall * 100.0).out + " percent); frames written " + l_session.client.written_frames.out + "; underruns " + l_session.client.underrun_count.out + "; available_frames now " + l_session.client.available_frames.out + "%N")
				print ("largest step between two polls: " + l_largest_step.out + " frames (" + (l_largest_step / l_rate * 1000.0).out + " ms of audio) over " + (l_largest_step_wall * 1000.0).out + " ms of wall time%N")
				print ("longest flat stretch (played_frames unchanged): " + (l_longest_flat * 1000.0).out + " ms%N")
				print ("polls " + l_walls.count.out + "; readings are paired with the worker's own wall time; the oldest reading was " + (l_worst_age * 1000.0).out + " ms old when polled%N")
				l_windows_ok := l_worst_window <= 0.005
				l_steps_ok := l_worst_step_ratio <= 1.5
				l_close_ok := l_worst_gap <= 0.150
				print ("%NS1 smoothed clock: every 5-second window of smoothed advance within 0.5 percent of the raw device advance over the same window: " + verdict (l_windows_ok) + " (worst " + (l_worst_window * 100.0).out + " percent)%N")
				print ("S1 smoothed clock: no step between 250 ms polls above 1.5 times the expected step: " + verdict (l_steps_ok) + " (worst " + l_worst_step_ratio.out + " times)%N")
				print ("S1 smoothed clock never moves backward: " + verdict (l_forward_ok) + "%N")
				print ("S1 smoothed minus raw at most 150 ms: " + verdict (l_close_ok) + " (worst " + (l_worst_gap * 1000.0).out + " ms)%N")
			end
			if l_session.finish then
				print ("worker stopped cleanly%N")
			end
		end

feature -- Pass mark 9: beats and bars

	test_beat_peaks
			-- The minimal post-processing as spike S4 ported it: peaks above 0 and highest within 3 frames, a
			-- plateau merged to its middle, 50 frames a second, downbeats snapped to beats and repeats dropped.
		local
			l_logits: MANAGED_POINTER
			l_peaks: DRUMS_BEAT_PEAKS
			l_frames, l_seconds, l_beats, l_downbeats, l_snapped: ARRAYED_LIST [REAL_64]
			i: INTEGER
		do
			create l_logits.make (20 * 4)
			from i := 0 until i >= 20 loop
				l_logits.put_real_32 (-2.0, i * 4)
				i := i + 1
			end
			l_logits.put_real_32 (1.0, 4 * 4)
			l_logits.put_real_32 (2.0, 5 * 4)
			l_logits.put_real_32 (1.0, 6 * 4)
			l_logits.put_real_32 (3.0, 10 * 4)
			l_logits.put_real_32 (3.0, 11 * 4)
			l_logits.put_real_32 (-1.0, 15 * 4)
			l_logits.put_real_32 (0.5, 17 * 4)
			l_logits.put_real_32 (0.8, 19 * 4)
			create l_peaks
			l_frames := l_peaks.peak_frames (l_logits, 20)
			assert_integers_equal ("three peaks", 3, l_frames.count)
			assert_true ("peak at 5", l_frames [1] = 5.0)
			assert_true ("plateau 10 and 11 merged to 10.5", l_frames [2] = 10.5)
			assert_true ("19 beats 17 (within 3 frames)", l_frames [3] = 19.0)
			l_seconds := l_peaks.to_seconds (l_frames)
			assert_true ("frames to seconds", (l_seconds [1] - 0.1).abs < 1.0e-12 and (l_seconds [2] - 0.21).abs < 1.0e-12)
			create l_beats.make (5)
			l_beats.extend (0.5)
			l_beats.extend (1.0)
			l_beats.extend (1.5)
			l_beats.extend (2.0)
			l_beats.extend (2.5)
			create l_downbeats.make (4)
			l_downbeats.extend (0.52)
			l_downbeats.extend (1.49)
			l_downbeats.extend (1.51)
			l_downbeats.extend (2.6)
			l_snapped := l_peaks.snapped_downbeats (l_beats, l_downbeats)
			assert_integers_equal ("repeat dropped", 3, l_snapped.count)
			assert_true ("snapped to beats", l_snapped [1] = 0.5 and l_snapped [2] = 1.5 and l_snapped [3] = 2.5)
		end

	test_beat_grid
			-- Bars from beats: a pickup from second 0 to the first downbeat, bars from downbeat to downbeat, bars
			-- of the usual length to the song's end; loops snap to them. With no downbeats, bars of four beats.
		local
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_grid: DRUMS_BEAT_GRID
			l_score: DRUM_SCORE
			l_sticking: DRUM_STICKING
			l_notation: DRUM_NOTATION
			i: INTEGER
		do
			create l_beats.make (16)
			from i := 0 until i > 15 loop
				l_beats.extend (0.5 + 0.5 * i)
				i := i + 1
			end
			create l_downbeats.make (4)
			l_downbeats.extend (1.0)
			l_downbeats.extend (3.0)
			l_downbeats.extend (5.0)
			l_downbeats.extend (7.0)
			create l_grid.make (l_beats, l_downbeats, 10.0)
			assert_true ("usable", l_grid.is_usable)
			l_score := l_grid.new_score ("grid")
			assert_integers_equal ("bars: pickup, three, and two to the end", 6, l_score.bar_count)
			assert_integers_equal ("pickup of two beats (the lead-in and the first beat)", 2, l_score.bar (1).numerator)
			assert_integers_equal ("bars of four", 4, l_score.bar (3).numerator)
			assert_true ("bar 2 starts on the first downbeat", (l_score.bar (2).start_seconds - 1.0).abs < 1.0e-9)
			assert_true ("bar 5 starts on the last downbeat", (l_score.bar (5).start_seconds - 7.0).abs < 1.0e-9)
			assert_true ("reaches the end", l_score.duration >= 10.0)
			assert_true ("a loop end snaps to the nearest bar line", (l_score.nearest_bar_line (2.9) - 3.0).abs < 1.0e-9)
			assert_true ("and the next bar line after it", (l_score.bar_line_after (3.0) - 5.0).abs < 1.0e-9)
			assert_integers_equal ("no hits", 0, l_score.hit_count)
				-- what the window's views make of it: the hands (none) and the notation (empty bars, a 2/4 pickup)
			create l_sticking.make (l_score)
			create l_notation.make (l_score)
			assert_integers_equal ("notation of every bar", l_score.bar_count, l_notation.bars.count)
				-- no downbeats, first beat at 0: bars of four from it
			create l_beats.make (12)
			from i := 0 until i > 11 loop
				l_beats.extend (0.5 * i)
				i := i + 1
			end
			create l_grid.make (l_beats, create {ARRAYED_LIST [REAL_64]}.make (0), 6.0)
			l_score := l_grid.new_score ("four")
			assert_integers_equal ("first bar of four", 4, l_score.bar (1).numerator)
			assert_true ("second bar at 2 seconds", (l_score.bar (2).start_seconds - 2.0).abs < 1.0e-9)
				-- one beat is not a grid
			create l_beats.make (1)
			l_beats.extend (1.0)
			create l_grid.make (l_beats, create {ARRAYED_LIST [REAL_64]}.make (0), 6.0)
			assert_false ("one beat is not usable", l_grid.is_usable)
		end

	test_beats
			-- Marks 9a and 9b (step 3d). 9a: the beats and downbeats of the 23 MDB Drums mixes against their human
			-- annotations, F-measure at 70 ms with a greedy one-to-one match as spike S4 scored them; the means must
			-- reach S4's (beats 0.925, downbeats 0.865) less 0.01. Six mixes are shorter than one 29.8-second window
			-- and padded, as S4 found they must be. 9b: a 4-minute song's beats, decoding not counted, within 2 s on
			-- the card and 15 s on the processor. Skipped without the network or the songs (not in git).
		local
			l_models: DRUM_MODELS
			l_plugin: DRUMS_GPU_PLUGIN
			l_ready: BOOLEAN
		do
			create l_models.make
			create l_plugin.make
			l_ready := True
			if not l_models.is_installed (l_models.Beats) then
				l_models.fetch (l_models.Beats)
				if l_models.is_offline then
					report_skip ("9 beats", "the beat model is not installed and there is no network: " + l_models.last_error.to_string_8)
					l_ready := False
				elseif l_models.has_error then
					report_mark ("9 beat model downloaded", False, l_models.last_error.to_string_8)
					l_ready := False
				else
					print ("  9 downloads: first download of the beat model (" + l_models.megabytes (l_models.Beats).out + " MB) " + l_models.seconds_downloading.out + " s%N")
				end
			end
			if l_ready and not (create {DIRECTORY}.make_with_path (mdb_folder.extended ("annotations").extended ("beats"))).exists then
				report_skip ("9 beats", "the MDB Drums songs are not in test_media (not in git)")
				l_ready := False
			end
			if l_ready then
				measure_beats ("processor", l_models.path (l_models.Beats), Void, Void, 15.0)
				if l_plugin.is_wanted then
					if l_plugin.is_installed then
						measure_beats ("graphics card", l_models.path (l_models.Beats), l_plugin.home, l_plugin.cache, 2.0)
					else
						report_mark ("9 graphics card plug-in installed", False, l_plugin.last_error.to_string_8)
					end
				else
					report_skip ("9 beats on the graphics card", "no NVIDIA driver here (Windows only so far)")
				end
			end
		end

	measure_beats (a_where: STRING_8; a_model: PATH; a_plugin, a_cache: detachable PATH; a_limit: REAL_64)
			-- Marks 9a and 9b on `a_where'.
		local
			l_tracker: DRUMS_BEAT_TRACKER
			l_names: ARRAYED_LIST [STRING_32]
			l_song, l_long: DRUMS_STEREO_AUDIO
			l_truth: TUPLE [beats, downbeats: ARRAYED_LIST [REAL_64]]
			l_beat_f, l_down_f, l_beat_sum, l_down_sum, l_worst_beat, l_worst_down, l_decode, l_started: REAL_64
			l_reference: TUPLE [beat_f, down_f: REAL_64]
			l_done, l_short: INTEGER
			l_rows, l_worst_name: STRING_8
			l_clock: DRUMS_KERNELS
		do
			create l_clock
			create l_tracker.make
			l_tracker.open (a_model, a_plugin, a_cache)
			if l_tracker.has_error or (attached a_plugin and not l_tracker.is_on_gpu) then
				report_mark ("9 beat model opens on the " + a_where, False, l_tracker.last_error.to_string_8 + l_tracker.gpu_error.to_string_8)
			else
				print ("  9 " + a_where + " session " + l_tracker.provider_name + " built in " + l_tracker.load_seconds.out + " s%N")
				l_names := mdb_mix_names
				l_rows := ""
				l_worst_name := ""
				across l_names as ic loop
					create l_song.make (0, l_tracker.Sample_rate)
					l_song.read (mdb_folder.extended ("audio").extended ("full_mix").extended (ic + {STRING_32} ".wav"), l_tracker.Sample_rate)
					l_truth := mdb_annotation (ic)
					if not l_song.has_error and l_song.frames > 0 then
						l_tracker.find_beats (l_song)
						if l_tracker.last_frames < {DRUMS_BEAT_TRACKER}.Window_frames - 2 * {DRUMS_BEAT_TRACKER}.Border_frames + 1 then
							l_short := l_short + 1
						end
						l_beat_f := f_measure (l_truth.beats, l_tracker.last_beats, 0.070)
						l_down_f := f_measure (l_truth.downbeats, l_tracker.last_downbeats, 0.070)
						l_beat_sum := l_beat_sum + l_beat_f
						l_down_sum := l_down_sum + l_down_f
						l_done := l_done + 1
						l_reference := s4_figures (ic)
						if (l_beat_f - l_reference.beat_f).abs.max ((l_down_f - l_reference.down_f).abs) > l_worst_beat.max (l_worst_down) then
							l_worst_name := ic.to_string_8
						end
						l_worst_beat := l_worst_beat.max ((l_beat_f - l_reference.beat_f).abs)
						l_worst_down := l_worst_down.max ((l_down_f - l_reference.down_f).abs)
						l_rows.append (" " + ic.to_string_8.substring (12, ic.count - 4) + " " + rounded_text (l_beat_f) + "/" + rounded_text (l_down_f))
					end
				end
				if l_done = 0 then
					report_mark ("9a MDB beats and downbeats (" + a_where + ")", False, "no song read")
				else
					report_mark ("9a MDB beats and downbeats (" + a_where + ")", l_done = 23 and l_beat_sum / l_done >= 0.915 and l_down_sum / l_done >= 0.855,
						l_done.out + " mixes (" + l_short.out + " shorter than a window, padded): mean F at 70 ms beats " + rounded_text (l_beat_sum / l_done) + ", downbeats " + rounded_text (l_down_sum / l_done)
						+ " (S4: 0.925 and 0.865; the official package 0.922 and 0.869; limits 0.915 and 0.855); largest difference from S4's per-mix figures: beats "
						+ rounded_text (l_worst_beat) + ", downbeats " + rounded_text (l_worst_down) + " (" + l_worst_name + ");" + l_rows)
				end
				l_started := l_clock.now_seconds
				create l_long.make (0, l_tracker.Sample_rate)
				l_long.read ((create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media").extended ("stems").extended ("long_4min.wav"), l_tracker.Sample_rate)
				l_decode := l_clock.now_seconds - l_started
				if l_long.has_error then
					report_skip ("9b 4-minute song (" + a_where + ")", "test_media/stems/long_4min.wav is not here (not in git)")
				else
					l_tracker.find_beats (l_long)
					l_tracker.find_beats (l_long)
					report_mark ("9b 4-minute song's beats (" + a_where + ")", not l_tracker.has_error and l_tracker.last_seconds <= a_limit and l_tracker.last_beats.count > 300,
						l_long.duration.out + " s song: " + l_tracker.last_beats.count.out + " beats, " + l_tracker.last_downbeats.count.out + " downbeats in "
						+ l_tracker.last_seconds.out + " s (limit " + a_limit.out + " s; the second run: front end " + l_tracker.feature_seconds.out + " s, model "
						+ l_tracker.model_seconds.out + " s over " + l_tracker.last_windows.out + " windows); decoding to 22,050 Hz not counted, " + l_decode.out + " s")
				end
			end
			l_tracker.close
		end

	mdb_folder: PATH
			-- test_media/mdb_drums under the working folder.
		do
			Result := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media").extended ("mdb_drums")
		end

	mdb_mix_names: ARRAYED_LIST [STRING_32]
			-- The 23 mixes, as their annotation files name them (MusicDelta_80sRock_MIX ...).
		do
			create Result.make (23)
			across ("80sRock Beatles BebopJazz Britpop CoolJazz Country1 Disco FreeJazz FunkJazz FusionJazz Gospel Grunge Hendrix LatinJazz ModalJazz Punk Reggae Rock Rockabilly Shadows SpeedMetal SwingJazz Zeppelin").split (' ') as ic loop
				Result.extend ({STRING_32} "MusicDelta_" + ic.to_string_32 + {STRING_32} "_MIX")
			end
		end

	mdb_annotation (a_name: STRING_32): TUPLE [beats, downbeats: ARRAYED_LIST [REAL_64]]
			-- The annotated beats of mix `a_name' (lines of seconds and the beat's number in the bar; 1 starts a bar).
		local
			l_file: PLAIN_TEXT_FILE
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_parts: LIST [STRING_8]
			l_line: STRING_8
		do
			create l_beats.make (256)
			create l_downbeats.make (64)
			create l_file.make_with_path (mdb_folder.extended ("annotations").extended ("beats").extended (a_name + {STRING_32} ".beats"))
			if l_file.exists then
				l_file.open_read
				from until l_file.end_of_file loop
					l_file.read_line
					l_line := l_file.last_string.twin
					l_line.replace_substring_all ("%T", " ")
					l_line.adjust
					l_parts := l_line.split (' ')
					if l_parts.count >= 2 and then l_parts.first.is_real_64 then
						l_beats.extend (l_parts.first.to_real_64)
						if l_parts.last.is_integer and then l_parts.last.to_integer = 1 then
							l_downbeats.extend (l_parts.first.to_real_64)
						end
					end
				end
				l_file.close
			end
			Result := [l_beats, l_downbeats]
		end

	s4_figures (a_name: STRING_32): TUPLE [beat_f, down_f: REAL_64]
			-- Spike S4's F-measures for mix `a_name' (logs/12_mdb_annotations.log, its Eiffel column).
		local
			l_table: STRING_8
			l_parts: LIST [STRING_8]
			i: INTEGER
		do
			Result := [0.0, 0.0]
			l_table := "80sRock 1.000 1.000 Beatles 1.000 1.000 BebopJazz 0.683 0.851 Britpop 1.000 1.000 CoolJazz 0.762 1.000 Country1 1.000 1.000 Disco 1.000 1.000 FreeJazz 0.714 0.242 FunkJazz 0.994 1.000 FusionJazz 0.982 0.951 Gospel 0.668 0.825 Grunge 0.993 0.950 Hendrix 0.985 0.941 LatinJazz 0.996 0.632 ModalJazz 0.997 0.667 Punk 1.000 1.000 Reggae 1.000 0.696 Rock 1.000 1.000 Rockabilly 1.000 1.000 Shadows 1.000 1.000 SpeedMetal 0.642 0.291 SwingJazz 0.994 1.000 Zeppelin 0.866 0.842"
			l_parts := l_table.split (' ')
			from i := 1 until i + 2 > l_parts.count loop
				if a_name.same_string_general ("MusicDelta_" + l_parts [i] + "_MIX") then
					Result := [l_parts [i + 1].to_real_64, l_parts [i + 2].to_real_64]
				end
				i := i + 3
			end
		end

	f_measure (a_truth, a_found: ARRAYED_LIST [REAL_64]; a_tolerance: REAL_64): REAL_64
			-- F-measure of `a_found' against `a_truth': each true time, in order, takes the nearest found time not
			-- yet taken when it lies within `a_tolerance' (S4's mdb_eval.py).
		local
			l_used: SPECIAL [BOOLEAN]
			l_hits, i, l_best: INTEGER
			l_best_distance, l_distance, l_precision, l_recall: REAL_64
		do
			create l_used.make_filled (False, a_found.count.max (1))
			across a_truth as ic loop
				l_best := 0
				l_best_distance := a_tolerance + 1.0
				from i := 1 until i > a_found.count loop
					if not l_used [i - 1] then
						l_distance := (a_found [i] - ic).abs
						if l_distance < l_best_distance then
							l_best := i
							l_best_distance := l_distance
						end
					end
					i := i + 1
				end
				if l_best > 0 and l_best_distance <= a_tolerance then
					l_used [l_best - 1] := True
					l_hits := l_hits + 1
				end
			end
			l_precision := l_hits / a_found.count.max (1)
			l_recall := l_hits / a_truth.count.max (1)
			if l_precision + l_recall > 0.0 then
				Result := 2.0 * l_precision * l_recall / (l_precision + l_recall)
			end
		end

	rounded_text (a_value: REAL_64): STRING_8
			-- `a_value' to three places.
		local
			l_thousandths: INTEGER
		do
			l_thousandths := (a_value * 1000.0).rounded
			Result := (l_thousandths // 1000).out + "." + (l_thousandths \\ 1000 + 1000).out.substring (2, 4)
		end

feature -- Pass mark 11: transcription

	test_hit_peaks
			-- DRUMS_HIT_PEAKS (step 3e) on made-up activations: a lone peak is a hit; a rise too small is not; two
			-- peaks 2 frames apart are one hit, at the higher; two 3 apart are two; a steady level is no hit (its
			-- own mean is taken away); each drum has its own threshold.
		local
			l_peaks: DRUMS_HIT_PEAKS
			l_answer: MANAGED_POINTER
			l_found: ARRAYED_LIST [INTEGER]
			i: INTEGER
		do
			create l_peaks
			create l_answer.make (200 * 5 * 4)
			l_answer.put_real_32 ({REAL_32} 0.9, (20 * 5 + 0) * 4)
			l_answer.put_real_32 ({REAL_32} 0.2, (40 * 5 + 0) * 4)
			l_answer.put_real_32 ({REAL_32} 0.6, (60 * 5 + 0) * 4)
			l_answer.put_real_32 ({REAL_32} 0.8, (62 * 5 + 0) * 4)
			l_answer.put_real_32 ({REAL_32} 0.7, (80 * 5 + 0) * 4)
			l_answer.put_real_32 ({REAL_32} 0.7, (83 * 5 + 0) * 4)
			from i := 100 until i > 150 loop
				l_answer.put_real_32 ({REAL_32} 0.9, (i * 5 + 0) * 4)
				i := i + 1
			end
			l_found := l_peaks.onset_frames (l_answer, 200, {DRUMS_HIT_PEAKS}.Kick)
			assert_integers_equal ("kick hits", 5, l_found.count)
			if l_found.count = 5 then
				assert_integers_equal ("lone peak", 20, l_found [1])
				assert_integers_equal ("the higher of two close peaks", 62, l_found [2])
				assert_integers_equal ("two apart, first", 80, l_found [3])
				assert_integers_equal ("two apart, second", 83, l_found [4])
				assert_integers_equal ("only the start of a steady level", 100, l_found [5])
			end
				-- 0.9 less the mean of 12 frames holding one 0.9 is 0.825; 0.34 less its share is 0.312, under the toms' 0.32
			l_answer.put_real_32 ({REAL_32} 0.34, (20 * 5 + 2) * 4)
			l_answer.put_real_32 ({REAL_32} 0.34, (20 * 5 + 4) * 4)
			assert_integers_equal ("toms need 0.32", 0, l_peaks.onset_frames (l_answer, 200, {DRUMS_HIT_PEAKS}.Toms).count)
			assert_integers_equal ("cymbals need 0.30", 1, l_peaks.onset_frames (l_answer, 200, {DRUMS_HIT_PEAKS}.Cymbals).count)
			assert_integers_equal ("no frames, no hits", 0, l_peaks.onset_frames (l_answer, 0, {DRUMS_HIT_PEAKS}.Kick).count)
		end

	test_hit_score
			-- DRUMS_BEAT_GRID.new_score_with_hits (step 3e): beats every half second from 0.5 s, a bar every 4:
			-- a hit on a beat gets that beat's tick, one halfway to the next gets the tick halfway, each keeps
			-- its own seconds, voice and strength, and a hit after the last bar is left out.
		local
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_grid: DRUMS_BEAT_GRID
			l_hits: DRUMS_HIT_LIST
			l_score: DRUM_SCORE
			i: INTEGER
		do
			create l_beats.make (20)
			create l_downbeats.make (5)
			from i := 1 until i > 20 loop
				l_beats.extend (i * 0.5)
				if i \\ 4 = 1 then
					l_downbeats.extend (i * 0.5)
				end
				i := i + 1
			end
			create l_grid.make (l_beats, l_downbeats, 10.0)
			create l_hits.make (4)
			l_hits.extend (0.5, {DRUM_VOICE}.Kick, 127)
			l_hits.extend (0.75, {DRUM_VOICE}.Hi_hat_closed, 40)
			l_hits.extend (1.0, {DRUM_VOICE}.Snare, 90)
			l_hits.extend (500.0, {DRUM_VOICE}.Kick, 100)
			assert_true ("an earlier hit cannot follow", not l_hits.is_valid_hit (1.0, {DRUM_VOICE}.Kick, 100))
			assert_true ("a strength of 0 is not one", not l_hits.is_valid_hit (600.0, {DRUM_VOICE}.Kick, 0))
			l_score := l_grid.new_score_with_hits ("song", l_hits)
			assert_integers_equal ("the hit after the bars is left out", 3, l_score.hit_count)
			if l_score.hit_count = 3 then
				assert_true ("on the first beat", l_score.hit (1).tick = 480 and l_score.hit (1).voice = {DRUM_VOICE}.Kick and l_score.hit (1).velocity = 127)
				assert_true ("halfway to the second", l_score.hit (2).tick = 720 and l_score.hit (2).seconds = 0.75 and l_score.hit (2).velocity = 40)
				assert_true ("on the second beat", l_score.hit (3).tick = 960 and l_score.hit (3).voice = {DRUM_VOICE}.Snare)
			end
			assert_integers_equal ("kicks counted", 2, l_hits.count_of_voice ({DRUM_VOICE}.Kick))
			assert_integers_equal ("the bars are the grid's", l_grid.new_score ("song").bar_count, l_score.bar_count)
		end

	test_score_editing
			-- DRUMS_SCORE_EDITOR (step 3f) on a part of 3 hits in bars of 4 at 120 beats a minute: a hit's drum
			-- and strength change in a new score while the old one stays as it was; a hit added by hand lands
			-- on the nearest sixteenth, in time order, or right where asked; a hit is removed; each edit is
			-- undone in turn, back to the very score editing began with; only Maximum_undo edits are kept.
		local
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_hits: DRUMS_HIT_LIST
			l_first, l_before: DRUM_SCORE
			l_editor: DRUMS_SCORE_EDITOR
			i: INTEGER
		do
			create l_beats.make (20)
			create l_downbeats.make (5)
			from i := 1 until i > 20 loop
				l_beats.extend (i * 0.5)
				if i \\ 4 = 1 then
					l_downbeats.extend (i * 0.5)
				end
				i := i + 1
			end
			create l_hits.make (3)
			l_hits.extend (0.5, {DRUM_VOICE}.Kick, 127)
			l_hits.extend (0.75, {DRUM_VOICE}.Hi_hat_closed, 40)
			l_hits.extend (1.0, {DRUM_VOICE}.Snare, 90)
			l_first := (create {DRUMS_BEAT_GRID}.make (l_beats, l_downbeats, 10.0)).new_score_with_hits ("song", l_hits)
			create l_editor.make (l_first)
			assert_true ("nothing to undo yet", not l_editor.can_undo and not l_editor.is_changed and l_editor.edit_count = 0)
				-- another drum
			l_editor.change_voice (2, {DRUM_VOICE}.Ride)
			assert_true ("a new score", l_editor.score /= l_first and l_editor.is_changed and l_editor.last_index = 2)
			assert_true ("the drum changed", l_editor.score.hit (2).voice = {DRUM_VOICE}.Ride and l_editor.score.hit (2).velocity = 40 and l_editor.score.hit (2).tick = 720)
			assert_true ("the old score as it was", l_first.hit (2).voice = {DRUM_VOICE}.Hi_hat_closed and l_first.hit_count = 3)
			assert_true ("the same bars", l_editor.score.bar_count = l_first.bar_count and l_editor.score.end_tick = l_first.end_tick and l_editor.score.time_map = l_first.time_map)
				-- another strength; the same strength is no edit
			l_editor.change_velocity (2, 100)
			l_editor.change_velocity (2, 100)
			assert_true ("the strength changed once", l_editor.score.hit (2).velocity = 100 and l_editor.edit_count = 2 and l_editor.undo_count = 2)
				-- a hit added near the second sixteenth after the first beat (0.5 s + 0.25 s): 0.76 s snaps to tick 720
			assert_true ("inside the bars only", l_editor.can_add (0.0) and not l_editor.can_add (-0.1) and not l_editor.can_add (l_editor.score.duration))
			l_editor.add (0.76, {DRUM_VOICE}.Kick, 80, True)
			assert_true ("added on the sixteenth, after the hit already there", l_editor.score.hit_count = 4 and l_editor.last_index = 3
				and l_editor.score.hit (3).tick = 720 and l_editor.score.hit (3).seconds = 0.75 and l_editor.score.hit (3).voice = {DRUM_VOICE}.Kick)
			l_editor.add (0.60, {DRUM_VOICE}.Snare, 70, False)
			assert_true ("added right there", l_editor.score.hit_count = 5 and l_editor.last_index = 2 and l_editor.score.hit (2).tick = 576
				and (l_editor.score.hit (2).seconds - 0.60).abs < 1.0e-9)
			assert_true ("still in time order", across 2 |..| l_editor.score.hit_count as ic all l_editor.score.hit (ic).tick >= l_editor.score.hit (ic - 1).tick end)
				-- a hit removed
			l_before := l_editor.score
			l_editor.remove (1)
			assert_true ("removed", l_editor.score.hit_count = 4 and l_editor.last_index = 0 and l_editor.score.hit (1).tick = 576 and l_before.hit_count = 5)
				-- undo, edit by edit
			l_editor.undo
			assert_true ("the removed hit is back, selected", l_editor.score = l_before and l_editor.last_index = 1 and l_editor.score.hit (1).voice = {DRUM_VOICE}.Kick)
			l_editor.undo
			l_editor.undo
			assert_true ("the added hits are gone", l_editor.score.hit_count = 3 and l_editor.last_index = 0)
			l_editor.undo
			assert_true ("the strength is back", l_editor.score.hit (2).velocity = 40 and l_editor.last_index = 2)
			l_editor.undo
			assert_true ("the score editing began with", l_editor.score = l_first and not l_editor.is_changed and not l_editor.can_undo and l_editor.edit_count = 0)
				-- only so many edits are kept
			from i := 1 until i > {DRUMS_SCORE_EDITOR}.Maximum_undo + 5 loop
				l_editor.change_velocity (1, 1 + i \\ 2)
				i := i + 1
			end
			assert_true ("the oldest edits are let go", l_editor.undo_count = {DRUMS_SCORE_EDITOR}.Maximum_undo and l_editor.edit_count = {DRUMS_SCORE_EDITOR}.Maximum_undo + 5)
		end

	test_practice_grading
			-- DRUMS_GRADER, DRUMS_LADDER_COACH and the practice history (step 4a), on a part of 5 hits
			-- (kick 0.5, hi-hat 0.75, snare 1.0, hi-hat 1.25, crash 1.5 seconds): offsets are measured as
			-- heard, so a hit 25 milliseconds late in the song at 50 percent is 50 late and fair; the hi-hat
			-- open counts for the closed and crash 2 for the crash; a hit too far off, or on a drum not asked
			-- for, is extra; the nearest hit not yet taken is the one taken. Three passes of 90 or more in a
			-- row say climb, and one under the mark starts again. Passes kept beside a stem come back as kept;
			-- a file with a bad line loads nothing.
		local
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_hits: DRUMS_HIT_LIST
			l_score: DRUM_SCORE
			l_grader: DRUMS_GRADER
			l_coach: DRUMS_LADDER_COACH
			l_cache: DRUMS_ANALYSIS_CACHE
			l_stem: PATH
			l_file: PLAIN_TEXT_FILE
			l_bad: ARRAY [STRING]
			i: INTEGER
		do
			create l_beats.make (20)
			create l_downbeats.make (5)
			from i := 1 until i > 20 loop
				l_beats.extend (i * 0.5)
				if i \\ 4 = 1 then
					l_downbeats.extend (i * 0.5)
				end
				i := i + 1
			end
			create l_hits.make (5)
			l_hits.extend (0.5, {DRUM_VOICE}.Kick, 127)
			l_hits.extend (0.75, {DRUM_VOICE}.Hi_hat_closed, 60)
			l_hits.extend (1.0, {DRUM_VOICE}.Snare, 100)
			l_hits.extend (1.25, {DRUM_VOICE}.Hi_hat_closed, 60)
			l_hits.extend (1.5, {DRUM_VOICE}.Crash, 120)
			l_score := (create {DRUMS_BEAT_GRID}.make (l_beats, l_downbeats, 10.0)).new_score_with_hits ("song", l_hits)
				-- at 50 percent
			create l_grader.make (l_score, 0.5, 2.0, 50)
			assert_true ("nothing played yet", l_grader.expected_count = 5 and l_grader.played_count = 0 and l_grader.missed_count = 5 and l_grader.score_percent = 0)
			l_grader.play (0.51, {DRUM_VOICE}.Kick)
			assert_true ("10 ms in the song is 20 heard: good", l_grader.last_grade = {DRUMS_GRADER}.Good and l_grader.last_index = 1 and (l_grader.offset_ms (1) - 20.0).abs < 1.0e-6)
			l_grader.play (0.775, {DRUM_VOICE}.Hi_hat_open)
			assert_true ("open for closed, 50 heard: fair", l_grader.last_grade = {DRUMS_GRADER}.Fair and l_grader.last_index = 2 and (l_grader.offset_ms (2) - 50.0).abs < 1.0e-6)
			l_grader.play (1.05, {DRUM_VOICE}.Snare)
			assert_true ("100 heard: extra", l_grader.last_grade = {DRUMS_GRADER}.Extra and l_grader.last_index = 0 and not l_grader.is_taken (3))
			l_grader.play (1.5, {DRUM_VOICE}.Crash_2)
			assert_true ("crash 2 for the crash", l_grader.last_grade = {DRUMS_GRADER}.Good and l_grader.last_index = 5)
			l_grader.play (1.6, {DRUM_VOICE}.Floor_tom_1)
			assert_true ("a drum not asked for: extra", l_grader.last_grade = {DRUMS_GRADER}.Extra)
			assert_true ("the counts", l_grader.played_count = 5 and l_grader.good_count = 2 and l_grader.fair_count = 1 and l_grader.extra_count = 2 and l_grader.missed_count = 2)
			assert_true ("the score: 100 x 2.5 / 7", l_grader.score_percent = 36 and (l_grader.mean_offset_ms - 70.0 / 3.0).abs < 1.0e-6)
				-- at 100 percent the same snare is fair; the nearest of two hi-hats is taken; early is negative
			create l_grader.make (l_score, 0.5, 2.0, 100)
			l_grader.play (1.05, {DRUM_VOICE}.Snare)
			assert_true ("50 heard at full speed: fair", l_grader.last_grade = {DRUMS_GRADER}.Fair and l_grader.last_index = 3)
			l_grader.play (1.23, {DRUM_VOICE}.Hi_hat_closed)
			assert_true ("the nearest hi-hat, early", l_grader.last_index = 4 and (l_grader.offset_ms (4) + 20.0).abs < 1.0e-6)
			l_grader.play (1.24, {DRUM_VOICE}.Hi_hat_closed)
			assert_true ("a hit taken is not taken twice", l_grader.last_grade = {DRUMS_GRADER}.Extra)
			create l_grader.make (l_score, 3.0, 4.0, 100)
			assert_true ("nothing asked, nothing played: 100", l_grader.expected_count = 0 and l_grader.score_percent = 100)
				-- climbing the ladder
			create l_coach.make
			l_coach.record (95)
			l_coach.record (95)
			l_coach.record (89)
			assert_true ("under the mark starts again", l_coach.passes_in_a_row = 0 and not l_coach.should_climb)
			l_coach.record (90)
			l_coach.record (92)
			assert_true ("two is not enough", not l_coach.should_climb)
			l_coach.record (100)
			assert_true ("three in a row: climb", l_coach.should_climb)
			l_coach.restart
			assert_true ("a new speed counts from nothing", not l_coach.should_climb and l_coach.passes_in_a_row = 0)
				-- the history
			create l_cache.make
			create l_stem.make_from_string (fixtures.path_of ("hist456.drums.wav"))
			if (create {RAW_FILE}.make_with_path (l_cache.history_path (l_stem))).exists then
				(create {RAW_FILE}.make_with_path (l_cache.history_path (l_stem))).delete
			end
			l_cache.load_history (l_stem)
			assert_true ("no file, no passes", not l_cache.is_loaded and l_cache.last_passes.is_empty)
			create l_grader.make (l_score, 0.5, 2.0, 50)
			l_grader.play (0.51, {DRUM_VOICE}.Kick)
			l_cache.add_pass (l_stem, create {DRUMS_PASS_RECORD}.make_from_grader (l_grader, 1796688000))
			l_cache.add_pass (l_stem, create {DRUMS_PASS_RECORD}.make (1796688060, 0.5, 2.0, 60, 91, 5, 0, 0, 0))
			l_cache.load_history (l_stem)
			assert_true ("two passes, oldest first", l_cache.is_loaded and l_cache.last_passes.count = 2
				and l_cache.last_passes [1].when_played = 1796688000 and l_cache.last_passes [1].speed_percent = 50
				and l_cache.last_passes [1].score_percent = 20 and l_cache.last_passes [1].good_count = 1 and l_cache.last_passes [1].missed_count = 4
				and l_cache.last_passes [2].score_percent = 91 and l_cache.last_passes [2].speed_percent = 60
				and (l_cache.last_passes [2].from_seconds - 0.5).abs < 1.0e-9 and (l_cache.last_passes [2].to_seconds - 2.0).abs < 1.0e-9)
			l_bad := <<"pass 1 0.5 2.0 33 50 1 0 0 0", "pass 1 0.5 2.0 50 101 1 0 0 0", "pass 1 2.0 0.5 50 50 1 0 0 0",
				"pass 1 0.5 2.0 50 50 1 0 0", "pass x 0.5 2.0 50 50 1 0 0 0", "pass 1 0.5 2.0 50 50 -1 0 0 0", "lap 1 0.5 2.0 50 50 1 0 0 0">>
			across l_bad as ic loop
				create l_file.make_create_read_write (l_cache.history_path (l_stem).name)
				l_file.put_string ("simple_drums history 1%Npass 1 0.5 2.0 50 50 1 0 0 0%N" + ic + "%N")
				l_file.close
				l_cache.load_history (l_stem)
				assert_true ("refused: " + ic, not l_cache.is_loaded and l_cache.last_passes.is_empty)
			end
			(create {RAW_FILE}.make_with_path (l_cache.history_path (l_stem))).delete
		end

	test_kit_timing
			-- DRUMS_PLAY_CLOCK and DRUMS_KIT_INPUT (step 4c). Positions every 30 milliseconds at 50 percent,
			-- each off by up to 4 milliseconds as block-wise audio is: the fitted line finds the rate and places
			-- a hit within 2 milliseconds; lateness moves it back by lateness x speed; a position far off the
			-- line (a loop back) starts the line again. Messages from the kit, read through the Nitro Max map:
			-- note ons become hits (58 is floor tom 1 there, not a vibraslap), note offs and the pedal's
			-- controller are left out, a key the map does not know is skipped. A pass played 25 milliseconds
			-- late to a click calibrates the lateness to 25 milliseconds.
		local
			l_clock: DRUMS_PLAY_CLOCK
			l_input: MIDI_INPUT
			l_kit: DRUMS_KIT_INPUT
			l_hits: DRUMS_HIT_LIST
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_score: DRUM_SCORE
			l_grader: DRUMS_GRADER
			l_jitter: REAL_64
			i: INTEGER
		do
			create l_clock.make (50)
			assert_true ("not ready with nothing seen", not l_clock.is_ready)
			from i := 0 until i >= 20 loop
				if i.bit_and (1) = 0 then l_jitter := 0.004 else l_jitter := -0.004 end
				l_clock.observe (100.0 + i * 0.03, 10.0 + i * 0.015 + l_jitter)
				i := i + 1
			end
			assert_true ("ready, rate about one half", l_clock.is_ready and (l_clock.rate - 0.5).abs < 0.01)
			assert_true ("a hit placed within 2 ms", (l_clock.song_seconds (100.6) - 10.3).abs < 0.002)
			l_clock.set_lateness (0.02)
			assert_true ("lateness at half speed is half as much song", (l_clock.song_seconds (100.6) - 10.29).abs < 0.002)
			l_clock.observe (100.63, 2.0)
			assert_true ("a loop back starts the line again", l_clock.observation_count = 1 and not l_clock.is_ready)
			l_clock.set_lateness (0.0)
				-- the kit
			create l_clock.make (100)
			l_clock.observe (50.0, 1.0)
			l_clock.observe (50.5, 1.5)
			create l_input.open_test
			l_input.put (0x99, 38, 100, 50.1)
			l_input.put (0xB9, 4, 90, 50.15)
			l_input.put (0x99, 58, 70, 50.2)
			l_input.put (0x89, 38, 0, 50.25)
			l_input.put (0x99, 0, 50, 50.3)
			l_input.read
			create l_kit.make (create {DRUM_KEY_MAP}.make_alesis_nitro_max)
			l_kit.take (l_input.last_messages, l_clock)
			l_hits := l_kit.last_hits
			assert_true ("two hits, one skipped", l_hits.count = 2 and l_kit.skipped_count = 1)
			assert_true ("the snare at 1.1", l_hits.voices [1] = {DRUM_VOICE}.Snare and (l_hits.seconds [1] - 1.1).abs < 1.0e-9 and l_hits.velocities [1] = 100)
			assert_true ("58 is floor tom 1 on the Nitro Max", l_hits.voices [2] = {DRUM_VOICE}.Floor_tom_1 and (l_hits.seconds [2] - 1.2).abs < 1.0e-9)
			l_input.close
				-- calibration: eight kicks a quarter second apart, each played 25 ms late
			create l_beats.make (20)
			create l_downbeats.make (5)
			from i := 1 until i > 20 loop
				l_beats.extend (i * 0.5)
				if i = 1 or i = 5 or i = 9 or i = 13 or i = 17 then
					l_downbeats.extend (i * 0.5)
				end
				i := i + 1
			end
			create l_hits.make (8)
			from i := 0 until i >= 8 loop
				l_hits.extend (0.5 + i * 0.25, {DRUM_VOICE}.Kick, 100)
				i := i + 1
			end
			l_score := (create {DRUMS_BEAT_GRID}.make (l_beats, l_downbeats, 10.0)).new_score_with_hits ("click", l_hits)
			create l_grader.make (l_score, 0.0, 3.0, 100)
			from i := 0 until i >= 8 loop
				l_grader.play (0.525 + i * 0.25, {DRUM_VOICE}.Kick)
				i := i + 1
			end
			create l_clock.make (100)
			l_clock.calibrate (l_grader)
			assert_true ("calibrated to 25 ms", (l_clock.lateness - 0.025).abs < 1.0e-6)
		end

	test_analysis_cache
			-- DRUMS_ANALYSIS_CACHE (step 3g): beats and hits written beside a stem come back the same, number for
			-- number; the hits changed by hand are their own file and can be forgotten; a file with a bad line (a
			-- heading not known, a time that goes backward, a drum that is none, a downbeat that is no beat, a
			-- word that is no number) or no file at all loads nothing.
		local
			l_cache: DRUMS_ANALYSIS_CACHE
			l_stem: PATH
			l_beats, l_downbeats: ARRAYED_LIST [REAL_64]
			l_hits: DRUMS_HIT_LIST
			l_bad: ARRAY [STRING]
			l_name: STRING
		do
			create l_cache.make
			create l_stem.make_from_string (fixtures.path_of ("abc123.drums.wav"))
			assert_true ("named after the stem", l_cache.beats_path (l_stem).name.ends_with ("abc123.beats.txt") and l_cache.hits_path (l_stem).name.ends_with ("abc123.hits.txt")
				and l_cache.hand_path (l_stem).name.ends_with ("abc123.hand.txt"))
			l_cache.load_beats (l_stem)
			assert_true ("no file, no beats", not l_cache.is_loaded and l_cache.last_beats.is_empty)
			l_cache.load_hits (l_stem)
			assert_true ("no file, no hits", not l_cache.is_loaded and l_cache.last_hits.count = 0)
			create l_beats.make (4)
			l_beats.extend (0.52000000000000002)
			l_beats.extend (1.0 / 3.0 + 1.0)
			l_beats.extend (2.5)
			l_beats.extend (1234.5678901234567)
			create l_downbeats.make (2)
			l_downbeats.extend (0.52000000000000002)
			l_downbeats.extend (2.5)
			l_cache.save_beats (l_stem, l_beats, l_downbeats)
			l_cache.load_beats (l_stem)
			assert_true ("beats back", l_cache.is_loaded and l_cache.last_beats.count = 4 and l_cache.last_downbeats.count = 2)
			if l_cache.last_beats.count = 4 and l_cache.last_downbeats.count = 2 then
				assert_true ("number for number", across 1 |..| 4 as ic all l_cache.last_beats [ic] = l_beats [ic] end
					and l_cache.last_downbeats [1] = l_downbeats [1] and l_cache.last_downbeats [2] = l_downbeats [2])
			end
			create l_hits.make (3)
			l_hits.extend (0.52, {DRUM_VOICE}.Kick, 127)
			l_hits.extend (0.52, {DRUM_VOICE}.Hi_hat_closed, 1)
			l_hits.extend (1.0 / 3.0 + 1.0, {DRUM_VOICE}.Snare, 90)
			l_cache.save_hits (l_stem, l_hits)
			l_cache.load_hits (l_stem)
			assert_true ("hits back", l_cache.is_loaded and l_cache.last_hits.count = 3)
			if l_cache.last_hits.count = 3 then
				assert_true ("hit for hit", across 1 |..| 3 as ic all l_cache.last_hits.seconds [ic] = l_hits.seconds [ic]
					and l_cache.last_hits.voices [ic] = l_hits.voices [ic] and l_cache.last_hits.velocities [ic] = l_hits.velocities [ic] end)
			end
			assert_true ("no hand file yet", not l_cache.has_hand_hits (l_stem))
			l_hits.extend (2.0, {DRUM_VOICE}.Crash, 64)
			l_cache.save_hand_hits (l_stem, l_hits)
			l_cache.load_hand_hits (l_stem)
			assert_true ("the hand file is its own", l_cache.has_hand_hits (l_stem) and l_cache.is_loaded and l_cache.last_hits.count = 4)
			l_cache.load_hits (l_stem)
			assert_true ("the found hits stay", l_cache.last_hits.count = 3)
			l_cache.remove_hand_hits (l_stem)
			l_cache.load_hand_hits (l_stem)
			assert_true ("forgotten", not l_cache.has_hand_hits (l_stem) and not l_cache.is_loaded)
				-- files that must be refused whole
			l_bad := <<"simple_drums hits 2%Nhit 1.0 16 100%N", "hit 1.0 16 100%N", "simple_drums hits 1%Nhit 2.0 16 100%Nhit 1.0 16 100%N",
				"simple_drums hits 1%Nhit 1.0 99 100%N", "simple_drums hits 1%Nhit 1.0 16 0%N", "simple_drums hits 1%Nhit one 16 100%N",
				"simple_drums hits 1%Nhit 1.0 16%N", "simple_drums hits 1%Nhit -1.0 16 100%N", "simple_drums hits 1%Nhit 1e99 16 100%N", "simple_drums hits 1%N">>
			across l_bad as ic loop
				l_name := fixtures.write_text ("bad.hits.txt", ic)
				l_cache.load_hits (create {PATH}.make_from_string (fixtures.path_of ("bad.drums.wav")))
				assert_true ("refused hits file " + @ic.target_index.out, not l_cache.is_loaded and l_cache.last_hits.count = 0)
			end
			l_bad := <<"simple_drums beats 1%Nbeat 2.0%Nbeat 1.0%N", "simple_drums beats 1%Ndownbeat 1.0%N", "simple_drums beats 1%Nbeat 1.0%Ndownbeat 1.5%N",
				"simple_drums beats 1%Nbeat x%N", "simple_drums beats 1%Nbeat 1.0%Nbar 1.0%N", "simple_drums hits 1%Nbeat 1.0%N">>
			across l_bad as ic loop
				l_name := fixtures.write_text ("bad.beats.txt", ic)
				l_cache.load_beats (create {PATH}.make_from_string (fixtures.path_of ("bad.drums.wav")))
				assert_true ("refused beats file " + @ic.target_index.out, not l_cache.is_loaded and l_cache.last_beats.is_empty)
			end
			l_name := fixtures.write_text ("good.beats.txt", "simple_drums beats 1%R%Nbeat 1.0%R%Ndownbeat 1.0%R%Nbeat 1.5%R%N")
			l_cache.load_beats (create {PATH}.make_from_string (fixtures.path_of ("good.drums.wav")))
			assert_true ("Windows line ends are fine", l_cache.is_loaded and l_cache.last_beats.count = 2 and l_cache.last_downbeats.count = 1)
		end

	test_stem_file_for_hits
			-- DRUMS_STEREO_AUDIO.read_float_wav (step 3e), which reads a kept stem for its hits with plain file
			-- reads: the same audio as `read' through the platform decoder, at the file's rate and at another;
			-- a file that is not a float WAV is refused.
		local
			l_path: STRING
			l_plain, l_decoded: DRUMS_STEREO_AUDIO
			l_difference: TUPLE [percent_of_peak, decibels: REAL_64]
		do
			l_path := fixtures.write_float (fixtures.groove (44100, 2, 44100 * 5), "stem5.wav")
			create l_plain.make (0, 44_100)
			l_plain.read_float_wav (create {PATH}.make_from_string (l_path), 44_100)
			create l_decoded.make (0, 44_100)
			l_decoded.read (create {PATH}.make_from_string (l_path), 44_100)
			assert_true ("read plainly", not l_plain.has_error and l_plain.frames = 44100 * 5 and l_plain.source_rate = 44_100)
			assert_true ("read by the decoder", not l_decoded.has_error and l_decoded.frames = l_plain.frames)
			if not l_plain.has_error and not l_decoded.has_error and l_decoded.frames = l_plain.frames then
				l_difference := l_plain.difference (l_decoded)
				assert_true ("the same samples", l_difference.percent_of_peak = 0.0)
			end
			l_plain.read_float_wav (create {PATH}.make_from_string (l_path), 22_050)
			l_decoded.read (create {PATH}.make_from_string (l_path), 22_050)
			assert_true ("at another rate", not l_plain.has_error and l_plain.sample_rate = 22_050 and l_plain.frames = l_decoded.frames and l_plain.frames > 0)
			if not l_plain.has_error and not l_decoded.has_error and l_decoded.frames = l_plain.frames then
				l_difference := l_plain.difference (l_decoded)
				assert_true ("the same samples at another rate", l_difference.percent_of_peak = 0.0)
			end
			l_plain.read_float_wav (create {PATH}.make_from_string (fixtures.write_text ("not_a.wav", "this is not a WAV file at all, only text")), 44_100)
			assert_true ("not a WAV: refused", l_plain.has_error)
		end

	test_transcription
			-- Marks 11a to 11c (step 3e). 11a: the kick, snare and hi-hat hits of the 23 MDB Drums mixes, each
			-- separated first (the stems are kept in test_media/stems/mdb, made once), against the human
			-- annotations, F-measure at 50 ms; a mix with no hits of a drum annotated is left out of that drum's
			-- mean, as spike S7 did. The means must reach S7's (0.919, 0.844, 0.797) less 0.01. 11b: a 4-minute
			-- stem within 5 s. 11c: MusicDelta Rock's stem followed by itself at a quarter of the level: each kick
			-- found in both is half as hard the second time (the square root of the share), within a fifth.
			-- Skipped without the network or the songs (not in git).
		local
			l_models: DRUM_MODELS
			l_model: PATH
			l_download: DRUMS_FILE_DOWNLOAD
			l_transcriber: DRUMS_TRANSCRIBER
			l_ready: BOOLEAN
		do
			create l_models.make
			l_model := test_transcriber_model
			l_ready := True
			if not (create {RAW_FILE}.make_with_path (l_model)).exists then
				create l_download.make
				l_download.fetch ("The drum transcription model", l_models.url (l_models.Transcriber), l_models.size (l_models.Transcriber), l_models.sha256 (l_models.Transcriber), l_model)
				if l_download.is_offline then
					report_skip ("11 transcription", "the transcription model is not in test_media/models and there is no network")
					l_ready := False
				elseif l_download.has_error then
					report_mark ("11 transcription model downloaded", False, l_download.last_error.to_string_8)
					l_ready := False
				end
			end
			if l_ready and not (create {DIRECTORY}.make_with_path (mdb_folder.extended ("annotations").extended ("class"))).exists then
				report_skip ("11 transcription", "the MDB Drums songs are not in test_media (not in git)")
				l_ready := False
			end
			if l_ready then
				create l_transcriber.make
				l_transcriber.open (l_model)
				if l_transcriber.has_error then
					report_mark ("11 transcription model opens", False, l_transcriber.last_error.to_string_8)
				else
					print ("  11 session built in " + l_transcriber.load_seconds.out + " s%N")
					measure_transcription (l_transcriber)
					measure_long_transcription (l_transcriber)
					measure_strength (l_transcriber)
				end
				l_transcriber.close
			end
		end

	test_transcriber_model: PATH
			-- Where the tests keep the transcription model: test_media/models (not in git), so no test touches the
			-- data folder's models or the user's acceptance of the model's license.
		do
			Result := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media").extended ("models").extended ("adtof_frame_rnn.onnx")
		end

	mdb_stem (a_name: STRING_32): detachable DRUMS_STEREO_AUDIO
			-- The drums of MDB mix `a_name' at 44,100 hertz, from test_media/stems/mdb, separated first when not
			-- there yet (on the card where the plug-in is installed); Void when that fails.
		local
			l_path, l_part: PATH
			l_folder: DIRECTORY
			l_separator: DRUMS_STEM_SEPARATOR
			l_models: DRUM_MODELS
			l_plugin: DRUMS_GPU_PLUGIN
			l_mix: DRUMS_STEREO_AUDIO
		do
			create l_folder.make_with_path ((create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media").extended ("stems").extended ("mdb"))
			if not l_folder.exists then
				l_folder.recursive_create_dir
			end
			l_path := l_folder.path.extended (a_name + {STRING_32} "_drumstem.wav")
			if not (create {RAW_FILE}.make_with_path (l_path)).exists then
				create l_models.make
				create l_plugin.make
				if l_models.is_installed (l_models.Separator) then
					create l_separator.make
					if l_plugin.is_wanted and l_plugin.is_installed then
						l_separator.open (l_models.path (l_models.Separator), l_plugin.home, l_plugin.cache)
					else
						l_separator.open (l_models.path (l_models.Separator), Void, Void)
					end
					create l_mix.make (0, 44_100)
					l_mix.read (mdb_folder.extended ("audio").extended ("full_mix").extended (a_name + {STRING_32} ".wav"), 44_100)
					if l_separator.is_open and not l_mix.has_error and l_mix.frames > 0 then
						l_separator.extract_drums (l_mix, Void)
						if not l_separator.has_error and then attached l_separator.last_stem as al_drums then
							l_part := l_folder.path.extended (a_name + {STRING_32} "_drumstem.part")
							al_drums.save (l_part)
							if not al_drums.has_error then
								(create {RAW_FILE}.make_with_path (l_part)).rename_path (l_path)
								mdb_stems_made := mdb_stems_made + 1
							end
						end
					end
					l_separator.close
				end
			end
			if (create {RAW_FILE}.make_with_path (l_path)).exists then
				create Result.make (0, 44_100)
				Result.read (l_path, 44_100)
				if Result.has_error or Result.frames = 0 then
					Result := Void
				end
			end
		end

	mdb_stems_made: INTEGER
			-- Stems `mdb_stem' had to separate in this run.

	mdb_class_hits (a_name: STRING_32; a_class: STRING_8): ARRAYED_LIST [REAL_64]
			-- When the annotation of mix `a_name' has hits of `a_class' (KD, SD, HH ...).
		local
			l_file: PLAIN_TEXT_FILE
			l_parts: LIST [STRING_8]
			l_line: STRING_8
		do
			create Result.make (256)
			create l_file.make_with_path (mdb_folder.extended ("annotations").extended ("class").extended (a_name.substring (1, a_name.count - 4) + {STRING_32} "_class.txt"))
			if l_file.exists then
				l_file.open_read
				from until l_file.end_of_file loop
					l_file.read_line
					l_line := l_file.last_string.twin
					l_line.replace_substring_all ("%T", " ")
					l_line.adjust
					l_parts := l_line.split (' ')
					if l_parts.count >= 2 and then l_parts.first.is_real_64 and then l_parts.last.same_string (a_class) then
						Result.extend (l_parts.first.to_real_64)
					end
				end
				l_file.close
			end
		end

	measure_transcription (a_transcriber: DRUMS_TRANSCRIBER)
			-- Mark 11a.
		local
			l_truth: ARRAYED_LIST [REAL_64]
			l_sums, l_worst: ARRAY [REAL_64]
			l_counts, l_voices: ARRAY [INTEGER]
			l_classes: ARRAY [STRING_8]
			l_reference: ARRAY [REAL_64]
			l_f: REAL_64
			l_done, c: INTEGER
			l_rows, l_worst_name: STRING_8
		do
			l_classes := <<"KD", "SD", "HH">>
			l_voices := <<{DRUM_VOICE}.Kick, {DRUM_VOICE}.Snare, {DRUM_VOICE}.Hi_hat_closed>>
			create l_sums.make_filled (0.0, 1, 3)
			create l_worst.make_filled (0.0, 1, 3)
			create l_counts.make_filled (0, 1, 3)
			l_rows := ""
			l_worst_name := ""
			across mdb_mix_names as ic loop
				if attached mdb_stem (ic) as al_stem then
					a_transcriber.transcribe (al_stem)
					if not a_transcriber.has_error then
						l_done := l_done + 1
						l_reference := s7_figures (ic)
						l_rows.append (" " + ic.to_string_8.substring (12, ic.count - 4))
						from c := 1 until c > 3 loop
							l_truth := mdb_class_hits (ic, l_classes [c])
							if l_truth.is_empty then
								l_rows.append (" -")
							else
								l_f := f_measure (l_truth, a_transcriber.last_hits.seconds_of_voice (l_voices [c]), 0.050)
								l_sums [c] := l_sums [c] + l_f
								l_counts [c] := l_counts [c] + 1
								if l_reference [c] >= 0.0 and then (l_f - l_reference [c]).abs > l_worst [1].max (l_worst [2]).max (l_worst [3]) then
									l_worst_name := ic.to_string_8.substring (12, ic.count - 4)
								end
								if l_reference [c] >= 0.0 then
									l_worst [c] := l_worst [c].max ((l_f - l_reference [c]).abs)
								end
								l_rows.append (" " + rounded_text (l_f))
							end
							c := c + 1
						end
					end
				end
			end
			if l_done = 0 or l_counts [1] = 0 or l_counts [2] = 0 or l_counts [3] = 0 then
				report_mark ("11a MDB kick, snare and hi-hat", False, "no stem transcribed (" + l_done.out + " of 23; the separation model must be installed to make the stems)")
			else
				report_mark ("11a MDB kick, snare and hi-hat", l_done = 23 and l_sums [1] / l_counts [1] >= 0.909 and l_sums [2] / l_counts [2] >= 0.834 and l_sums [3] / l_counts [3] >= 0.787,
					l_done.out + " mixes (" + mdb_stems_made.out + " separated in this run): mean F at 50 ms kick " + rounded_text (l_sums [1] / l_counts [1]) + " of " + l_counts [1].out
					+ ", snare " + rounded_text (l_sums [2] / l_counts [2]) + " of " + l_counts [2].out + ", hi-hat " + rounded_text (l_sums [3] / l_counts [3]) + " of " + l_counts [3].out
					+ " (S7: 0.919, 0.844, 0.797; limits 0.909, 0.834, 0.787); largest difference from S7's per-mix figures: kick " + rounded_text (l_worst [1])
					+ ", snare " + rounded_text (l_worst [2]) + ", hi-hat " + rounded_text (l_worst [3]) + " (" + l_worst_name + ");" + l_rows)
			end
		end

	s7_figures (a_name: STRING_32): ARRAY [REAL_64]
			-- Spike S7's F-measures for mix `a_name' (logs/adtof_stems.json): kick, snare, hi-hat; -1 where the
			-- mix has no such hits annotated.
		local
			l_table: STRING_8
			l_parts: LIST [STRING_8]
			i, k: INTEGER
		do
			create Result.make_filled (-1.0, 1, 3)
			l_table := "80sRock 0.984 0.852 - Beatles 0.979 0.831 - BebopJazz 0.632 0.381 0.846 Britpop 0.980 0.930 0.955 CoolJazz 0.442 0.533 0.614 Country1 1.000 - 0.828 Disco 1.000 1.000 0.967 FreeJazz 0.887 0.755 0.000 FunkJazz 0.966 0.967 0.936 FusionJazz 0.934 0.833 0.833 Gospel 0.986 0.970 0.935 Grunge 0.971 0.846 0.975 Hendrix 1.000 1.000 1.000 LatinJazz 0.983 0.896 0.763 ModalJazz 0.692 0.901 0.011 Punk 0.930 0.838 0.947 Reggae 0.968 0.640 0.844 Rock 0.957 1.000 0.989 Rockabilly 0.980 1.000 0.989 Shadows 0.925 1.000 - SpeedMetal 0.978 0.962 0.930 SwingJazz 0.988 0.570 0.685 Zeppelin 0.986 0.857 0.887"
			l_parts := l_table.split (' ')
			from i := 1 until i + 3 > l_parts.count loop
				if a_name.same_string_general ("MusicDelta_" + l_parts [i] + "_MIX") then
					from k := 1 until k > 3 loop
						if l_parts [i + k].is_real_64 then
							Result [k] := l_parts [i + k].to_real_64
						end
						k := k + 1
					end
				end
				i := i + 4
			end
		end

	measure_long_transcription (a_transcriber: DRUMS_TRANSCRIBER)
			-- Mark 11b.
		local
			l_long: DRUMS_STEREO_AUDIO
		do
			create l_long.make (0, 44_100)
			l_long.read ((create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("test_media").extended ("stems").extended ("long_4min_reference_drumstem.wav"), 44_100)
			if l_long.has_error then
				report_skip ("11b 4-minute stem", "test_media/stems/long_4min_reference_drumstem.wav is not here (not in git)")
			else
				a_transcriber.transcribe (l_long)
				a_transcriber.transcribe (l_long)
				report_mark ("11b 4-minute stem's hits", not a_transcriber.has_error and a_transcriber.last_seconds <= 5.0 and a_transcriber.last_hits.count > 500,
					l_long.duration.out + " s stem: " + a_transcriber.last_hits.count.out + " hits (" + a_transcriber.last_hits.count_of_voice ({DRUM_VOICE}.Kick).out + " kick, "
					+ a_transcriber.last_hits.count_of_voice ({DRUM_VOICE}.Snare).out + " snare, " + a_transcriber.last_hits.count_of_voice ({DRUM_VOICE}.Rack_tom_1).out + " toms, "
					+ a_transcriber.last_hits.count_of_voice ({DRUM_VOICE}.Hi_hat_closed).out + " hi-hat, " + a_transcriber.last_hits.count_of_voice ({DRUM_VOICE}.Crash).out + " cymbals) in "
					+ a_transcriber.last_seconds.out + " s (limit 5 s; the second run: front end " + a_transcriber.feature_seconds.out + " s, model " + a_transcriber.model_seconds.out + " s)")
			end
		end

	measure_strength (a_transcriber: DRUMS_TRANSCRIBER)
			-- Mark 11c.
		local
			l_twice: DRUMS_STEREO_AUDIO
			l_left, l_right: MANAGED_POINTER
			l_hits: DRUMS_HIT_LIST
			l_ratios: ARRAYED_LIST [REAL_64]
			l_length, l_middle: REAL_64
			i, k, n, l_first_count: INTEGER
			l_found: BOOLEAN
		do
			if attached mdb_stem ({STRING_32} "MusicDelta_Rock_MIX") as al_stem then
				n := al_stem.frames
				create l_twice.make (2 * n, 44_100)
				create l_left.share_from_pointer (l_twice.left, 2 * n * 4)
				create l_right.share_from_pointer (l_twice.right, 2 * n * 4)
				l_left.item.memory_copy (al_stem.left, n * 4)
				l_right.item.memory_copy (al_stem.right, n * 4)
				from i := 0 until i >= n loop
					l_left.put_real_32 (al_stem.item (i, 0) * {REAL_32} 0.25, (n + i) * 4)
					l_right.put_real_32 (al_stem.item (i, 1) * {REAL_32} 0.25, (n + i) * 4)
					i := i + 1
				end
				a_transcriber.transcribe (l_twice)
				l_hits := a_transcriber.last_hits
				l_length := n / 44_100
				create l_ratios.make (64)
				from i := 1 until i > l_hits.count loop
					if l_hits.voices [i] = {DRUM_VOICE}.Kick and l_hits.seconds [i] < l_length - 0.2 then
						l_first_count := l_first_count + 1
						l_found := False
						from k := i + 1 until k > l_hits.count or l_found loop
							if l_hits.voices [k] = {DRUM_VOICE}.Kick and then (l_hits.seconds [k] - l_length - l_hits.seconds [i]).abs <= 0.015 then
								l_ratios.extend (l_hits.velocities [k] / l_hits.velocities [i])
								l_found := True
							end
							k := k + 1
						end
					end
					i := i + 1
				end
				if l_ratios.is_empty then
					report_mark ("11c a quieter hit is a weaker hit", False, "no kick found in both halves (" + l_first_count.out + " in the first)")
				else
					l_middle := median (l_ratios)
					report_mark ("11c a quieter hit is a weaker hit", l_ratios.count * 2 >= l_first_count and l_middle >= 0.4 and l_middle <= 0.6,
						l_first_count.out + " kicks in the stem, " + l_ratios.count.out + " found again at a quarter of the level: the middle share of their strengths is "
						+ rounded_text (l_middle) + " (0.5 expected, 0.4 to 0.6 allowed)")
				end
			else
				report_skip ("11c a quieter hit is a weaker hit", "MusicDelta Rock's stem could not be made")
			end
		end

feature -- Pass mark 8: drums solo and muted

	test_float_wav_reader
			-- The stem reader: a float WAV read in pieces gives back exactly what was written; a 16-bit WAV, a file
			-- that is not audio and a missing file are refused with a reason.
		local
			l_buffer: AUDIO_FLOAT_BUFFER
			l_reader: DRUMS_FLOAT_WAV_READER
			l_target: MANAGED_POINTER
			l_got, l_total: INTEGER
		do
			l_buffer := fixtures.groove (48000, 2, 10_000)
			create l_reader.make
			l_reader.open (create {PATH}.make_from_string (fixtures.write_float (l_buffer, "reader.wav")))
			assert_true ("opened", l_reader.is_open)
			assert_integers_equal ("rate", 48000, l_reader.sample_rate)
			assert_integers_equal ("channels", 2, l_reader.channels)
			assert_integers_equal ("frames", 10_000, l_reader.frames)
			create l_target.make (10_000 * 8)
			from l_got := 1 until l_got = 0 loop
				l_got := l_reader.read (l_target, l_total * 8, (10_000 - l_total).min (4096))
				l_total := l_total + l_got
			end
			assert_integers_equal ("all read in pieces", 10_000, l_total)
			assert_false ("no error", l_reader.has_error)
			assert_integers_equal ("same bytes", -1, kernels.first_difference (l_target.item, l_buffer.data.item, 20_000).to_integer_32)
			l_reader.close
			l_reader.open (create {PATH}.make_from_string (fixtures.write_pcm16 (l_buffer, "reader16.wav")))
			assert_false ("16-bit refused", l_reader.is_open)
			assert_true ("16-bit reason", l_reader.last_error.has_substring ("float"))
			l_reader.open (create {PATH}.make_from_string (fixtures.write_text ("reader_text.wav", "Not audio at all.")))
			assert_false ("text refused", l_reader.is_open)
			l_reader.open (create {PATH}.make_from_string (fixtures.path_of ("no_such_reader.wav")))
			assert_false ("missing refused", l_reader.is_open)
			assert_true ("missing reason", not l_reader.last_error.is_empty)
		end

	test_stem_rate_check
			-- A stem counts only at its song's rate: one kept from step 3b (44.1 kHz) is made again for a 48 kHz song.
		local
			l_analyzer: DRUMS_ANALYZER
			l_song, l_same, l_other, l_missing: PATH
		do
			create l_analyzer.make
			create l_song.make_from_string (fixtures.write_float (fixtures.groove (48000, 2, 4800), "rate_song.wav"))
			create l_same.make_from_string (fixtures.write_float (fixtures.groove (48000, 2, 4800), "rate_stem_48.wav"))
			create l_other.make_from_string (fixtures.write_float (fixtures.groove (44100, 2, 4410), "rate_stem_44.wav"))
			create l_missing.make_from_string ("testing_tmp/no_such_stem.wav")
			assert_true ("a stem at the song's rate counts", l_analyzer.is_stem_current (l_song, l_same))
			assert_false ("a 44.1 kHz stem for a 48 kHz song does not", l_analyzer.is_stem_current (l_song, l_other))
			assert_false ("no stem file does not", l_analyzer.is_stem_current (l_song, l_missing))
		end

	test_stem_reading
			-- 8a: the worker reads a 240-second song's stem a piece per turn, each step (the opening and every piece) within
			-- half the output's 100-millisecond lead, so playback never waits on it. 8b: a 10-millisecond block with the stem
			-- riding along (drums muted) costs no more than the limit of 6b. The song and the stem are two files, as in the app:
			-- read through a second handle on the file the song was loaded from (which the platform decoder keeps open),
			-- pieces took 6 ms each and up to 70 ms on Windows.
		local
			l_path, l_song: STRING
			l_buffer: AUDIO_FLOAT_BUFFER
			l_control: separate DRUMS_PLAYER_CONTROL
			l_probe: separate DRUMS_MEMORY_PROBE
			l_worker: DRUMS_TEST_WORKER
			l_start, l_open, l_total, l_median: REAL_64
			l_turns, i: INTEGER
			l_times: ARRAYED_LIST [REAL_64]
		do
			l_buffer := fixtures.groove (44100, 2, 44100 * 240)
			l_song := fixtures.write_float (l_buffer, "song240.wav")
			l_path := fixtures.write_float (l_buffer, "stem240.wav")
			create l_control.make
			create l_probe.make
			create l_worker.make
			wire (l_worker, l_control, l_probe)
			l_worker.load_now (l_song)
			assert_true ("worker loaded", l_worker.is_loaded)
			l_start := kernels.now_seconds
			l_worker.attach_stem_now (l_path)
			l_open := kernels.now_seconds - l_start
			assert_true ("reading", l_worker.is_reading_stem)
			from until not l_worker.is_reading_stem or l_turns > 5000 loop
				l_worker.turn
				l_turns := l_turns + 1
			end
			l_total := kernels.now_seconds - l_start
			report_mark ("8a the stem of a 240 s song read a piece per turn", l_worker.has_stem and l_open <= 0.05 and l_worker.longest_stem_piece_seconds <= 0.05,
				"attached " + l_worker.has_stem.out + " after " + l_worker.stem_pieces.out + " pieces in " + l_turns.out + " turns; opening " + (l_open * 1000.0).out + " ms, longest piece "
				+ (l_worker.longest_stem_piece_seconds * 1000.0).out + " ms (limit 50 ms each, half the 100 ms lead); " + l_total.out + " s in all")
			l_worker.set_drums_mode_now ({DRUMS_PLAYER_CONTROL}.Drums_muted)
			create l_times.make (300)
			from i := 1 until i > 300 loop
				l_times.extend (l_worker.time_block (441))
				i := i + 1
			end
			l_median := median (l_times)
			report_mark ("8b render, mix and convert of 10 ms with the stem (drums muted)", l_median <= 0.0002,
				"median " + (l_median * 1000.0).out + " ms over 300 blocks (limit 0.2 ms, as 6b); worst " + (maximum (l_times) * 1000.0).out + " ms")
		end

	test_drums_modes
			-- 8c: the worker plays a song with its stem and switches all, solo, muted and all again while playing at 75 percent:
			-- the output equals the stretched player switched at the same frames, bit for bit (every frame there, the ramp
			-- the only change). 8d: with a stem that is exactly the drums, drums muted leaves exactly the rest of the song.
		local
			l_drums, l_band, l_mix: AUDIO_FLOAT_BUFFER
			l_song_path, l_stem_path, l_rest_path: STRING
			l_session: DRUMS_SESSION
			l_song, l_stem, l_rest: DRUMS_SONG
			l_reference: DRUMS_STRETCHED_PLAYER
			l_plain: STRETCH_PLAYER
			l_reference_pcm, l_recorded, l_muted, l_other: MANAGED_POINTER
			l_switches: ARRAYED_LIST [INTEGER]
			l_modes: ARRAY [INTEGER]
			l_total, l_done, i, l_frames: INTEGER
			l_first: INTEGER_64
			l_ready, l_ok: BOOLEAN
			l_worst: REAL_64
		do
			l_frames := 44100 * 12
			l_drums := fixtures.groove (44100, 2, l_frames)
			l_band := band (44100, l_frames)
			l_mix := mixed (l_drums, l_band, 0.5, 0.3)
			l_song_path := fixtures.write_float (l_mix, "modes_song.wav")
			l_stem_path := fixtures.write_float (mixed (l_drums, l_band, 0.5, 0.0), "modes_stem.wav")
			l_rest_path := fixtures.write_float (mixed (l_drums, l_band, 0.0, 0.3), "modes_rest.wav")
			create l_session.make
			l_session.client.load (l_song_path)
			l_session.client.set_speed (75)
			l_session.client.set_count_in (0, True, 0.0)
			assert_true ("song loaded", l_session.wait_for_song (1, 20.0) and l_session.client.is_loaded)
			l_session.client.attach_stem (l_stem_path, l_session.client.song_serial)
			l_ready := wait_for_stem (l_session, 10.0)
			assert_true ("stem ready", l_ready)
			l_session.client.play
			create l_switches.make (3)
			l_modes := << {DRUMS_PLAYER_CONTROL}.Drums_solo, {DRUMS_PLAYER_CONTROL}.Drums_muted, {DRUMS_PLAYER_CONTROL}.Drums_all >>
			l_ok := True
			from i := 1 until i > 3 loop
				l_ok := l_ok and l_session.advance_to ((i * 80000 - 40000).to_integer_64, 2205, 4410)
				l_switches.extend (switch_mode (l_session, l_modes [i]))
				i := i + 1
			end
			l_total := 280000
			l_ok := l_ok and l_session.advance_to (l_total.to_integer_64, 2205, 4410)
			create l_recorded.make (l_total * 4)
			l_session.copy_recorded (l_recorded.item, 0, l_total)
				-- the reference: the stretched player with the stem, switched at the same frames
			create l_song.make
			l_song.load (l_song_path)
			create l_stem.make
			l_stem.load (l_stem_path)
			create l_reference.make (l_song.source)
			l_reference.attach_stem (l_stem.source)
			l_reference.set_speed (0.75)
			create l_reference_pcm.make (l_total * 4)
			from i := 1 until i > 3 loop
				render_into (l_reference, l_switches [i] - l_done, 2, l_reference_pcm, l_done)
				l_done := l_switches [i]
				l_reference.set_drums_mode (l_modes [i])
				i := i + 1
			end
			render_into (l_reference, l_total - l_done, 2, l_reference_pcm, l_done)
			l_first := kernels.first_difference (l_recorded.item, l_reference_pcm.item, l_total.to_integer_64 * 2)
			report_mark ("8c drums solo, muted and all again while playing, without a gap", l_ok and l_first = -1 and l_session.recorded_frames >= l_total and l_switches [1] < l_switches [2] and l_switches [2] < l_switches [3],
				"switched at output frames " + l_switches [1].out + ", " + l_switches [2].out + " and " + l_switches [3].out + " at 75 percent; " + l_total.out
				+ " frames equal the stretched player switched at the same frames, first differing sample " + l_first.out + " (-1 means none); underruns " + l_session.client.underrun_count.out)
			l_session.finish.do_nothing
				-- 8d: the song less the stem against the rest stretched in lockstep
			create l_reference.make (l_song.source)
			l_reference.attach_stem (l_stem.source)
			l_reference.set_speed (0.75)
			l_reference.set_drums_mode ({DRUMS_PLAYER_CONTROL}.Drums_muted)
			create l_rest.make
			l_rest.load (l_rest_path)
			create l_plain.make (l_song.source)
			l_plain.set_mix (0.0, 1.0)
			l_plain.set_companion (l_rest.source)
			l_plain.set_speed (0.75)
			create l_muted.make (200000 * 8)
			create l_other.make (200000 * 8)
			l_reference.render (l_muted.item, 200000)
			l_plain.render (l_other.item, 200000)
			from i := 0 until i >= 400000 loop
				if i >= 441 * 2 then
					l_worst := l_worst.max ((l_muted.read_real_32 (i * 4) - l_other.read_real_32 (i * 4)).abs)
				end
				i := i + 1
			end
			report_mark ("8d drums muted leaves the rest of the song", l_worst <= 1.0e-5,
				"song (drums 0.5 + band 0.3) less its stem against the band alone, stretched in lockstep at 75 percent, 200,000 frames after the 10 ms ramp: largest difference " + l_worst.out + " (limit 1e-5)")
		end

	wait_for_stem (a_session: DRUMS_SESSION; a_seconds: REAL_64): BOOLEAN
			-- Wait until the worker says the stem is attached.
		local
			l_start: REAL_64
		do
			l_start := kernels.now_seconds
			from
				a_session.client.refresh
			until
				a_session.client.stem_state = {DRUMS_PLAYER_CONTROL}.Stem_ready or kernels.now_seconds - l_start > a_seconds
			loop
				sleeper.sleep (2_000_000)
				a_session.client.refresh
			end
			Result := a_session.client.stem_state = {DRUMS_PLAYER_CONTROL}.Stem_ready
		end

	switch_mode (a_session: DRUMS_SESSION; a_mode: INTEGER): INTEGER
			-- Ask for `a_mode' while the fake clock stands (the output is full, so the worker writes nothing more) and say
			-- at which output frame the worker switched: the frames written when it took the command.
		require
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		local
			l_start: REAL_64
			l_serial: INTEGER
		do
			a_session.client.set_drums_mode (a_mode)
			l_start := kernels.now_seconds
			from
				a_session.client.refresh
			until
				a_session.client.drums_mode = a_mode or kernels.now_seconds - l_start > 5.0
			loop
				sleeper.sleep (1_000_000)
				a_session.client.refresh
			end
			l_serial := a_session.client.status_serial
			a_session.wait_for_serial (l_serial + 2, 5.0).do_nothing
			a_session.client.refresh
			Result := a_session.client.written_frames.to_integer_32
		end

	band (a_rate, a_frames: INTEGER): AUDIO_FLOAT_BUFFER
			-- A stand-in for the rest of a band: 220 and 330 hertz, the right side at 0.9 of the left.
		local
			i: INTEGER
			l_t, l_value: REAL_64
			l_math: DOUBLE_MATH
		do
			create l_math
			create Result.make (a_frames, 2, a_rate)
			from i := 0 until i >= a_frames loop
				l_t := i / a_rate
				l_value := (l_math.sine (2.0 * l_math.Pi * 220.0 * l_t) + 0.5 * l_math.sine (2.0 * l_math.Pi * 330.0 * l_t)) / 1.5
				Result.data.put_real_32 (l_value.truncated_to_real, i * 8)
				Result.data.put_real_32 ((l_value * 0.9).truncated_to_real, i * 8 + 4)
				i := i + 1
			end
		end

	mixed (a_one, a_two: AUDIO_FLOAT_BUFFER; a_gain_one, a_gain_two: REAL_64): AUDIO_FLOAT_BUFFER
			-- `a_gain_one' times `a_one' plus `a_gain_two' times `a_two' (stereo, the same length and rate).
		require
			same_shape: a_one.frame_count = a_two.frame_count and a_one.channels = 2 and a_two.channels = 2
		local
			i: INTEGER
		do
			create Result.make (a_one.frame_count, 2, a_one.sample_rate)
			from i := 0 until i >= a_one.frame_count * 2 loop
				Result.data.put_real_32 ((a_gain_one * a_one.data.read_real_32 (i * 4) + a_gain_two * a_two.data.read_real_32 (i * 4)).truncated_to_real, i * 4)
				i := i + 1
			end
		end

feature -- Cleanup

	remove_fixtures
			-- Delete the temporary folder.
		do
			fixtures.remove
		end

feature {NONE} -- Helpers

	wire (a_worker: DRUMS_TEST_WORKER; a_control: separate DRUMS_PLAYER_CONTROL; a_probe: separate DRUMS_MEMORY_PROBE)
			-- Give a worker that is not run its control and probe.
		do
			a_worker.attach_control (a_control)
			a_worker.attach_probe (a_probe)
		end

	sleeper: EXECUTION_ENVIRONMENT
			-- For sleeping.
		once
			create Result
		end

	kernels: DRUMS_KERNELS
			-- For the loops and the clock.
		once
			create Result
		end

	fixtures: DRUMS_FIXTURES
			-- The temporary songs.
		once
			create Result.make ("testing_tmp")
		end

	Void_song: DRUMS_SONG
			-- A song that holds nothing, to let go of a big one.
		do
			create Result.make
		end

	raises (a_action: PROCEDURE): BOOLEAN
			-- Does `a_action' raise an exception (a broken contract)?
		local
			l_retried: BOOLEAN
		do
			if not l_retried then
				a_action.call (Void)
			else
				Result := True
			end
		rescue
			l_retried := True
			retry
		end

	median (a_values: ARRAYED_LIST [REAL_64]): REAL_64
			-- The middle value (the lower of the two middle ones for an even count).
		require
			not_empty: not a_values.is_empty
		local
			l_sorted: ARRAYED_LIST [REAL_64]
			i, j: INTEGER
			l_swap: REAL_64
		do
			create l_sorted.make (a_values.count)
			from i := 1 until i > a_values.count loop
				l_sorted.extend (a_values.i_th (i))
				i := i + 1
			end
			from i := 1 until i >= l_sorted.count loop
				from j := i + 1 until j > l_sorted.count loop
					if l_sorted.i_th (j) < l_sorted.i_th (i) then
						l_swap := l_sorted.i_th (i)
						l_sorted.put_i_th (l_sorted.i_th (j), i)
						l_sorted.put_i_th (l_swap, j)
					end
					j := j + 1
				end
				i := i + 1
			end
			Result := l_sorted.i_th ((l_sorted.count + 1) // 2)
		end

	maximum (a_values: ARRAYED_LIST [REAL_64]): REAL_64
			-- The largest value.
		require
			not_empty: not a_values.is_empty
		local
			i: INTEGER
		do
			Result := a_values.first
			from i := 2 until i > a_values.count loop
				Result := Result.max (a_values.i_th (i))
				i := i + 1
			end
		end

	render_into (a_player: DRUMS_BLOCK_PLAYER; a_frames, a_channels: INTEGER; a_target: MANAGED_POINTER; a_target_frame: INTEGER)
			-- Render `a_frames' from the player, convert them to 16 bits the way the worker does, and put them at `a_target_frame'.
		require
			frames_not_negative: a_frames >= 0
			fits: (a_target_frame + a_frames) * a_channels * 2 <= a_target.count
		local
			l_scratch: MANAGED_POINTER
			l_done, l_count: INTEGER
		do
			create l_scratch.make (4096 * a_channels * 4)
			from l_done := 0 until l_done >= a_frames loop
				l_count := (a_frames - l_done).min (4096)
				a_player.render (l_scratch.item, l_count)
				kernels.float_to_pcm16 (l_scratch.item, l_count.to_integer_64 * a_channels, a_target.item + (a_target_frame + l_done) * a_channels * 2)
				l_done := l_done + l_count
			end
		end

	verdict (a_ok: BOOLEAN): STRING
			-- PASS or FAIL.
		do
			if a_ok then
				Result := "PASS"
			else
				Result := "FAIL"
			end
		end

	first_difference_frame (a_one, a_other: MANAGED_POINTER; a_frames: INTEGER): INTEGER_64
			-- The first frame at which two stereo 16-bit arrays differ, or -1 when they are equal over `a_frames'.
		local
			l_sample: INTEGER_64
		do
			l_sample := kernels.first_difference (a_one.item, a_other.item, a_frames.to_integer_64 * 2)
			if l_sample < 0 then
				Result := -1
			else
				Result := l_sample // 2
			end
		end

	ref_faded (a_pcm: MANAGED_POINTER; a_frame, a_step, a_length: INTEGER): INTEGER
			-- The reference sample (left channel) at `a_frame' with a linear fade from 1 to 0 over `a_length' frames, `a_step' frames in.
		do
			Result := (a_pcm.read_integer_16 (a_frame * 4) * (1.0 - a_step / a_length) + 0.5).floor
		end

	mp3_fixture_path: STRING
			-- Where simple_audio's MP3 fixture is, or an empty string.
		local
			l_candidates: ARRAYED_LIST [STRING]
			l_root: detachable STRING_32
			i: INTEGER
			l_file: RAW_FILE
		do
			create Result.make_empty
			create l_candidates.make (6)
			l_candidates.extend ("../simple_audio/testing/fixtures/tone_440_2s.mp3")
			l_candidates.extend ("../../simple_audio/testing/fixtures/tone_440_2s.mp3")
			l_candidates.extend ("../../../simple_audio/testing/fixtures/tone_440_2s.mp3")
			l_root := (create {EXECUTION_ENVIRONMENT}).item ("SIMPLE_EIFFEL")
			if attached l_root as al_root and then not al_root.is_empty then
				l_candidates.extend (al_root.to_string_8 + "/simple_audio/testing/fixtures/tone_440_2s.mp3")
			end
			l_candidates.extend ("D:/prod/simple_audio/testing/fixtures/tone_440_2s.mp3")
			l_candidates.extend ("/mnt/d/prod/simple_audio/testing/fixtures/tone_440_2s.mp3")
			from i := 1 until i > l_candidates.count or not Result.is_empty loop
				create l_file.make_with_name (l_candidates.i_th (i))
				if l_file.exists then
					Result := l_candidates.i_th (i)
				end
				i := i + 1
			end
		end

end
