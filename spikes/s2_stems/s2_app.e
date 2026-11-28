note
	description: "[
		Spike S2 (simple_drums PLAN.md, 2026-11-28): can Eiffel separate the drums from
		a whole song with the HT-Demucs drums model on the RTX GPU through the
		TensorRT-RTX plug-in, and how long does it take?

		Usage: s2_stems <plugin_dir> <model> <out_dir> <cache_dir|none> <runs> <input.wav>...
		Each input is decoded with AUDIO_DECODER, separated `runs' times, and the last
		stem is written as <out_dir>/<name>_drumstem.wav through AUDIO_BUFFER.
	]"

class
	S2_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
		local
			l_cache: STRING_8
			l_runs, i: INTEGER
			l_sep: S2_SEPARATOR
			l_failed: BOOLEAN
		do
			if argument_count < 6 then
				print ("usage: s2_stems <plugin_dir> <model> <out_dir> <cache_dir|none> <runs> <input.wav>...%N")
			else
				l_cache := argument (4).to_string_8
				if l_cache.same_string ("none") then
					l_cache := ""
				end
				l_runs := argument (5).to_integer
				create l_sep.make
				l_sep.open (argument (1).to_string_8, argument (2).to_string_8, l_cache)
				if l_sep.is_open then
					print ("S2: session built in " + l_sep.load_seconds.out + " s (NvTensorRTRTXExecutionProvider, processor fallback disabled, cache dir '" + l_cache + "')%N")
					from
						i := 6
					until
						i > argument_count or l_failed
					loop
						l_failed := not process (l_sep, argument (i).to_string_8, argument (3).to_string_8, l_runs.max (1))
						i := i + 1
					end
					l_sep.close
				else
					print ("S2: OPEN FAILED: " + l_sep.last_error + "%N")
					l_failed := True
				end
				if l_failed then
					print ("S2: FAILED%N")
				else
					print ("S2: DONE%N")
				end
			end
		end

feature -- Operations

	process (a_sep: S2_SEPARATOR; a_input, a_out_dir: STRING_8; a_runs: INTEGER): BOOLEAN
			-- Separate `a_input' `a_runs' times; write the stem; True when all went well.
		require
			open: a_sep.is_open
			runs_positive: a_runs >= 1
		local
			l_in, l_out: S2_PCM
			l_buffer: AUDIO_BUFFER
			l_name, l_line, l_path: STRING_8
			l_t0, l_decode, l_write: REAL_64
			r, l_slash: INTEGER
		do
			l_name := a_input.twin
			l_slash := l_name.last_index_of ('/', l_name.count)
			if l_slash > 0 then
				l_name.keep_tail (l_name.count - l_slash)
			end
			if l_name.has_substring (".wav") then
				l_name.remove_tail (4)
			end
			l_t0 := now_seconds
			create l_in.make_from_file (a_input)
			l_decode := now_seconds - l_t0
			if not l_in.is_loaded or l_in.frames = 0 then
				print ("S2: " + l_name + " DECODE FAILED: " + l_in.last_error + "%N")
			else
				create l_out.make (l_in.frames)
				Result := True
				l_line := "S2: " + l_name + " frames " + l_in.frames.out + " (" + (l_in.frames / 44100.0).out + " s) decode " + l_decode.out + " s, runs:"
				from
					r := 1
				until
					r > a_runs or not Result
				loop
					a_sep.extract_drums (l_in, l_out)
					if a_sep.is_open then
						l_line.append (" " + a_sep.last_seconds.out + " (model " + a_sep.last_run_seconds.out + ", first segment " + a_sep.first_segment_seconds.out + ", " + a_sep.last_segments.out + " segments)")
					else
						Result := False
						print ("S2: " + l_name + " SEPARATE FAILED: " + a_sep.last_error + "%N")
					end
					r := r + 1
				end
				if Result then
					l_t0 := now_seconds
					l_buffer := l_out.to_audio_buffer
					l_path := a_out_dir + "/" + l_name + "_drumstem.wav"
					Result := l_buffer.save_to_wav (l_path)
					l_write := now_seconds - l_t0
					print (l_line + "; stem peak " + l_out.peak.out + ", clamped samples " + l_out.clipped_samples.out + ", wav write " + l_write.out + " s, out frames " + l_out.frames.out + "%N")
					if not Result then
						print ("S2: WAV WRITE FAILED " + l_path + "%N")
					end
				end
			end
		end

feature {NONE} -- Clock

	now_seconds: REAL_64
			-- Seconds from the high-resolution counter.
		external
			"C inline use <windows.h>"
		alias
			"[
				LARGE_INTEGER f, t;
				QueryPerformanceFrequency(&f);
				QueryPerformanceCounter(&t);
				return (double)t.QuadPart / (double)f.QuadPart;
			]"
		end

end
