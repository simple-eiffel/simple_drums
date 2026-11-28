note
	description: "Spike S1 root: groove generator, WSOLA runs at 0.50/0.75/1.00, measurements a-e, WAV output."

class
	S1_ROOT

inherit
	ARGUMENTS
	DOUBLE_MATH

create
	make

feature {NONE} -- Initialization

	make
			-- Generate (or load) the input, stretch it at each speed, measure, print, write WAVs.
		local
			l_speeds: ARRAY [REAL_64]
			i: INTEGER
			l_ons: ARRAYED_LIST [INTEGER]
		do
			rate := 44100
			all_pass := True
			create analyzer
			create stretcher.make
			create in_left.make_filled (0.0, 1)
			create in_right.make_filled (0.0, 1)
			create in_mono.make_filled (0.0, 1)
			create in_onsets.make (1)
			bar_frames := 105840
			bars := 16
			if argument_count >= 1 then
				load_wav (argument (1))
			else
				generate_groove
			end
			if in_count > 0 then
				write_wav (in_left, in_right, in_count, "out/input.wav")
				create l_speeds.make_filled (1.0, 1, 3)
				l_speeds [1] := 0.5
				l_speeds [2] := 0.75
				l_speeds [3] := 1.0
				print ("simple_drums S1: WSOLA frame " + stretcher.frame_size.out + " hop " + stretcher.synth_hop.out
					+ " search +-" + stretcher.search_radius.out + " stride " + stretcher.correlation_stride.out
					+ " fade " + stretcher.fade_length.out + " pre-roll " + stretcher.pre_roll.out + "%N")
				print ("input frames " + in_count.out + " (" + fixed (in_count / rate, 3) + " s), rate " + rate.out + "%N")
				create in_mono.make_filled (0.0, in_count)
				from i := 0 until i >= in_count loop
					in_mono.put (0.5 * (in_left.item (i) + in_right.item (i)), i)
					i := i + 1
				end
				l_ons := analyzer.onsets (in_mono, in_count)
				in_onsets := l_ons
				in_rise := analyzer.mean_rise_ms (in_mono, in_count, rate, in_onsets)
				print ("input onsets " + in_onsets.count.out + ", mean rise " + fixed (in_rise, 3) + " ms%N")
				from i := 1 until i > 3 loop
					run_speed (l_speeds [i])
					i := i + 1
				end
				print ("summary: " + (if all_pass then "ALL MARKS PASS" else "SOME MARKS FAIL" end) + "%N")
			else
				print ("no input%N")
			end
		end

feature -- Data

	rate: INTEGER
			-- Sample rate of the input.

	bar_frames, bars: INTEGER
			-- Frames per bar and number of groove bars.

	in_left, in_right, in_mono: SPECIAL [REAL_64]
			-- Input channels and mono mix.

	in_count: INTEGER
			-- Input frames.

	in_onsets: ARRAYED_LIST [INTEGER]
			-- Attacks found in the input.

	in_rise: REAL_64
			-- Mean rise time of the input attacks in milliseconds.

	analyzer: S1_ANALYZER
			-- Measurement helper.

	stretcher: S1_STRETCHER
			-- The WSOLA engine.

	all_pass: BOOLEAN
			-- True while every mark so far passed.

	seed: INTEGER_64
			-- State of the noise generator.

feature -- Measurement

	run_speed (a_speed: REAL_64)
			-- Stretch at `a_speed', measure marks a-e, write the WAV.
		require
			speed_valid: a_speed > 0.0
		local
			l_t0, l_t1, l_secs, l_len_ms, l_hz, l_rise, l_expect_len: REAL_64
			l_mono: SPECIAL [REAL_64]
			l_ons: ARRAYED_LIST [INTEGER]
			i, l_bar_out, l_from, l_to: INTEGER
			l_a, l_b, l_c, l_d: BOOLEAN
			l_name: STRING
		do
			l_t0 := clock
			stretcher.stretch (in_left, in_right, in_count, a_speed, in_onsets)
			l_t1 := clock
			l_secs := l_t1 - l_t0
			create l_mono.make_filled (0.0, stretcher.out_count)
			from i := 0 until i >= stretcher.out_count loop
				l_mono.put (0.5 * (stretcher.out_left.item (i) + stretcher.out_right.item (i)), i)
				i := i + 1
			end
			l_expect_len := in_count / a_speed
			l_len_ms := ((stretcher.out_count - l_expect_len) / rate).abs * 1000.0
			l_a := l_len_ms <= 5.0
			l_ons := analyzer.onsets (l_mono, stretcher.out_count)
			l_c := l_ons.count = in_onsets.count
			l_rise := analyzer.mean_rise_ms (l_mono, stretcher.out_count, rate, l_ons)
			l_d := l_rise <= 1.5 * in_rise
			print ("--- speed " + fixed (a_speed, 2) + " ---%N")
			print ("a length: " + stretcher.out_count.out + " frames, error " + fixed (l_len_ms, 3) + " ms (limit 5): " + verdict (l_a) + "%N")
			if bars = 16 and in_count = 17 * bar_frames then
				l_bar_out := (bar_frames / a_speed).rounded
				l_from := stretcher.out_count - l_bar_out + l_bar_out // 4
				l_to := stretcher.out_count - l_bar_out // 4
				l_hz := analyzer.zero_crossing_hz (l_mono, l_from, l_to, rate)
				l_b := ((l_hz - 440.0) / 440.0).abs <= 0.01
				print ("b pitch: " + fixed (l_hz, 2) + " Hz (440 +-1 percent): " + verdict (l_b) + "%N")
			else
				l_b := True
				print ("b pitch: skipped (no 440 Hz bar in a loaded file)%N")
			end
			print ("c onsets: " + l_ons.count.out + " (input " + in_onsets.count.out + "): " + verdict (l_c) + "%N")
			print ("d rise: " + fixed (l_rise, 3) + " ms (input " + fixed (in_rise, 3) + ", limit " + fixed (1.5 * in_rise, 3) + "): " + verdict (l_d) + "%N")
			print ("e speed: " + fixed (l_secs, 3) + " s for " + fixed (stretcher.out_count / rate, 3) + " s of output audio, real-time factor "
				+ fixed (l_secs / (stretcher.out_count / rate), 4) + " (" + fixed ((stretcher.out_count / rate) / l_secs.max (0.0001), 1) + "x faster than real time)%N")
			if not (l_a and l_b and l_c and l_d) then
				all_pass := False
			end
			if (a_speed * 100.0).rounded < 100 then
				l_name := "out/speed_0" + (a_speed * 100.0).rounded.out + ".wav"
			else
				l_name := "out/speed_" + (a_speed * 100.0).rounded.out + ".wav"
			end
			write_wav (stretcher.out_left, stretcher.out_right, stretcher.out_count, l_name)
			print ("wrote " + l_name + "%N")
		end

	verdict (a_ok: BOOLEAN): STRING
			-- PASS or FAIL.
		do
			if a_ok then
				Result := "PASS"
			else
				Result := "FAIL"
			end
		ensure
			text: Result.same_string ("PASS") or Result.same_string ("FAIL")
		end

	fixed (a_value: REAL_64; a_decimals: INTEGER): STRING
			-- Non-negative `a_value' with `a_decimals' digits after the point.
		require
			decimals_valid: a_decimals >= 0 and a_decimals <= 6
		local
			l_scale, l_scaled: INTEGER_64
			l_frac: STRING
			i: INTEGER
		do
			l_scale := 1
			from i := 1 until i > a_decimals loop
				l_scale := l_scale * 10
				i := i + 1
			end
			l_scaled := (a_value.abs * l_scale).rounded_real_64.truncated_to_integer_64
			Result := (l_scaled // l_scale).out
			if a_decimals > 0 then
				l_frac := (l_scaled \\ l_scale).out
				from until l_frac.count >= a_decimals loop
					l_frac.prepend_character ('0')
				end
				Result.append_character ('.')
				Result.append (l_frac)
			end
		ensure
			not_empty: not Result.is_empty
		end

	clock: REAL_64
			-- Wall-clock seconds, millisecond resolution.
		local
			l_time: TIME
		do
			create l_time.make_now
			Result := l_time.hour * 3600.0 + l_time.minute * 60.0 + l_time.fine_second
		end

feature -- Input and output

	load_wav (a_path: STRING)
			-- Load a WAV file as the input.
		require
			path_not_empty: not a_path.is_empty
		local
			l_buf: AUDIO_BUFFER
			i: INTEGER
		do
			create l_buf.make_from_wav (a_path)
			if l_buf.is_valid and l_buf.frame_count > 0 then
				rate := l_buf.sample_rate
				in_count := l_buf.frame_count
				create in_left.make_filled (0.0, in_count)
				create in_right.make_filled (0.0, in_count)
				from i := 0 until i >= in_count loop
					in_left.put (l_buf.sample_at (i, 0), i)
					if l_buf.channels > 1 then
						in_right.put (l_buf.sample_at (i, 1), i)
					else
						in_right.put (in_left.item (i), i)
					end
					i := i + 1
				end
			else
				print ("could not load " + a_path + ": " + l_buf.last_error + "%N")
			end
		end

	write_wav (a_left, a_right: SPECIAL [REAL_64]; a_count: INTEGER; a_path: STRING)
			-- Write 16-bit stereo WAV through AUDIO_BUFFER.
		require
			count_fits: a_count > 0 and a_count <= a_left.count and a_count <= a_right.count
			path_not_empty: not a_path.is_empty
		local
			l_buf: AUDIO_BUFFER
			i: INTEGER
			l_ok: BOOLEAN
		do
			create l_buf.make (a_count, 2, 16)
			l_buf.set_sample_rate (rate)
			from i := 0 until i >= a_count loop
				l_buf.set_sample (i, 0, a_left.item (i).max (-1.0).min (1.0))
				l_buf.set_sample (i, 1, a_right.item (i).max (-1.0).min (1.0))
				i := i + 1
			end
			l_ok := l_buf.save_to_wav (a_path)
			if not l_ok then
				print ("WRITE FAILED: " + a_path + "%N")
			end
		end

feature -- Generator

	generate_groove
			-- 16 bars at 100 beats per minute plus one bar of 440 Hz.
		local
			l_bar, l_step, l_at, i, l_eighth: INTEGER
		do
			rate := 44100
			in_count := (bars + 1) * bar_frames
			create in_left.make_filled (0.0, in_count)
			create in_right.make_filled (0.0, in_count)
			seed := 12345
			l_eighth := bar_frames // 8
			from l_bar := 0 until l_bar >= bars loop
				from l_step := 0 until l_step >= 8 loop
					l_at := l_bar * bar_frames + l_step * l_eighth
					if l_step = 0 or l_step = 4 or l_step = 5 then
						add_kick (l_at)
					end
					if l_step = 2 or l_step = 6 then
						add_snare (l_at)
					end
					add_hat (l_at)
					l_step := l_step + 1
				end
				l_bar := l_bar + 1
			end
			from i := 0 until i >= bar_frames loop
				l_at := bars * bar_frames + i
				in_left.put (0.5 * sine (2.0 * Pi * 440.0 * i / rate) * (i / 221).min (1.0), l_at)
				in_right.put (in_left.item (l_at), l_at)
				i := i + 1
			end
		ensure
			count_set: in_count = (bars + 1) * bar_frames
		end

	noise: REAL_64
			-- Next white noise value in -1 .. 1.
		do
			seed := (seed * 1103515245 + 12345) \\ 2147483648
			Result := seed / 1073741824.0 - 1.0
		ensure
			in_range: Result >= -1.0 and Result <= 1.0
		end

	add_kick (a_at: INTEGER)
			-- Pitched sine sweep with fast decay, centered.
		require
			at_valid: a_at >= 0
		local
			i, l_len: INTEGER
			t, l_phase, l_v: REAL_64
		do
			l_len := (0.35 * rate).rounded
			from i := 0 until i >= l_len or else a_at + i >= in_count loop
				t := i / rate
				l_phase := l_phase + 2.0 * Pi * (50.0 + 110.0 * exp (- t / 0.03)) / rate
				l_v := 0.9 * exp (- t / 0.09) * sine (l_phase + 1.2)
				mix (a_at + i, l_v, l_v)
				i := i + 1
			end
		end

	add_snare (a_at: INTEGER)
			-- Noise burst plus 190 Hz tone, centered.
		require
			at_valid: a_at >= 0
		local
			i, l_len: INTEGER
			t, l_v: REAL_64
		do
			l_len := (0.25 * rate).rounded
			from i := 0 until i >= l_len or else a_at + i >= in_count loop
				t := i / rate
				l_v := 0.5 * noise * exp (- t / 0.05) + 0.4 * sine (2.0 * Pi * 190.0 * t) * exp (- t / 0.06)
				mix (a_at + i, l_v, l_v)
				i := i + 1
			end
		end

	add_hat (a_at: INTEGER)
			-- Closed hi-hat: differenced (high-passed) noise, short decay, panned left.
		require
			at_valid: a_at >= 0
		local
			i, l_len: INTEGER
			t, l_prev, l_cur, l_v: REAL_64
		do
			l_len := (0.06 * rate).rounded
			from i := 0 until i >= l_len or else a_at + i >= in_count loop
				t := i / rate
				l_cur := noise
				l_v := 0.25 * (l_cur - l_prev) * 0.5 * exp (- t / 0.012)
				l_prev := l_cur
				mix (a_at + i, l_v * 0.7, l_v)
				i := i + 1
			end
		end

	mix (a_at: INTEGER; a_left, a_right: REAL_64)
			-- Add into the input buffers, clamped.
		require
			at_valid: a_at >= 0 and a_at < in_count
		do
			in_left.put ((in_left.item (a_at) + a_left).max (-1.0).min (1.0), a_at)
			in_right.put ((in_right.item (a_at) + a_right).max (-1.0).min (1.0), a_at)
		end

end
