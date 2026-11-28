note
	description: "[
		Spike S4 (simple_drums PLAN.md, 2026-11-28): beats and downbeats with Beat This! where
		Eiffel computes the model input and picks the peaks.

		Commands:
		  s4_beats mel <filterbank> <in.wav> <out_prefix>
		      decode, decimate, log-mel; writes <out_prefix>.sig22.bin and <out_prefix>.mel.bin
		  s4_beats melraw <filterbank> <in_sig22.bin> <out.mel.bin>
		      log-mel from a 22,050 Hz float32 signal file (for example the official soxr output)
		  s4_beats beats <plugin_dir> <model> <filterbank> <cache_dir|none> <runs> <out_dir> <in.wav>...
		      the whole pipeline on the GPU; writes <name>.beat.txt, <name>.down.txt (micro-frames),
		      <name>.beatlogit.bin, <name>.downlogit.bin
		  s4_beats drift <in.wav> <out.wav> <out_map.txt> <period_s> <amplitude> <block_s>
		      variable-speed copy through the S1 stretcher
	]"

class
	S4_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
		local
			l_command: STRING_8
		do
			create features.make
			if argument_count < 1 then
				usage
			else
				l_command := argument (1).to_string_8
				if l_command.same_string ("mel") and argument_count = 4 then
					command_mel (argument (2).to_string_8, argument (3).to_string_8, argument (4).to_string_8)
				elseif l_command.same_string ("melraw") and argument_count = 4 then
					command_melraw (argument (2).to_string_8, argument (3).to_string_8, argument (4).to_string_8)
				elseif l_command.same_string ("beats") and argument_count >= 8 then
					command_beats
				elseif l_command.same_string ("drift") and argument_count = 7 then
					command_drift
				else
					usage
				end
			end
		end

feature -- Commands

	usage
		do
			print ("usage: s4_beats mel|melraw|beats|drift ... (see the class note)%N")
		end

	command_mel (a_filterbank, a_wav, a_prefix: STRING_8)
			-- Features of a WAV file, with the Eiffel decimator.
		local
			l_audio: S4_AUDIO_IN
			l_sig, l_mel: MANAGED_POINTER
			l_n22, l_frames: INTEGER
			l_t0: REAL_64
		do
			features.load_filterbank (a_filterbank)
			create l_audio.make_from_file (a_wav)
			if not features.is_ready then
				print ("S4: cannot read filterbank " + a_filterbank + "%N")
			elseif not l_audio.is_loaded or l_audio.samples < 4096 then
				print ("S4: decode failed: " + l_audio.last_error + "%N")
			else
				l_n22 := features.decimated_count (l_audio.samples)
				l_frames := features.frame_count (l_n22)
				create l_sig.make (l_n22 * 4)
				create l_mel.make (l_frames * 128 * 4)
				l_t0 := now_seconds
				features.decimate (l_audio.data, l_audio.samples, l_sig)
				print ("S4: decimate " + (now_seconds - l_t0).out + " s, " + l_audio.samples.out + " -> " + l_n22.out + " samples%N")
				l_t0 := now_seconds
				features.log_mel (l_sig, l_n22, l_mel)
				print ("S4: log-mel " + (now_seconds - l_t0).out + " s, " + l_frames.out + " frames%N")
				write_bytes (a_prefix + ".sig22.bin", l_sig, l_n22 * 4)
				write_bytes (a_prefix + ".mel.bin", l_mel, l_frames * 128 * 4)
			end
		end

	command_melraw (a_filterbank, a_sig, a_out: STRING_8)
			-- Features from a 22,050 Hz float32 file.
		local
			l_sig, l_mel: MANAGED_POINTER
			l_file: RAW_FILE
			l_n22, l_frames: INTEGER
			l_t0: REAL_64
		do
			features.load_filterbank (a_filterbank)
			create l_file.make_with_name (a_sig)
			if features.is_ready and l_file.exists and then l_file.count > 4096 then
				l_n22 := l_file.count // 4
				create l_sig.make (l_n22 * 4)
				l_file.open_read
				l_file.read_to_managed_pointer (l_sig, 0, l_n22 * 4)
				l_file.close
				l_frames := features.frame_count (l_n22)
				create l_mel.make (l_frames * 128 * 4)
				l_t0 := now_seconds
				features.log_mel (l_sig, l_n22, l_mel)
				print ("S4: log-mel from file " + (now_seconds - l_t0).out + " s, " + l_n22.out + " samples, " + l_frames.out + " frames%N")
				write_bytes (a_out, l_mel, l_frames * 128 * 4)
			else
				print ("S4: cannot read the filterbank or " + a_sig + "%N")
			end
		end

	command_beats
			-- The whole pipeline on every input, `runs' times each.
		local
			l_cache: STRING_8
			l_runs, i: INTEGER
			l_tracker: S4_TRACKER
			l_failed: BOOLEAN
		do
			l_cache := argument (5).to_string_8
			if l_cache.same_string ("none") then
				l_cache := ""
			end
			l_runs := argument (6).to_integer.max (1)
			features.load_filterbank (argument (4).to_string_8)
			if not features.is_ready then
				print ("S4: cannot read filterbank " + argument (4).to_string_8 + "%N")
			else
				create l_tracker.make
				l_tracker.open (argument (2).to_string_8, argument (3).to_string_8, l_cache)
				if l_tracker.is_open then
					print ("S4: session built in " + l_tracker.load_seconds.out + " s (NvTensorRTRTXExecutionProvider, processor fallback disabled, cache dir '" + l_cache + "')%N")
					from
						i := 8
					until
						i > argument_count or l_failed
					loop
						l_failed := not process_file (l_tracker, argument (i).to_string_8, argument (7).to_string_8, l_runs)
						i := i + 1
					end
					l_tracker.close
				else
					print ("S4: OPEN FAILED: " + l_tracker.last_error + "%N")
					l_failed := True
				end
			end
			if l_failed then
				print ("S4: FAILED%N")
			else
				print ("S4: DONE%N")
			end
		end

	command_drift
			-- Variable-speed copy of a WAV file.
		local
			l_drift: S4_DRIFT
			l_t0: REAL_64
		do
			create l_drift.make
			l_t0 := now_seconds
			if l_drift.drift (argument (2).to_string_8, argument (3).to_string_8, argument (4).to_string_8,
				argument (5).to_real_64, argument (6).to_real_64, argument (7).to_real_64) then
				print ("S4: drift wrote " + argument (3).to_string_8 + " in " + (now_seconds - l_t0).out + " s, " + l_drift.blocks.out
					+ " blocks, speed " + l_drift.min_speed.out + " to " + l_drift.max_speed.out + "%N")
			else
				print ("S4: DRIFT FAILED: " + l_drift.last_error + "%N")
			end
		end

feature -- Operations

	process_file (a_tracker: S4_TRACKER; a_input, a_out_dir: STRING_8; a_runs: INTEGER): BOOLEAN
			-- Run the pipeline `a_runs' times on `a_input'; write the last result; True when all went well.
		require
			open: a_tracker.is_open
			runs_positive: a_runs >= 1
		local
			l_audio: S4_AUDIO_IN
			l_sig, l_mel, l_beat, l_down: MANAGED_POINTER
			l_name, l_line: STRING_8
			l_n22, l_frames, r, l_slash: INTEGER
			l_t0, l_decode, l_t_dec, l_t_mel, l_t_model, l_t_peaks, l_total: REAL_64
			l_peaks: S4_PEAKS
			l_beats, l_downs: detachable ARRAYED_LIST [REAL_64]
		do
			l_name := a_input.twin
			l_slash := l_name.last_index_of ('/', l_name.count)
			l_slash := l_slash.max (l_name.last_index_of ('\', l_name.count))
			if l_slash > 0 then
				l_name.keep_tail (l_name.count - l_slash)
			end
			if l_name.has_substring (".wav") then
				l_name.remove_tail (4)
			end
			l_t0 := now_seconds
			create l_audio.make_from_file (a_input)
			l_decode := now_seconds - l_t0
			if not l_audio.is_loaded or l_audio.samples < 4096 then
				print ("S4: " + l_name + " DECODE FAILED: " + l_audio.last_error + "%N")
			else
				l_n22 := features.decimated_count (l_audio.samples)
				l_frames := features.frame_count (l_n22)
				create l_sig.make (l_n22 * 4)
				create l_mel.make (l_frames * 128 * 4)
				create l_beat.make (l_frames * 4)
				create l_down.make (l_frames * 4)
				create l_peaks
				Result := True
				l_line := "S4: " + l_name + " samples " + l_audio.samples.out + " (" + (l_audio.samples / 44100.0).out + " s) decode " + l_decode.out + " s, runs (total, decimate, mel, model, peaks):"
				from
					r := 1
				until
					r > a_runs or not Result
				loop
					l_t0 := now_seconds
					features.decimate (l_audio.data, l_audio.samples, l_sig)
					l_t_dec := now_seconds - l_t0
					l_t0 := now_seconds
					features.log_mel (l_sig, l_n22, l_mel)
					l_t_mel := now_seconds - l_t0
					l_t0 := now_seconds
					a_tracker.frame_logits (l_mel, l_frames, l_beat, l_down)
					l_t_model := now_seconds - l_t0
					if a_tracker.is_open then
						l_t0 := now_seconds
						l_beats := l_peaks.to_seconds (l_peaks.peak_frames (l_beat, l_frames))
						l_downs := l_peaks.snap_downbeats (l_beats, l_peaks.to_seconds (l_peaks.peak_frames (l_down, l_frames)))
						l_t_peaks := now_seconds - l_t0
						l_total := l_t_dec + l_t_mel + l_t_model + l_t_peaks
						l_line.append (" (" + l_total.out + ", " + l_t_dec.out + ", " + l_t_mel.out + ", " + l_t_model.out + ", " + l_t_peaks.out + ")")
					else
						Result := False
						print ("S4: " + l_name + " MODEL FAILED: " + a_tracker.last_error + "%N")
					end
					r := r + 1
				end
				if Result and attached l_beats as al_beats and attached l_downs as al_downs then
					write_times (a_out_dir + "/" + l_name + ".beat.txt", al_beats)
					write_times (a_out_dir + "/" + l_name + ".down.txt", al_downs)
					write_bytes (a_out_dir + "/" + l_name + ".beatlogit.bin", l_beat, l_frames * 4)
					write_bytes (a_out_dir + "/" + l_name + ".downlogit.bin", l_down, l_frames * 4)
					print (l_line + "; windows " + a_tracker.last_windows.out + ", first window " + a_tracker.first_run_seconds.out
						+ " s, mel frames " + l_frames.out + ", beats " + al_beats.count.out + ", downbeats " + al_downs.count.out + "%N")
				end
			end
		end

feature {NONE} -- Implementation

	features: S4_FEATURES
			-- Decimator, STFT and mel projection.

	write_times (a_path: STRING_8; a_seconds: ARRAYED_LIST [REAL_64])
			-- One time per line, in seconds multiplied by 1,000,000 as a whole number (no formatting surprises).
		require
			path_given: not a_path.is_empty
		local
			l_file: PLAIN_TEXT_FILE
		do
			create l_file.make_create_read_write (a_path)
			across
				a_seconds as ic
			loop
				l_file.put_string ((ic.item * 1000000.0 + 0.5).truncated_to_integer_64.out)
				l_file.put_new_line
			end
			l_file.close
		end

	write_bytes (a_path: STRING_8; a_data: MANAGED_POINTER; a_count: INTEGER)
			-- Write `a_count' bytes of `a_data'.
		require
			path_given: not a_path.is_empty
			fits: a_data.count >= a_count
		local
			l_file: RAW_FILE
		do
			create l_file.make_create_read_write (a_path)
			l_file.put_managed_pointer (a_data, 0, a_count)
			l_file.close
		end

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
