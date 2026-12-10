note
	description: "Test application for simple_drums: the core of step 1b and the score model of step 2b (no window)"
	author: "Larry Rix"

class
	TEST_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
			-- Run every test and print the verdict of every pass mark; with the argument `clock' run the clock study; with
			-- `only' and test names, run just those tests (to chase one mark).
		local
			i: INTEGER
		do
			create lib_tests
			create only_names.make (0)
			only_names.compare_objects
			if argument_count >= 1 and then argument (1).same_string ("clock") then
				lib_tests.study_clock
				lib_tests.remove_fixtures
			else
				if argument_count >= 2 and then argument (1).same_string ("only") then
					from i := 2 until i > argument_count loop
						if argument (i).is_valid_as_string_8 then
							only_names.extend (argument (i).to_string_8)
						end
						i := i + 1
					end
				end
				run_all
			end
		end

	run_all
			-- Every test, then the verdict of every pass mark.
		local
			i: INTEGER
		do
			print ("Running SIMPLE_DRUMS step 1b tests...%N%N")
			run_test (agent lib_tests.test_song_loading, "test_song_loading")
			run_test (agent lib_tests.test_peaks, "test_peaks")
			run_test (agent lib_tests.test_practice_state, "test_practice_state")
			run_test (agent lib_tests.test_worker_output_and_position, "test_worker_output_and_position")
			run_test (agent lib_tests.test_count_in, "test_count_in")
			run_test (agent lib_tests.test_smoothed_clock_bursts, "test_smoothed_clock_bursts")
			run_test (agent lib_tests.test_pause_resume, "test_pause_resume")
			run_test (agent lib_tests.test_command_latency, "test_command_latency")
			run_test (agent lib_tests.test_device_silence, "test_device_silence")
			run_test (agent lib_tests.test_speed, "test_speed")
			run_test (agent lib_tests.test_kit_download, "test_kit_download")
			run_test (agent lib_tests.test_model_download, "test_model_download")
			run_test (agent lib_tests.test_stems, "test_stems")
			run_test (agent lib_tests.test_beat_peaks, "test_beat_peaks")
			run_test (agent lib_tests.test_beat_grid, "test_beat_grid")
			run_test (agent lib_tests.test_beats, "test_beats")
			run_test (agent lib_tests.test_hit_peaks, "test_hit_peaks")
			run_test (agent lib_tests.test_hit_score, "test_hit_score")
			run_test (agent lib_tests.test_score_editing, "test_score_editing")
			run_test (agent lib_tests.test_analysis_cache, "test_analysis_cache")
			run_test (agent lib_tests.test_practice_grading, "test_practice_grading")
			run_test (agent lib_tests.test_kit_timing, "test_kit_timing")
			run_test (agent lib_tests.test_stem_file_for_hits, "test_stem_file_for_hits")
			run_test (agent lib_tests.test_transcription, "test_transcription")
			run_test (agent lib_tests.test_analyzer, "test_analyzer")
			run_test (agent lib_tests.test_stem_rate_check, "test_stem_rate_check")
			run_test (agent lib_tests.test_float_wav_reader, "test_float_wav_reader")
			run_test (agent lib_tests.test_stem_reading, "test_stem_reading")
			run_test (agent lib_tests.test_drums_modes, "test_drums_modes")
			run_test (agent score_tests.test_score_from_midi, "test_score_from_midi")
			run_test (agent score_tests.test_roland_and_general_midi_maps, "test_roland_and_general_midi_maps")
			run_test (agent score_tests.test_map_guess, "test_map_guess")
			run_test (agent score_tests.test_odd_meter, "test_odd_meter")
			run_test (agent score_tests.test_time_map_from_beats, "test_time_map_from_beats")
			run_test (agent score_tests.test_import_errors, "test_import_errors")
			run_test (agent score_tests.test_key_map_edit, "test_key_map_edit")
			run_test (agent score_tests.test_kit_reads, "test_kit_reads")
			run_test (agent score_tests.test_kit_errors, "test_kit_errors")
			run_test (agent score_tests.test_render_places_hits, "test_render_places_hits")
			run_test (agent score_tests.test_sampler_matches_render, "test_sampler_matches_render")
			run_test (agent score_tests.test_sampler_exact_at_half_speed, "test_sampler_exact_at_half_speed")
			run_test (agent score_tests.test_sampler_loop, "test_sampler_loop")
			run_test (agent score_tests.test_performance_text, "test_performance_text")
			run_test (agent score_tests.test_worker_plays_performance, "test_worker_plays_performance")
			run_test (agent score_tests.test_kit_install, "test_kit_install")
			run_test (agent score_tests.test_kit_install_refuses_bad_zips, "test_kit_install_refuses_bad_zips")
			run_test (agent score_tests.test_models_manifest, "test_models_manifest")
			run_test (agent score_tests.test_file_download_refuses, "test_file_download_refuses")
			run_test (agent score_tests.test_stem_overlap_add, "test_stem_overlap_add")
			run_test (agent score_tests.test_stereo_audio_read, "test_stereo_audio_read")
			run_test (agent score_tests.test_gpu_plugin_manifest, "test_gpu_plugin_manifest")
			run_test (agent score_tests.test_nitro_max_map, "test_nitro_max_map")
			run_test (agent score_tests.test_sticking_groove, "test_sticking_groove")
			run_test (agent score_tests.test_sticking_fill, "test_sticking_fill")
			run_test (agent score_tests.test_sticking_pairs_and_fast_hats, "test_sticking_pairs_and_fast_hats")
			run_test (agent score_tests.test_sticking_real_performance, "test_sticking_real_performance")
			run_test (agent score_tests.test_sticking_family_down_the_toms, "test_sticking_family_down_the_toms")
			run_test (agent score_tests.test_sticking_family_up_the_toms_leads_left, "test_sticking_family_up_the_toms_leads_left")
			run_test (agent score_tests.test_sticking_user_choices_kept, "test_sticking_user_choices_kept")
			run_test (agent score_tests.test_sticking_families_in_a_real_performance, "test_sticking_families_in_a_real_performance")
			run_test (agent score_tests.test_bar_lines_for_loops, "test_bar_lines_for_loops")
			run_test (agent score_tests.test_midi_export_round_trip, "test_midi_export_round_trip")
			run_test (agent score_tests.test_musicxml_export, "test_musicxml_export")
			run_test (agent score_tests.test_musicxml_export_real_performance, "test_musicxml_export_real_performance")
			run_test (agent score_tests.test_musicxml_import_kit_chart, "test_musicxml_import_kit_chart")
			run_test (agent score_tests.test_musicxml_import_lilypond_percussion, "test_musicxml_import_lilypond_percussion")
			run_test (agent score_tests.test_musicxml_round_trip, "test_musicxml_round_trip")
			run_test (agent score_tests.test_notation_groove, "test_notation_groove")
			run_test (agent score_tests.test_notation_rhythms, "test_notation_rhythms")
			run_test (agent score_tests.test_notation_triplets, "test_notation_triplets")
			run_test (agent score_tests.test_notation_odd_meter_and_real_performance, "test_notation_odd_meter_and_real_performance")
			lib_tests.remove_fixtures
			print ("%N========================%N")
			print ("Results: " + passed.out + " passed, " + failed.out + " failed%N")
			print ("Pass marks: " + lib_tests.mark_passes.out + " PASS, " + lib_tests.mark_failures.count.out + " FAIL, " + lib_tests.mark_skipped.count.out + " SKIPPED%N")
			from i := 1 until i > lib_tests.mark_failures.count loop
				print ("  FAIL " + lib_tests.mark_failures.i_th (i) + "%N")
				i := i + 1
			end
			from i := 1 until i > lib_tests.mark_skipped.count loop
				print ("  SKIPPED " + lib_tests.mark_skipped.i_th (i) + "%N")
				i := i + 1
			end
			if failed > 0 or lib_tests.mark_failures.count > 0 then
				print ("TESTS FAILED%N")
			else
				print ("ALL TESTS PASSED%N")
			end
		end

feature {NONE} -- Test infrastructure

	lib_tests: LIB_TESTS
			-- The tests (they keep the pass-mark tally).

	score_tests: SCORE_TESTS
			-- The score model's tests (step 2b).
		attribute
			create Result
		end

	run_test (a_test: PROCEDURE; a_name: STRING)
			-- Run a single test.
		local
			l_failed: BOOLEAN
		do
			if not l_failed and (only_names.is_empty or else only_names.has (a_name)) then
				print ("[RUN ] " + a_name + "%N")
				a_test.call (Void)
				passed := passed + 1
				print ("[PASS] " + a_name + "%N")
			end
		rescue
			l_failed := True
			failed := failed + 1
			print ("[FAIL] " + a_name + "%N")
			if attached (create {EXCEPTION_MANAGER}).last_exception as al_e then
				if attached al_e.description as al_why then
					print ("       why: " + al_why.to_string_8 + "%N")
				end
				if attached al_e.trace as al_trace then
					print (al_trace.to_string_8 + "%N")
				end
			end
			retry
		end

	passed: INTEGER
	failed: INTEGER

	only_names: ARRAYED_LIST [STRING]
			-- The tests to run, when the argument `only' names some; empty runs them all.

end
