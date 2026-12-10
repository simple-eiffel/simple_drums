note
	description: "[
		The practice window (steps 1c and 1d): a waveform with the play cursor and the A-B loop band,
		the transport and speed controls, and the keys; for a video file, its picture above the
		waveform, following the sound. The audio runs on its own SCOOP processor (DRUMS_AUDIO_WORKER);
		this window talks to it only through DRUMS_PLAYER_CLIENT. The video decodes on processors of
		its own (simple_video's VIDEO_FEED_CLIENT), told each paint which moment the loudspeaker is
		playing; a loop's start is the video's return point, so a jump back shows at once. A
		15-millisecond timer copies the status in and redraws.

		Keys (the waveform has the focus): Space play or pause; [ and ] put A and B at the cursor;
		minus and plus five percent slower and faster; Up the next rung of the ladder (50, 60 ... 100);
		L loop on or off; Escape forget the loop; Home back to the start (or to A); Left and Right
		five seconds back and on; T tap the tempo; C the count-in (0, 2, 4, 8 clicks);
		Control+O (Command+O) open. Mouse: click the waveform to move the cursor, drag on it to make a loop; click the video to play or pause.
		Open a song with the button, Control+O, or by dropping a file on the window.

		The drum part (step 2d): a MIDI file with the same name beside the song (song.mp3 and
		song.mid) shows as lanes above the waveform (below the picture for a video), held to the same
		moment. Opening the MIDI file opens the song beside it. The key map is General MIDI, or
		Roland V-Drums when the file uses the hi-hat edge keys. Beside the lanes, the kit view (step 2g)
		shows Larry's kit being played, sticks and feet; V (or the View button) switches between kit and
		lanes, kit, and lanes.

		A MIDI file with no song beside it (step 2e) is played through the recorded kit (the folder named by
		SIMPLE_DRUMS_KIT, kits/big_rusty beside the program, the kit downloaded into the user's data folder,
		or test_media/kits_built/big_rusty while developing; with none of them, the worker downloads the kit
		on first use): written as a performance to the temporary folder and opened like a song, with its lanes.
	]"
	author: "Larry Rix"

class
	DRUMS_WINDOW

inherit
	DRUMS_KERNELS

create
	make

feature {NONE} -- Initialization

	make (a_application: GUI_APPLICATION)
			-- Build the window and start the audio worker.
		require
			available: a_application.is_available
		local
			l_worker: separate DRUMS_AUDIO_WORKER
			l_analyzer: separate DRUMS_ANALYZER
			l_bar, l_stack: GUI_STACK
			l_area: GUI_RECTANGLE
			l_width, l_height: INTEGER
			l_platform: PLATFORM
		do
			application := a_application
			create control.make
			create l_worker.make
			launch (l_worker, control)
			worker := l_worker
			create client.make (control)
			create analysis_control.make
			create l_analyzer.make
			launch_analyzer (l_analyzer, analysis_control)
			create analysis.make (analysis_control)
			create shown_analysis_note.make_empty
			create video.make
			create state.make (1.0)
			create song_path.make_empty
			create song_title.make_empty
			create shown_error.make_empty
			create snapshot_path.make_empty
			create frames_folder.make_empty
			create frame_list.make_empty
			create l_platform
			if l_platform.is_windows then
				font_family := "Segoe UI"
			else
				font_family := "Sans"
			end
			song_tempo := 0.0
			create lane_view.make (font_family)
			create kit_view.make (font_family)
			create notation_view.make (font_family)
			view_mode := View_both
			if attached (create {EXECUTION_ENVIRONMENT}).item ("SIMPLE_DRUMS_VIEW") as al_view and then al_view.is_integer
				and then al_view.to_integer >= View_both and then al_view.to_integer <= View_notation
			then
					-- The view to start in: 1 kit and lanes, 2 kit, 3 lanes, 4 kit and notation, 5 notation
				view_mode := al_view.to_integer
			end
			create score_path.make_empty
			create score_note.make_empty

				-- Larry, 2026-11-29: "this needs proper appropriate room": most of the screen. Made at
				-- that size, not resized before showing (set_size before the window opens trips
				-- simple_gui's resize_surface `fits' check on Windows).
			l_width := Window_width
			l_height := Window_height
			if a_application.monitors.valid_index (a_application.monitors.primary_index) then
				l_area := a_application.monitors.work_area (a_application.monitors.primary_index)
				l_width := (l_area.width * 0.88).rounded.max (Window_width)
				l_height := (l_area.height * 0.88).rounded.max (Window_height)
			end
			create window.make ("simple_drums", l_width, l_height)
			create canvas.make (Window_width - 20, Window_height - 110)
			create open_button.make ({STRING_32} "Open%/8230/")
			create play_button.make ("Play")
			create start_button.make ("Start")
			create slower_button.make ({STRING_32} "%/8722/")
			create speed_label.make ("100%%")
			create faster_button.make ("+")
			create ladder_button.make ("Ladder")
			create set_a_button.make ("A")
			create set_b_button.make ("B")
			create loop_button.make ("Loop off")
			create clear_button.make ("Clear")
			create count_button.make ("Count 4")
			create tap_button.make ("Tap")
			create drums_button.make (drums_text ({DRUMS_PLAYER_CONTROL}.Drums_all))
			create view_button.make (view_name)
			create sticking_button.make ("Sticking")
			create notes_button.make ({STRING_32} "Notes%/8230/")
			create undo_button.make ("Undo")
			create export_button.make ({STRING_32} "Export%/8230/")
			create chooser_rows.make (10)
			create status_label.make ("Open a song: the Open button, Control+O, or drop a file here.")

			create l_bar.make_horizontal
			l_bar.set_spacing (4)
			l_bar.extend (open_button)
			l_bar.extend (play_button)
			l_bar.extend (start_button)
			l_bar.extend (slower_button)
			l_bar.extend_aligned (speed_label, l_bar.Align_center)
			l_bar.extend (faster_button)
			l_bar.extend (ladder_button)
			l_bar.extend (set_a_button)
			l_bar.extend (set_b_button)
			l_bar.extend (loop_button)
			l_bar.extend (clear_button)
			l_bar.extend (count_button)
			l_bar.extend (tap_button)
			l_bar.extend (drums_button)
			l_bar.extend (view_button)
			l_bar.extend (sticking_button)
			l_bar.extend (notes_button)
			l_bar.extend (undo_button)
			l_bar.extend (export_button)
			create l_stack.make_vertical
			l_stack.set_spacing (6)
			l_stack.extend (l_bar)
			l_stack.extend_stretching (canvas)
			l_stack.extend (status_label)
			window.set_content (l_stack)

			open_button.set_tooltip ("Open a song (Control+O)")
			play_button.set_tooltip ("Play or pause (Space)")
			start_button.set_tooltip ("Back to the start, or to A when a loop is set (Home)")
			slower_button.set_tooltip ("Five percent slower (minus)")
			faster_button.set_tooltip ("Five percent faster (plus)")
			ladder_button.set_tooltip ("The next rung of the ladder 50, 60, 70, 80, 90, 100 (Up)")
			set_a_button.set_tooltip ("Put the loop start at the bar line nearest the cursor ([)")
			set_b_button.set_tooltip ("Put the loop end at the bar line nearest the cursor (])")
			notes_button.set_tooltip ("Write out the drums of a recording as notes. Asks once to accept the license of the model that finds them, which is for non-commercial use (N)")
			undo_button.set_tooltip ("Take back the last change to the drum part (Control+Z). In the lanes: click a hit, then Page Up or Page Down for another drum, comma or period for weaker or stronger, Delete to remove it; Shift+click a lane to add a hit")
			export_button.set_tooltip ("Save the drum part, with its sticking, as MusicXML for notation programs, or as MIDI (E)")
			loop_button.set_tooltip ("Turn the loop on or off (L)")
			clear_button.set_tooltip ("Forget the loop (Escape)")
			count_button.set_tooltip ("Clicks before each pass of the loop: 0, 2, 4 or 8 (C)")
			tap_button.set_tooltip ("Tap along with the beat to set the count-in tempo (T)")
			drums_button.set_tooltip ("Hear the whole song, the drums alone, or the song without its drums, once the drums are separated (D)")
			view_button.set_tooltip ("Show the drum part as the kit and lanes, the kit and notation, notation, lanes, or the kit (V)")
			sticking_button.set_tooltip ("Choose how the fill at the cursor is played: singles, doubles, paradiddles, either hand leading (S). Click an R or L to change one hit")
			canvas.set_accessible_label ("Waveform: click to move the cursor, drag to make a loop")

			open_button.click_actions.extend (agent on_open)
			play_button.click_actions.extend (agent on_toggle)
			start_button.click_actions.extend (agent on_to_start)
			slower_button.click_actions.extend (agent on_slower)
			faster_button.click_actions.extend (agent on_faster)
			ladder_button.click_actions.extend (agent on_ladder)
			set_a_button.click_actions.extend (agent on_set_a)
			set_b_button.click_actions.extend (agent on_set_b)
			loop_button.click_actions.extend (agent on_toggle_loop)
			clear_button.click_actions.extend (agent on_clear_loop)
			count_button.click_actions.extend (agent on_count_in)
			tap_button.click_actions.extend (agent on_tap)
			drums_button.click_actions.extend (agent on_drums)
			view_button.click_actions.extend (agent on_view)
			sticking_button.click_actions.extend (agent on_sticking)
			notes_button.click_actions.extend (agent on_notes)
			undo_button.click_actions.extend (agent on_undo)
			export_button.click_actions.extend (agent on_export)
			canvas.key_actions.extend (agent on_key)
			canvas.pointer_actions.extend (agent on_pointer)
			canvas.resize_actions.extend (agent on_resize)
			l_stack.file_drop_actions.extend (agent on_drop)
			canvas.file_drop_actions.extend (agent on_drop)
			window.close_requested_actions.extend (agent on_close)
			window.add_shortcut ("primary+O", agent on_open)
			window.add_shortcut ("primary+Z", agent on_undo)
			update_controls
		ensure
			nothing_loaded: not is_song_shown
		end

feature -- Access

	window: GUI_WINDOW
			-- The window.

	client: DRUMS_PLAYER_CLIENT
			-- The player, as this processor sees it.

	state: PRACTICE_STATE
			-- Speed, loop, count-in and tapped tempo.

	is_song_shown: BOOLEAN
			-- Is a loaded song in the window?

	loop_on: BOOLEAN
			-- Is the loop in effect (it needs both A and B)?

	song_tempo: REAL_64
			-- Tapped tempo of the song at full speed, in beats per minute; 0 when not tapped.

feature -- Operations

	show
			-- Show the window and start the status timer.
		do
			window.show
			canvas.focus
			timer := application.every (Timer_ms, agent on_tick)
			redraw
		end

	open_file (a_path: READABLE_STRING_GENERAL)
			-- Open `a_path': a song (with its drum part when a MIDI file of the same name lies
			-- beside it), or a MIDI file (with the song of the same name beside it).
		require
			path_given: not a_path.is_empty
		do
			if has_extension (a_path.to_string_32, Part_extensions) then
				if attached companion (a_path.to_string_32, Song_extensions) as al_song then
					open_song (al_song)
				else
					play_score (a_path.to_string_32)
				end
			else
				open_song (a_path)
			end
		end

	open_song (a_path: READABLE_STRING_GENERAL)
			-- Ask the worker to load `a_path', and read the drum part beside it.
		require
			path_given: not a_path.is_empty
		do
			song_path := a_path.to_string_32
			song_title := file_name_of (song_path)
			hand_stem.wipe_out
			is_hand_part := False
			read_score
			forget_video_surface
			if is_video_file (song_path) then
				video.open (song_path)
				has_video := True
			elseif has_video then
				video.close
				has_video := False
			end
			video_width := 0
			video_height := 0
			client.set_peak_buckets (Peak_buckets)
			client.load (song_path)
			awaited_serial := client.song_serial + 1
			is_loading := True
			status_label.set_text ({STRING_32} "Loading " + song_title + {STRING_32} "%/8230/")
		ensure
			loading: is_loading
		end

	record_frames (a_folder: READABLE_STRING_GENERAL)
			-- In snapshot mode, also save every drawn view as a numbered PNG in `a_folder', with frames.txt
			-- (an ffmpeg concat list giving each frame's real duration).
		require
			named: not a_folder.is_empty
		do
			frames_folder := a_folder.to_string_32
			create frame_list.make (4096)
		end

	start_snapshot (a_png: READABLE_STRING_GENERAL; a_seconds, a_loop_seconds: REAL_64; a_speed: INTEGER)
			-- After the next song loads, loop `a_loop_seconds' (0: 15 percent of the song) from a quarter of the
			-- way in at `a_speed' percent, play for `a_seconds', save the waveform view as `a_png', and close.
		require
			named: not a_png.is_empty
			positive: a_seconds > 0.0
			loop_not_negative: a_loop_seconds >= 0.0
			speed_valid: state.is_valid_speed (a_speed)
		do
			snapshot_path := a_png.to_string_32
			snapshot_seconds := a_seconds
			snapshot_loop_seconds := a_loop_seconds
			snapshot_speed := a_speed
		end

feature {NONE} -- Events: buttons and keys

	on_open
			-- Choose a file and open it.
		do
			if attached application.dialogs.open_file ("Open a song", {ARRAY [READABLE_STRING_GENERAL]} <<"mp3", "wav", "flac", "m4a", "aac", "ogg", "aif", "aiff", "wma", "mp4", "m4v", "mov", "mid", "midi", "musicxml", "xml">>) as al_path then
				open_file (al_path.name)
			end
			canvas.focus
		end

	on_drop (a_paths: ARRAYED_LIST [PATH])
			-- Open the first file dropped on the window.
		do
			if not a_paths.is_empty then
				open_file (a_paths.first.name)
			end
			canvas.focus
		end

	on_toggle
			-- Play or pause.
		do
			if is_song_shown then
				client.toggle
			end
			canvas.focus
		end

	on_to_start
			-- Back to the start, or to A when the loop is on.
		do
			if is_song_shown then
				if loop_on then
					client.seek (state.loop_a)
				else
					client.seek (0.0)
				end
			end
			canvas.focus
		end

	on_slower
			-- Five percent slower.
		do
			if is_song_shown then
				state.slower
				client.set_speed (state.speed_percent)
				update_controls
			end
			canvas.focus
		end

	on_faster
			-- Five percent faster.
		do
			if is_song_shown then
				state.faster
				client.set_speed (state.speed_percent)
				update_controls
			end
			canvas.focus
		end

	on_ladder
			-- The next rung of the ladder.
		do
			if is_song_shown then
				state.climb_ladder
				client.set_speed (state.speed_percent)
				update_controls
			end
			canvas.focus
		end

	on_set_a
			-- Loop start at the cursor; a B too close or before it is forgotten.
		local
			l_at: REAL_64
		do
			if is_song_shown then
				l_at := loop_point (cursor_seconds, False)
				if state.has_loop_b and then not state.is_valid_loop (l_at, state.loop_b) then
					state.clear_loop
				end
				state.set_loop_a (l_at)
				loop_on := state.has_loop
				apply_loop
			end
			canvas.focus
		end

	on_set_b
			-- Loop end at the cursor; an A too close or after it is forgotten.
		local
			l_at: REAL_64
		do
			if is_song_shown then
				l_at := loop_point (cursor_seconds, False)
				if state.has_loop_a and then l_at <= state.loop_a and then attached score as al_score and then al_score.bar_count > 0 then
						-- B on A's own bar line: the end of that bar
					l_at := al_score.bar_line_after (state.loop_a).min (state.duration)
				end
				if state.has_loop_a and then not state.is_valid_loop (state.loop_a, l_at) then
					state.clear_loop
				end
				state.set_loop_b (l_at)
				loop_on := state.has_loop
				apply_loop
			end
			canvas.focus
		end

	on_toggle_loop
			-- Loop on or off, keeping A and B.
		do
			if is_song_shown and state.has_loop then
				loop_on := not loop_on
				apply_loop
				if loop_on and not client.is_playing then
					client.seek (state.loop_a)
				end
			end
			canvas.focus
		end

	on_clear_loop
			-- Forget A and B.
		do
			if is_song_shown then
				state.clear_loop
				loop_on := False
				apply_loop
			end
			canvas.focus
		end

	on_count_in
			-- Next count-in choice: 0, 2, 4, 8 clicks.
		do
			inspect state.count_in_beats
			when 0 then
				state.set_count_in_beats (2)
			when 2 then
				state.set_count_in_beats (4)
			when 4 then
				state.set_count_in_beats (8)
			else
				state.set_count_in_beats (0)
			end
			apply_count_in
			canvas.focus
		end

	on_tap
			-- One tap of the tempo, heard at the current speed.
		do
			state.tap (now_seconds)
			if state.has_tempo then
				song_tempo := (state.tempo_bpm * 100.0 / state.speed_percent).max (20.0).min (400.0)
				apply_count_in
			end
			update_controls
			canvas.focus
		end

	on_drums
			-- The next of: the whole song, the drums alone, the song without its drums (step 3c).
		local
			l_next: INTEGER
		do
			if not is_song_shown then
				status_label.set_text ("Open a song first.")
			elseif song_path.ends_with ({DRUMS_AUDIO_WORKER}.Performance_extension) then
				status_label.set_text ("A drum part from a score is all drums: solo and mute are for recordings.")
			elseif client.stem_state /= {DRUMS_PLAYER_CONTROL}.Stem_ready then
				status_label.set_text ("The drums are not separated yet: solo and mute come when they are.")
			else
				l_next := (chosen_drums_mode + 1) \\ 3
				chosen_drums_mode := l_next
				client.set_drums_mode (l_next)
				drums_button.set_text (drums_text (l_next))
				status_label.set_text (drums_note (l_next))
			end
			canvas.focus
		end

	drums_text (a_mode: INTEGER): STRING_32
			-- The button's words for `a_mode'.
		do
			if a_mode = {DRUMS_PLAYER_CONTROL}.Drums_solo then
				Result := {STRING_32} "Drums: solo"
			elseif a_mode = {DRUMS_PLAYER_CONTROL}.Drums_muted then
				Result := {STRING_32} "Drums: muted"
			else
				Result := {STRING_32} "Drums: all"
			end
		end

	drums_note (a_mode: INTEGER): STRING_32
			-- What is heard in `a_mode', for the status line.
		do
			if a_mode = {DRUMS_PLAYER_CONTROL}.Drums_solo then
				Result := {STRING_32} "The drums alone."
			elseif a_mode = {DRUMS_PLAYER_CONTROL}.Drums_muted then
				Result := {STRING_32} "The song without its drums: play them yourself."
			else
				Result := {STRING_32} "The whole song."
			end
		end

	on_key (a_code: INTEGER; a_character: CHARACTER_32; a_modifiers: INTEGER)
			-- A key on the waveform.
		do
			if a_code = Key_escape and is_choosing then
				is_choosing := False
				redraw
			elseif a_code = Key_escape and selected_hit > 0 then
				select_hit (0)
			elseif a_code = Key_escape then
				on_clear_loop
			elseif (a_code = Key_delete or a_code = Key_backspace) and selected_hit > 0 then
				edit_selected (Edit_remove)
			elseif a_code = Key_page_up and selected_hit > 0 then
				edit_selected (Edit_drum_up)
			elseif a_code = Key_page_down and selected_hit > 0 then
				edit_selected (Edit_drum_down)
			elseif (a_character = ',' or a_character = '<') and selected_hit > 0 then
				edit_selected (Edit_weaker)
			elseif (a_character = '.' or a_character = '>') and selected_hit > 0 then
				edit_selected (Edit_stronger)
			elseif a_code = Key_home then
				on_to_start
			elseif a_code = Key_left then
				nudge (-Nudge_seconds)
			elseif a_code = Key_right then
				nudge (Nudge_seconds)
			elseif a_code = Key_up then
				on_ladder
			elseif a_code = Key_pad_minus then
				on_slower
			elseif a_code = Key_pad_plus then
				on_faster
			elseif a_modifiers \\ 2 = 0 and (a_modifiers // 2) \\ 2 = 0 then
					-- no shift is fine for these, but not with control (Control+O is the window's)
				inspect a_character
				when ' ' then
					on_toggle
				when '[' then
					on_set_a
				when ']' then
					on_set_b
				when '-', '_' then
					on_slower
				when '+', '=' then
					on_faster
				when 'l', 'L' then
					on_toggle_loop
				when 't', 'T' then
					on_tap
				when 'd', 'D' then
					on_drums
				when 'c', 'C' then
					on_count_in
				when 'v', 'V' then
					on_view
				when 's', 'S' then
					on_sticking
				when 'e', 'E' then
					on_export
				when 'n', 'N' then
					on_notes
				when '0' .. '9' then
					if is_choosing then
						pick_sticking (a_character.code - ('0').code)
					end
				else
				end
			elseif (a_modifiers // 2) \\ 2 = 0 then
				inspect a_character
				when '+' then
					on_faster
				when '{' then
					on_set_a
				when '}' then
					on_set_b
				when 'L' then
					on_toggle_loop
				when 'T' then
					on_tap
				when 'D' then
					on_drums
				when 'C' then
					on_count_in
				else
				end
			end
		end

	on_pointer (a_kind, a_x, a_y, a_button, a_modifiers: INTEGER)
			-- Click to move the cursor; drag to make a loop.
		local
			l_a, l_b: REAL_64
		do
			if is_song_shown then
				inspect a_kind
				when 1 then
					if a_button = 1 and (a_y * canvas.scale) < wave_top (canvas.pixel_height, canvas.scale) then
							-- on the drum part: a row of the chooser, an R or L, or else play or pause
						canvas.focus
						click_part (a_x * canvas.scale, a_y * canvas.scale, a_modifiers \\ 2 = 1)
					elseif a_button = 1 then
						canvas.focus
						is_pressing := True
						is_dragging := False
						press_x := a_x
						drag_x := a_x
					end
				when 3 then
					if is_pressing then
						drag_x := a_x
						if (drag_x - press_x).abs >= Drag_threshold then
							is_dragging := True
						end
						redraw
					end
				when 2 then
					if is_pressing then
						is_pressing := False
						if is_dragging then
							is_dragging := False
							l_a := loop_point (seconds_at (press_x.min (a_x)), a_modifiers \\ 2 = 1)
							l_b := loop_point (seconds_at (press_x.max (a_x)), a_modifiers \\ 2 = 1)
							if l_b <= l_a and a_modifiers \\ 2 = 0 and then attached score as al_score and then al_score.bar_count > 0 then
									-- A short drag inside one bar: that bar
								l_a := al_score.bar (al_score.bar_at_seconds (seconds_at (press_x.min (a_x)).max (0.0))).start_seconds
								l_b := al_score.bar_line_after (l_a).min (state.duration)
							end
							if state.is_valid_loop (l_a, l_b) then
								state.clear_loop
								state.set_loop_a (l_a)
								state.set_loop_b (l_b)
								loop_on := True
								apply_loop
								if attached score as al_score and then al_score.bar_count > 0 and a_modifiers \\ 2 = 0 then
									status_label.set_text ({STRING_32} "Loop: bars " + al_score.bar (al_score.bar_at_seconds (l_a)).number.out + {STRING_32} " to "
										+ al_score.bar (al_score.bar_at_seconds ((l_b - 0.001).max (0.0))).number.out + {STRING_32} " (snapped to bar lines; hold Shift while dragging to loop any stretch)")
								end
								if not client.is_playing then
									client.seek (l_a)
								end
							end
						else
							client.seek (seconds_at (a_x))
						end
						redraw
					end
				else
				end
			end
		end

	on_resize (a_width, a_height: INTEGER)
			-- The canvas changed size: the waveform layers are drawn again.
		do
			forget_layers
			redraw
		end

	on_close
			-- Stop the worker, then close.
		do
			if attached timer as al_timer then
				al_timer.cancel
			end
			client.quit
			analysis.quit
			video.stop
			forget_layers
			forget_video_surface
			window.close
		end

feature {NONE} -- Events: the timer

	on_tick
			-- Copy the worker's status in; take a new song; update the controls; redraw.
		do
			client.refresh
			if client.song_serial /= shown_serial then
				shown_serial := client.song_serial
				take_song
			end
			if is_loading and client.song_serial >= awaited_serial then
				is_loading := False
			end
			if is_loading and then not client.loading_note.same_string (shown_note) then
				shown_note := client.loading_note.twin
				status_label.set_text (loading_text)
			end
			if not client.last_error.is_empty and then not client.last_error.same_string (shown_error) then
				shown_error := client.last_error.twin
				status_label.set_text ({STRING_32} "Problem: " + shown_error)
			end
			update_analysis
			update_video
			update_controls
			redraw
			if not snapshot_path.is_empty then
				step_snapshot
			end
		end

	update_analysis
			-- Show what the analyzer is doing while it works on this song, then how it went (step 3b). When
			-- its beats come (step 3d) and no drum part lies beside the song, make the bars from them.
		local
			l_grid: DRUMS_BEAT_GRID
		do
			analysis.refresh
			if analysis.request_serial > 0 and not is_loading then
				if analysis.has_current_beats and analysis.beats_serial /= gridded_serial and score_path.is_empty and client.is_loaded and not is_score_edited
					and not song_path.ends_with ({DRUMS_AUDIO_WORKER}.Performance_extension)
				then
					gridded_serial := analysis.beats_serial
					create l_grid.make (analysis.beats, analysis.downbeats, client.duration)
					if l_grid.is_usable then
						score := l_grid.new_score (song_title)
						if attached score as al_score then
							score_note := {STRING_32} "; " + al_score.bar_count.out + {STRING_32} " bars from its beats"
						end
						status_label.set_text (song_status + {STRING_32} " Loops snap to the bars.")
					end
				end
				if analysis.has_current_hits and analysis.hits_serial /= noted_serial and analysis.hits_serial = gridded_serial
					and score_path.is_empty and client.is_loaded and not is_score_edited
				then
						-- the hits of the song whose beats made the bars (step 3e): the same bars, with the hits in them
					noted_serial := analysis.hits_serial
					if analysis.hits.count > 0 then
						create l_grid.make (analysis.beats, analysis.downbeats, client.duration)
						if l_grid.is_usable then
							score := l_grid.new_score_with_hits (song_title, analysis.hits)
							if attached score as al_score then
								score_note := {STRING_32} "; drum part: " + al_score.hit_count.out + {STRING_32} " hits in " + al_score.bar_count.out + {STRING_32} " bars, found in the recording"
							end
							hits_note := {STRING_32} " Its drums are written out as notes."
						end
					elseif analysis.is_license_needed then
						hits_note := {STRING_32} " N: write out its drums as notes."
					elseif not analysis.hit_error.is_empty then
						hits_note := {STRING_32} " Its drums could not be written out as notes: " + analysis.hit_error
					else
						hits_note := {STRING_32} " No drum hits were found in it."
					end
				end
				if not analysis.status_note.is_empty and then not analysis.status_note.same_string (shown_analysis_note) then
					shown_analysis_note := analysis.status_note.twin
					status_label.set_text (shown_analysis_note + {STRING_32} "%/8230/")
				end
				if analysis.is_current and analysis.done_serial /= shown_analysis_serial then
					shown_analysis_serial := analysis.done_serial
					shown_analysis_note.wipe_out
					if not analysis.last_error.is_empty then
						status_label.set_text ({STRING_32} "The drums could not be separated: " + analysis.last_error)
					elseif analysis.seconds = 0.0 then
						status_label.set_text (song_status + {STRING_32} " Drums separated. D: drums alone or muted." + hits_note)
					elseif analysis.is_on_gpu then
						status_label.set_text (song_status + {STRING_32} " Drums separated in " + seconds_text (analysis.seconds) + {STRING_32} " on the graphics card. D: drums alone or muted." + hits_note)
					else
						status_label.set_text (song_status + {STRING_32} " Drums separated in " + seconds_text (analysis.seconds) + {STRING_32} ". D: drums alone or muted." + hits_note)
					end
					hits_note.wipe_out
				end
				if analysis.is_current and analysis.last_error.is_empty and not analysis.stem_path.is_empty
					and analysis.done_serial /= attached_stem_serial and client.is_loaded and client.song_serial >= 1
				then
						-- the stem of the song shown: the worker plays it beside the song (and ignores it if another song came in)
					attached_stem_serial := analysis.done_serial
					client.attach_stem (analysis.stem_path, client.song_serial)
					hand_stem := analysis.stem_path.twin
					show_hand_part
				end
			end
		end

	song_status: STRING_32
			-- The song's name, length, rate, channels and drum part.
		do
			Result := song_title + {STRING_32} ": " + time_text (client.duration) + ", " + client.sample_rate.out + " Hz, " + channel_text (client.song_channels) + score_note + {STRING_32} ". Space plays."
		end

	seconds_text (a_seconds: REAL_64): STRING_32
			-- `a_seconds' to a tenth: "2.3 seconds" (whole tenths, so no "0.90000000000000002").
		require
			not_negative: a_seconds >= 0.0
		local
			l_tenths: INTEGER
		do
			l_tenths := (a_seconds * 10).rounded
			Result := (l_tenths // 10).out.to_string_32 + {STRING_32} "." + (l_tenths \\ 10).out + {STRING_32} " seconds"
		end

	update_video
			-- Tell the video the moment the loudspeaker is playing; take its picture when it is a new one.
		do
			if has_video then
				video.show (shown_position)
				if video.picture_changed then
					take_picture
				end
				if video.has_error and not video_error_shown then
					video_error_shown := True
					status_label.set_text ({STRING_32} "Video problem: " + video.last_error)
				end
			end
		end

	take_picture
			-- Copy the video's picture into `video_surface'.
		local
			l_surface: CAIRO_SURFACE
			l_row, y: INTEGER
		do
			if video.has_picture then
				if attached video_surface as al_old and then (al_old.width /= video.picture_width or al_old.height /= video.picture_height) then
					forget_video_surface
				end
				if video_surface = Void then
					create l_surface.make (video.picture_width, video.picture_height)
					video_surface := l_surface
				end
				if attached video_surface as al_surface then
					al_surface.flush.do_nothing
					l_row := video.picture_width * 4
					if al_surface.stride = l_row then
						al_surface.data.memory_copy (video.picture.item, video.picture.count)
					else
						from y := 0 until y >= video.picture_height loop
							(al_surface.data + y * al_surface.stride).memory_copy (video.picture.item + y * l_row, l_row)
							y := y + 1
						end
					end
					al_surface.mark_dirty.do_nothing
				end
			end
		end

	forget_video_surface
			-- Free the picture's surface.
		do
			if attached video_surface as al_surface then
				al_surface.destroy
			end
			video_surface := Void
		ensure
			gone: video_surface = Void
		end

	is_video_file (a_path: STRING_32): BOOLEAN
			-- Does `a_path' name a video file (by its extension)?
		do
			Result := has_extension (a_path, Video_extensions)
		end

	has_extension (a_path: STRING_32; a_extensions: ARRAY [STRING_32]): BOOLEAN
			-- Does `a_path' end in one of `a_extensions' (with or without the dot, any case)?
		local
			l_dot: INTEGER
			l_extension: STRING_32
		do
			l_dot := a_path.last_index_of ('.', a_path.count)
			if l_dot > 0 then
				l_extension := a_path.substring (l_dot + 1, a_path.count).as_lower
				Result := across a_extensions as ic some l_extension.same_string (ic) or ({STRING_32} "." + l_extension).same_string (ic) end
			end
		end

	companion (a_path: STRING_32; a_extensions: ARRAY [STRING_32]): detachable STRING_32
			-- A file beside `a_path' with the same name and one of `a_extensions' (lower or
			-- upper case), if there is one.
		local
			l_dot: INTEGER
			l_stem, l_try: STRING_32
		do
			l_dot := a_path.last_index_of ('.', a_path.count)
			if l_dot > 1 then
				l_stem := a_path.head (l_dot - 1)
				across a_extensions as ic until Result /= Void loop
					l_try := l_stem + ic
					if (create {RAW_FILE}.make_with_name (l_try)).exists then
						Result := l_try
					else
						l_try := l_stem + ic.as_upper
						if (create {RAW_FILE}.make_with_name (l_try)).exists then
							Result := l_try
						end
					end
				end
			end
		end

	play_score (a_midi: STRING_32)
			-- Play the drum part file `a_midi' (MIDI or MusicXML) through the recorded kit: write its performance
			-- (DRUM_PERFORMANCE) to the temporary folder and open that like a song, keeping the score for the views.
			-- The worker reads the kit and mixes its samples live, exact at any speed.
		local
			l_performance: DRUM_PERFORMANCE
			l_path, l_folder: PATH
			l_title: STRING_32
		do
			if attached imported_score (a_midi) as al_score then
				l_folder := kit_folder
				create l_performance.make_from_score (al_score, l_folder.name)
				l_title := file_name_of (a_midi)
				l_path := render_folder.extended (l_title + {DRUMS_AUDIO_WORKER}.Performance_extension)
				l_performance.save (l_path.name)
				if l_performance.has_error then
					status_label.set_text (l_performance.last_error)
				else
					open_song (l_path.name)
					song_title := l_title
					score := al_score
					score_path := a_midi
					score_note := {STRING_32} "; drum part: " + al_score.hit_count.out + {STRING_32} " hits in " + al_score.bar_count.out
						+ {STRING_32} " bars (" + import_note + {STRING_32} "), played on " + kit_name
					score_sticking := import_sticking.twin
				end
			else
				status_label.set_text ({STRING_32} "The drum part did not open: " + import_error)
			end
		end

	kit_folder: PATH
			-- The first of `kit_folders' holding a simple_drums kit, and `kit_name' its name. When none does, the
			-- downloaded kit's home (DRUM_KIT_DOWNLOAD): the worker fetches the kit there first. Only kit.txt's
			-- first lines are read here: the worker reads the samples.
		local
			l_file: PLAIN_TEXT_FILE
			l_line: STRING_8
			l_found: detachable PATH
		do
			across kit_folders as ic until l_found /= Void loop
				create l_file.make_with_path (ic.extended ("kit.txt"))
				if l_file.exists and then l_file.is_readable then
					l_file.open_read
					l_file.read_line
					l_line := l_file.last_string.twin
					l_line.adjust
					if l_line.same_string ("simple_drums kit 1") then
						l_found := ic
						kit_name := {STRING_32} "the kit in " + ic.name
						from until l_file.end_of_file loop
							l_file.read_line
							l_line := l_file.last_string.twin
							l_line.adjust
							if l_line.starts_with ("name ") then
								kit_name := {UTF_CONVERTER}.utf_8_string_8_to_string_32 (l_line.substring (6, l_line.count))
							end
						end
					end
					l_file.close
				end
			end
			if attached l_found as al_found then
				Result := al_found
			else
				Result := (create {DRUM_KIT_DOWNLOAD}.make).home
				kit_name := {DRUM_KIT_DOWNLOAD}.Kit_name
			end
		ensure
			named: not kit_name.is_empty
		end

	kit_folders: ARRAYED_LIST [PATH]
			-- Where a kit may be, in order: SIMPLE_DRUMS_KIT, kits/big_rusty beside the program, the downloaded
			-- kit's home in the user's data folder, and test_media/kits_built/big_rusty under the working folder.
		local
			l_environment: EXECUTION_ENVIRONMENT
		do
			create Result.make (4)
			create l_environment
			if attached l_environment.item ("SIMPLE_DRUMS_KIT") as al_named and then not al_named.is_empty then
				Result.extend (create {PATH}.make_from_string (al_named))
			end
			if attached (create {PATH}.make_from_string (l_environment.arguments.command_name)).parent as al_program then
				Result.extend (al_program.extended ("kits").extended ("big_rusty"))
			end
			Result.extend ((create {DRUM_KIT_DOWNLOAD}.make).home)
			Result.extend (l_environment.current_working_path.extended ("test_media").extended ("kits_built").extended ("big_rusty"))
		end

	render_folder: PATH
			-- Where rendered scores go: simple_drums in the temporary folder.
		local
			l_folder: DIRECTORY
		do
			if attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
				Result := al_temp.extended ("simple_drums")
			else
				Result := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("simple_drums_renders")
			end
			create l_folder.make_with_path (Result)
			if not l_folder.exists then
				l_folder.recursive_create_dir
			end
		end

	read_score
			-- Read the drum part beside the song, if there is one.
		do
			score := Void
			score_path.wipe_out
			score_note.wipe_out
			score_sticking.wipe_out
			if attached companion (song_path, Part_extensions) as al_part then
				if attached imported_score (al_part) as al_score then
					score := al_score
					score_path := al_part
					score_sticking := import_sticking.twin
					score_note := {STRING_32} "; drum part: " + al_score.hit_count.out + {STRING_32} " hits in "
						+ al_score.bar_count.out + {STRING_32} " bars (" + import_note + {STRING_32} ")"
				else
					score_note := {STRING_32} "; the drum part did not open: " + import_error
				end
			end
		end

	imported_score (a_path: STRING_32): detachable DRUM_SCORE
			-- The drum part in `a_path': MusicXML for .musicxml or .xml, else MIDI with the keys
			-- `DRUM_MIDI_IMPORT.map_for' picks. `import_note' says how it was read, `import_error'
			-- why it was not, `import_sticking' the chart's own sticking.
		local
			l_midi: DRUM_MIDI_IMPORT
			l_xml: DRUM_MUSICXML_IMPORT
		do
			create import_sticking.make_empty
			create import_note.make_empty
			if has_extension (a_path, Musicxml_extensions) then
				create l_xml.make
				l_xml.import_file (a_path)
				Result := l_xml.last_score
				import_error := l_xml.last_error.twin
				import_sticking := l_xml.sticking_text.twin
				import_note := {STRING_32} "MusicXML"
				if l_xml.played_measures > l_xml.written_measures then
					import_note.append ({STRING_32} ", " + l_xml.written_measures.out + {STRING_32} " bars written, repeats played out")
				end
				if not import_sticking.is_empty then
					import_note.append ({STRING_32} ", with its sticking")
				end
			else
				create l_midi.make
				l_midi.import_file_guessing_map (a_path)
				Result := l_midi.last_score
				import_error := l_midi.last_error.twin
				import_note := l_midi.last_map_name.to_string_32 + {STRING_32} " keys"
			end
		ensure
			explained: Result = Void implies not import_error.is_empty
		end

	take_song
			-- A song came in (or a load failed): start its practice state, keeping the speed and count-in.
		local
			l_speed, l_beats: INTEGER
			l_each: BOOLEAN
		do
			l_speed := state.speed_percent
			l_beats := state.count_in_beats
			l_each := state.count_in_each_pass
			if client.is_loaded and client.duration > 0.0 then
				create state.make (client.duration)
				state.set_speed_percent (l_speed)
				state.set_count_in_beats (l_beats)
				state.set_count_in_each_pass (l_each)
				loop_on := False
				song_tempo := 0.0
				is_song_shown := True
				client.set_speed (state.speed_percent)
				client.clear_loop
				video.clear_return_point
				video_error_shown := False
				apply_count_in
				forget_layers
				window.set_title (song_title + {STRING_32} " - simple_drums")
				status_label.set_text (song_status)
				shown_error.wipe_out
				chosen_drums_mode := {DRUMS_PLAYER_CONTROL}.Drums_all
				drums_button.set_text (drums_text (chosen_drums_mode))
				if not song_path.ends_with ({DRUMS_AUDIO_WORKER}.Performance_extension) then
					analysis.analyze (song_path)
				end
			else
				is_song_shown := False
				forget_layers
			end
		end

feature {NONE} -- The player

	apply_loop
			-- Send the loop to the player.
		do
			if loop_on and state.has_loop then
				client.set_loop (state.loop_a, state.loop_b)
				video.set_return_point (state.loop_a)
			else
				client.clear_loop
				video.clear_return_point
			end
			update_controls
			redraw
		end

	apply_count_in
			-- Send the count-in to the player.
		do
			client.set_count_in (state.count_in_beats, state.count_in_each_pass, count_in_tempo)
			update_controls
		end

	count_in_tempo: REAL_64
			-- The song's tapped tempo, or 120.
		do
			if song_tempo >= 20.0 then
				Result := song_tempo.min (400.0)
			else
				Result := state.Default_tempo
			end
		ensure
			in_range: Result >= 20.0 and Result <= 400.0
		end

	nudge (a_seconds: REAL_64)
			-- Move the cursor by `a_seconds'.
		do
			if is_song_shown then
				client.seek ((cursor_seconds + a_seconds).max (0.0).min (state.duration))
			end
		end

	cursor_seconds: REAL_64
			-- Where the cursor is, inside the song.
		do
			Result := client.position_seconds.max (0.0).min (state.duration)
		ensure
			inside: Result >= 0.0 and Result <= state.duration
		end

feature {NONE} -- Controls

	update_controls
			-- Button texts and the speed label from the state.
		local
			l_tempo: STRING_32
		do
			if client.is_playing or client.is_counting_in then
				play_button.set_text ("Pause")
			else
				play_button.set_text ("Play")
			end
			speed_label.set_text (state.speed_percent.out + "%%")
			if loop_on then
				loop_button.set_text ("Loop on")
			else
				loop_button.set_text ("Loop off")
			end
			if song_tempo >= 20.0 then
				l_tempo := {STRING_32} ", " + song_tempo.rounded.out + " BPM"
			else
				l_tempo := {STRING_32} ""
			end
			count_button.set_text ({STRING_32} "Count " + state.count_in_beats.out + l_tempo)
		end

feature {NONE} -- Loops and export

	loop_point (a_seconds: REAL_64; a_free: BOOLEAN): REAL_64
			-- `a_seconds', or the bar line nearest it when the song has a drum part and not `a_free'.
		do
			Result := a_seconds
			if not a_free and then attached score as al_score and then al_score.bar_count > 0 then
				Result := al_score.nearest_bar_line (a_seconds.max (0.0)).min (state.duration).max (0.0)
			end
		end

	on_notes
			-- Say how the drums of a recording get written out as notes; the first time, ask the user to accept
			-- the transcription model's license, and then have the song shown analyzed again for its notes.
		local
			l_models: DRUM_MODELS
		do
			create l_models.make
			if l_models.is_license_accepted then
				application.dialogs.inform ("Drum notes", {STRING_32} "The drums of each recording you open are written out as notes once they are separated from the song. "
					+ {STRING_32} "The model tells five drums apart: kick, snare, toms, hi-hat and cymbals.%N%N" + l_models.license_text)
			elseif application.dialogs.confirm ("Drum notes", {STRING_32} "simple_drums can write out the drums of a recording as notes, with a model it downloads once ("
				+ l_models.megabytes (l_models.Transcriber).out + {STRING_32} " MB).%N%N" + l_models.license_text + {STRING_32} "%N%NDo you accept this license?")
			then
				l_models.accept_license
				if is_song_shown and not song_path.is_empty and not song_path.ends_with ({DRUMS_AUDIO_WORKER}.Performance_extension) then
					analysis.analyze (song_path)
				else
					status_label.set_text ({STRING_32} "The drums of the recordings you open will be written out as notes.")
				end
			end
		end

	on_export
			-- Save the drum part, with its sticking: MusicXML (.musicxml), or MIDI for a .mid name.
		local
			l_path, l_name: STRING_32
			l_xml: DRUM_MUSICXML_EXPORT
			l_midi: DRUM_MIDI_EXPORT
		do
			if is_song_shown and then attached score as al_score and then al_score.bar_count > 0 then
				l_name := file_name_of (score_path)
				if l_name.is_empty then
					l_name := song_title.twin
				end
				if l_name.last_index_of ('.', l_name.count) > 1 then
					l_name := l_name.substring (1, l_name.last_index_of ('.', l_name.count) - 1)
				end
				if attached application.dialogs.save_file_named ("Export the drum part", {ARRAY [READABLE_STRING_GENERAL]} <<"musicxml", "mid">>, l_name + {STRING_32} ".musicxml") as al_path then
					l_path := al_path.name.to_string_32
					if has_extension (l_path, Score_extensions) then
						create l_midi.make (al_score)
						l_midi.write (l_path)
						if l_midi.has_error then
							status_label.set_text ({STRING_32} "The MIDI file was not written: " + l_midi.last_error)
						else
							status_label.set_text ({STRING_32} "Saved " + l_path + {STRING_32} " (MIDI: " + al_score.hit_count.out + {STRING_32} " hits, General MIDI keys)")
						end
					else
						if not has_extension (l_path, {ARRAY [STRING_32]} <<{STRING_32} ".musicxml", {STRING_32} ".xml">>) then
							l_path.append ({STRING_32} ".musicxml")
						end
						create l_xml.make (al_score, sticking_for (al_score))
						l_xml.write (l_path)
						if l_xml.has_error then
							status_label.set_text ({STRING_32} "The MusicXML file was not written: " + l_xml.last_error)
						else
							status_label.set_text ({STRING_32} "Saved " + l_path + {STRING_32} " (MusicXML: " + al_score.bar_count.out + {STRING_32} " bars, "
								+ l_xml.note_count.out + {STRING_32} " notes, sticking on " + l_xml.lettered_count.out + {STRING_32} ")")
						end
					end
				end
			else
				status_label.set_text ("Open a song with a drum part to export it.")
			end
			canvas.focus
		end

feature {NONE} -- Sticking

	on_sticking
			-- Open or close the stickings of the fill at the cursor (or the next one after it).
		do
			if is_choosing then
				is_choosing := False
			elseif attached score as al_score and is_song_shown then
				if attached fill_near (sticking_for (al_score), shown_position) as al_passage then
					chooser_passage := al_passage
					is_choosing := True
				else
					status_label.set_text ("No fill at or after the cursor: a fill is four or more strokes in a row on the snare and toms, one hand at a time.")
				end
			else
				status_label.set_text ("Open a song with a drum part to choose its sticking.")
			end
			redraw
			canvas.focus
		end

	fill_near (a_sticking: DRUM_STICKING; a_seconds: REAL_64): detachable DRUM_STICKING_PASSAGE
			-- The fill at `a_seconds', or else the first one after it.
		do
			Result := a_sticking.passage_at (a_seconds)
			if Result = Void then
				across a_sticking.passages as ic until Result /= Void loop
					if ic.start_seconds > a_seconds then
						Result := ic
					end
				end
			end
		end

	pick_sticking (k: INTEGER)
			-- Play the open fill as the chooser's row `k' (0: back to the default).
		local
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
		do
			if is_choosing and then attached chooser_passage as al_passage and then attached kept_sticking as al_sticking
				and then al_sticking.passages.has (al_passage)
			then
				l_family := al_sticking.family (al_passage)
				if k = 0 then
					al_sticking.forget_choices (al_passage)
					status_label.set_text ("The fill is back to its default sticking.")
					save_sticking (al_sticking)
				elseif k <= l_family.count then
					al_sticking.choose (al_passage, l_family [k])
					status_label.set_text ({STRING_32} "The fill is now played as " + l_family [k].name.to_string_32 + {STRING_32} ": " + l_family [k].letters.to_string_32)
					save_sticking (al_sticking)
				end
				redraw
			end
		end

	click_part (x, y: REAL_64; a_shift: BOOLEAN)
			-- A click at device (`x', `y') on the drum part (with Shift when `a_shift'): a chooser row picks it;
			-- inside the chooser does nothing else; an R or L flips its hit's hand; in the lanes a hit is
			-- selected for editing, and a Shift+click on an empty place adds a hit there (step 3f); a click
			-- elsewhere lets a selected hit go, or else plays or pauses.
		local
			i: INTEGER
			l_handled: BOOLEAN
		do
			if is_choosing and then x >= chooser_box.left and x <= chooser_box.right and y >= chooser_box.top and y <= chooser_box.bottom then
				across chooser_rows as ic loop
					if y >= ic.top and y < ic.bottom then
						pick_sticking (ic.choice)
					end
				end
				l_handled := True
			elseif attached part_lettered as al_view and then attached kept_sticking as al_sticking
				and then x >= part_left and x < part_left + part_width and y >= part_top and y < part_top + part_height
			then
				i := al_view.hand_hit_near (x - part_left, y - part_top, 14.0 * canvas.scale)
				if i > 0 and then i <= al_sticking.score.hit_count and then al_sticking.is_hand_hit (i) then
					al_sticking.flip_hand (i)
					save_sticking (al_sticking)
					if al_sticking.limb (i) = al_sticking.Right_hand then
						status_label.set_text ((create {DRUM_VOICE}).voice_name (al_sticking.score.hit (i).voice).to_string_32 + {STRING_32} " at " + time_text (al_sticking.score.hit (i).seconds) + {STRING_32} ": right hand (your choice)")
					else
						status_label.set_text ((create {DRUM_VOICE}).voice_name (al_sticking.score.hit (i).voice).to_string_32 + {STRING_32} " at " + time_text (al_sticking.score.hit (i).seconds) + {STRING_32} ": left hand (your choice)")
					end
					redraw
					l_handled := True
				end
			end
			if not l_handled and then part_lettered = lane_view and then attached score as al_score
				and then x >= part_left and x < part_left + part_width and y >= part_top and y < part_top + part_height
			then
				i := lane_view.hit_near (x - part_left, y - part_top, 12.0 * canvas.scale)
				if i > 0 and i <= al_score.hit_count then
					select_hit (i)
					l_handled := True
				elseif a_shift and then lane_view.voice_at (x - part_left, y - part_top) > 0 then
					add_hit (lane_view.seconds_at (x - part_left), lane_view.voice_at (x - part_left, y - part_top))
					l_handled := True
				end
			end
			if not l_handled and selected_hit > 0 then
				select_hit (0)
				l_handled := True
			end
			if not l_handled then
				client.toggle
			end
		end

feature {NONE} -- Editing the drum part (step 3f)

	editor: detachable DRUMS_SCORE_EDITOR
			-- Edits the drum part shown; made anew when another part is shown.

	selected_hit: INTEGER
			-- The hit of `score' picked for editing; 0 when none.

	is_score_edited: BOOLEAN
			-- Has the drum part shown been changed by hand?
		do
			Result := attached editor as al_editor and then attached score as al_score and then (al_editor.score = al_score and al_editor.is_changed)
		end

	editor_for (a_score: DRUM_SCORE): DRUMS_SCORE_EDITOR
			-- The editor of `a_score', kept while that part is shown.
		do
			if attached editor as al_editor and then al_editor.score = a_score then
				Result := al_editor
			else
				create Result.make (a_score)
				editor := Result
			end
		ensure
			for_it: Result.score = a_score
		end

	select_hit (a_hit: INTEGER)
			-- Pick hit `a_hit' of the drum part for editing (0: none), and say what can be done with it.
		require
			not_negative: a_hit >= 0
		do
			selected_hit := 0
			if a_hit > 0 and then attached score as al_score and then a_hit <= al_score.hit_count then
				editor := editor_for (al_score)
				selected_hit := a_hit
				status_label.set_text (hit_text (al_score.hit (a_hit)) + {STRING_32} ". Page Up, Page Down: another drum. Comma, period: weaker, stronger. Delete: remove. Control+Z: undo.")
			end
			lane_view.set_selected_hit (selected_hit)
			redraw
		ensure
			none_or_it: selected_hit = 0 or selected_hit = a_hit
		end

	hit_text (a_hit: DRUM_HIT): STRING_32
			-- "Snare at 0:12, strength 90 of 127".
		do
			Result := (create {DRUM_VOICE}).voice_name (a_hit.voice).to_string_32 + {STRING_32} " at " + time_text (a_hit.seconds)
				+ {STRING_32} ", strength " + a_hit.velocity.out + {STRING_32} " of 127"
		end

	edit_selected (a_edit: INTEGER)
			-- Change the selected hit: `a_edit' is one of the Edit_ constants.
		require
			an_edit: a_edit >= Edit_remove and a_edit <= Edit_stronger
		local
			l_editor: DRUMS_SCORE_EDITOR
			l_hit: DRUM_HIT
			l_said: STRING_32
		do
			if attached score as al_score and then selected_hit >= 1 and then selected_hit <= al_score.hit_count then
				l_editor := editor_for (al_score)
				l_hit := al_score.hit (selected_hit)
				inspect a_edit
				when Edit_remove then
					l_editor.remove (selected_hit)
					l_said := {STRING_32} "Removed: " + hit_text (l_hit)
				when Edit_drum_up then
					l_editor.change_voice (selected_hit, (l_hit.voice - 1).max (1))
					l_said := hit_text (l_editor.score.hit (selected_hit))
				when Edit_drum_down then
					l_editor.change_voice (selected_hit, (l_hit.voice + 1).min ({DRUM_VOICE}.Count))
					l_said := hit_text (l_editor.score.hit (selected_hit))
				when Edit_weaker then
					l_editor.change_velocity (selected_hit, (l_hit.velocity - Strength_step).max (1))
					l_said := hit_text (l_editor.score.hit (selected_hit))
				else
					l_editor.change_velocity (selected_hit, (l_hit.velocity + Strength_step).min (127))
					l_said := hit_text (l_editor.score.hit (selected_hit))
				end
				show_edited (l_editor, l_said)
			end
		end

	add_hit (a_seconds: REAL_64; a_voice: INTEGER)
			-- Add a hit on `a_voice' at the sixteenth nearest `a_seconds', and select it.
		require
			valid_voice: (create {DRUM_VOICE}).is_valid (a_voice)
		local
			l_editor: DRUMS_SCORE_EDITOR
		do
			if attached score as al_score then
				l_editor := editor_for (al_score)
				if l_editor.can_add (a_seconds) then
					l_editor.add (a_seconds, a_voice, Added_strength, True)
					show_edited (l_editor, {STRING_32} "Added: " + hit_text (l_editor.score.hit (l_editor.last_index)))
				end
			end
		end

	hand_stem: STRING_32
			-- The stem file of the song shown, once the analyzer has told it: the drum part as changed by
			-- hand is kept beside it (step 3g). Empty until then.
		attribute
			create Result.make_empty
		end

	is_hand_part: BOOLEAN
			-- Is the drum part shown the one the user changed by hand before, read back from its file?

	analysis_cache: DRUMS_ANALYSIS_CACHE
			-- Reads and writes the drum part as changed by hand.
		attribute
			create Result.make
		end

	show_hand_part
			-- When the song shown has a drum part the user changed by hand before (step 3g), show that one
			-- in the bars of its beats instead of the hits found in the recording.
		local
			l_grid: DRUMS_BEAT_GRID
		do
			if not hand_stem.is_empty and score_path.is_empty and not is_score_edited and analysis.has_current_beats
				and then analysis_cache.has_hand_hits (create {PATH}.make_from_string (hand_stem))
			then
				analysis_cache.load_hand_hits (create {PATH}.make_from_string (hand_stem))
				create l_grid.make (analysis.beats, analysis.downbeats, client.duration)
				if analysis_cache.is_loaded and l_grid.is_usable then
					score := l_grid.new_score_with_hits (song_title, analysis_cache.last_hits)
					is_hand_part := True
					if attached score as al_score then
						score_note := {STRING_32} "; drum part: " + al_score.hit_count.out + {STRING_32} " hits in " + al_score.bar_count.out + {STRING_32} " bars, with your changes"
					end
					status_label.set_text (song_status + {STRING_32} " The drum part is the one you changed by hand. Undo with nothing left to undo goes back to the drums as found.")
					redraw
				end
			end
		end

	keep_hand_part (a_editor: DRUMS_SCORE_EDITOR)
			-- Keep the drum part as changed by hand beside the song's stem, or forget it when no change is left.
		local
			l_stem: PATH
		do
			if not hand_stem.is_empty and score_path.is_empty then
				create l_stem.make_from_string (hand_stem)
				if a_editor.is_changed or is_hand_part then
					analysis_cache.save_hand_hits (l_stem, create {DRUMS_HIT_LIST}.make_from_score (a_editor.score))
				else
					analysis_cache.remove_hand_hits (l_stem)
				end
			end
		end

	forget_hand_part
			-- Go back to the drums as found in the recording, when the user says so.
		local
			l_grid: DRUMS_BEAT_GRID
		do
			if application.dialogs.confirm ("Drum part", "Go back to the drums as found in the recording? Your changes to this song's drum part are removed.") then
				analysis_cache.remove_hand_hits (create {PATH}.make_from_string (hand_stem))
				is_hand_part := False
				create l_grid.make (analysis.beats, analysis.downbeats, client.duration)
				if l_grid.is_usable then
					score := l_grid.new_score_with_hits (song_title, analysis.hits)
					if attached score as al_score then
						score_note := {STRING_32} "; drum part: " + al_score.hit_count.out + {STRING_32} " hits in " + al_score.bar_count.out + {STRING_32} " bars, found in the recording"
					end
					select_hit (0)
					status_label.set_text (song_status + {STRING_32} " The drum part is as found in the recording again.")
					redraw
				end
			end
		end

	on_undo
			-- Take back the last change to the drum part; with none left and a part changed by hand before,
			-- offer to go back to the drums as found.
		do
			if attached score as al_score and then attached editor as al_editor and then (al_editor.score = al_score and al_editor.can_undo) then
				al_editor.undo
				show_edited (al_editor, {STRING_32} "Undone")
			elseif is_hand_part and not hand_stem.is_empty and analysis.has_current_hits and analysis.has_current_beats and analysis.hits.count > 0 then
				forget_hand_part
			else
				status_label.set_text ({STRING_32} "Nothing to undo in the drum part.")
			end
		end

	show_edited (a_editor: DRUMS_SCORE_EDITOR; a_said: STRING_32)
			-- Show `a_editor''s part after an edit or an undo, keeping the hands the user chose, and say `a_said'.
		local
			l_choices: STRING_8
			l_edits: STRING_32
		do
			create l_choices.make_empty
			if attached kept_sticking as al_kept and then al_kept.user_choice_count > 0 then
				l_choices := al_kept.user_choices_text
			end
			score := a_editor.score
			if not l_choices.is_empty then
				sticking_for (a_editor.score).load_user_choices (l_choices)
			end
			if a_editor.is_changed then
				l_edits := {STRING_32} ", changed by hand (E exports it)"
			else
				l_edits := {STRING_32} ""
			end
			score_note := {STRING_32} "; drum part: " + a_editor.score.hit_count.out + {STRING_32} " hits in " + a_editor.score.bar_count.out + {STRING_32} " bars" + l_edits
			keep_hand_part (a_editor)
			selected_hit := a_editor.last_index
			lane_view.set_selected_hit (selected_hit)
			status_label.set_text (a_said + {STRING_32} ". " + a_editor.undo_count.out + {STRING_32} " to undo (Control+Z).")
			redraw
		ensure
			shown: score = a_editor.score
		end

	Edit_remove: INTEGER = 1
	Edit_drum_up: INTEGER = 2
	Edit_drum_down: INTEGER = 3
	Edit_weaker: INTEGER = 4
	Edit_stronger: INTEGER = 5
			-- What `edit_selected' does to the selected hit.

	Strength_step: INTEGER = 16
			-- How much weaker or stronger one key press makes a hit.

	Added_strength: INTEGER = 100
			-- How hard a hit added by hand is.

feature {NONE} -- Sticking

	sticking_for (a_score: DRUM_SCORE): DRUM_STICKING
			-- The hands for `a_score', with the user's saved choices, made once per score.
		do
			if attached kept_sticking as al_kept and then al_kept.score = a_score then
				Result := al_kept
			else
				create Result.make (a_score)
				load_sticking (Result)
				kept_sticking := Result
				is_choosing := False
			end
		ensure
			for_it: Result.score = a_score
			kept: kept_sticking = Result
		end

	load_sticking (a_sticking: DRUM_STICKING)
			-- Take the user's choices saved for `score_path', if any.
		local
			l_file: PLAIN_TEXT_FILE
			l_text: STRING_8
		do
			if not score_path.is_empty then
				create l_file.make_with_path (sticking_file)
				if l_file.exists and then l_file.is_readable then
					l_file.open_read
					create l_text.make (l_file.count)
					from until l_file.end_of_file loop
						l_file.read_line
						l_text.append (l_file.last_string)
						l_text.append_character ('%N')
					end
					l_file.close
					a_sticking.load_user_choices (l_text)
					if a_sticking.last_loaded_count > 0 then
						score_note.append ({STRING_32} "; your sticking for " + a_sticking.last_loaded_count.out + {STRING_32} " hits")
					end
				elseif not score_sticking.is_empty then
						-- No choices of the user's yet: the chart's own sticking
					a_sticking.load_user_choices (score_sticking)
				end
			end
		end

	save_sticking (a_sticking: DRUM_STICKING)
			-- Keep the user's choices for `score_path' (or forget the file when there are none).
		local
			l_file: PLAIN_TEXT_FILE
			l_folder: DIRECTORY
		do
			if not score_path.is_empty then
				create l_folder.make_with_path (sticking_file.parent)
				if not l_folder.exists then
					l_folder.recursive_create_dir
				end
				create l_file.make_with_path (sticking_file)
				if a_sticking.user_choice_count = 0 then
					if l_file.exists then
						l_file.delete
					end
				else
					l_file.open_write
					l_file.put_string (a_sticking.user_choices_text)
					l_file.close
				end
			end
		end

	sticking_file: PATH
			-- Where the user's choices for `score_path' are kept: the settings folder's stickings
			-- folder, by the score's file name and a number from its whole path.
		do
			Result := settings_folder.extended ("stickings").extended (file_name_of (score_path) + {STRING_32} "-"
				+ score_path.hash_code.to_hex_string.to_string_32 + {STRING_32} ".sticking.txt")
		end

	settings_folder: PATH
			-- %APPDATA%\simple_drums on Windows, ~/Library/Application Support/simple_drums on macOS,
			-- $XDG_CONFIG_HOME/simple_drums or ~/.config/simple_drums elsewhere (as GUI_PREFERENCES).
		local
			l_env: EXECUTION_ENVIRONMENT
			l_home: STRING_32
		do
			create l_env
			if attached l_env.item ("HOME") as al_h then l_home := al_h else l_home := {STRING_32} "." end
			if {PLATFORM}.is_windows then
				if attached l_env.item ("APPDATA") as al_a then
					create Result.make_from_string (al_a)
				else
					create Result.make_from_string (l_home)
				end
			elseif {PLATFORM}.is_mac then
				create Result.make_from_string (l_home + {STRING_32} "/Library/Application Support")
			elseif attached l_env.item ("XDG_CONFIG_HOME") as al_x and then not al_x.is_empty then
				create Result.make_from_string (al_x)
			else
				create Result.make_from_string (l_home + {STRING_32} "/.config")
			end
			Result := Result.extended ("simple_drums")
		end

feature {NONE} -- Drawing

	redraw
			-- Paint the view: the video's picture (for a video file) above the waveform strip; the waveform
			-- (brighter where played), the loop band, A and B, the cursor and the times; the count-in beat.
		local
			w, h, l_top, l_lanes: INTEGER
			l_view: CAIRO_SURFACE
			c: CAIRO_CONTEXT
			s: REAL_64
		do
			w := canvas.pixel_width
			h := canvas.pixel_height
			if w > 0 and h > 0 then
				s := canvas.scale
				l_top := wave_top (h, s)
				create l_view.make (w, h)
				create c.make (l_view)
				if l_top > 0 then
					c.set_color_hex (Video_background).paint.do_nothing
					if attached score as al_score and is_song_shown then
						l_lanes := lanes_top (l_top)
						if l_lanes > 0 then
							draw_video (c, w, l_lanes, s)
						end
						draw_part (c, al_score, l_lanes, w, l_top - l_lanes, s)
					else
						draw_video (c, w, l_top, s)
					end
				end
				c.save.translate (0.0, l_top).do_nothing
				draw_strip (c, w, h - l_top, s)
				c.restore.do_nothing
				if is_song_shown and client.is_counting_in and client.count_in_beat >= 1 then
					draw_count (c, w, h, s)
				end
				c.destroy
				canvas.present (l_view)
				if not frames_folder.is_empty and not snapshot_path.is_empty then
					save_frame (l_view)
				end
				if attached snapshot_view as al_old then
					al_old.destroy
				end
				snapshot_view := l_view
			end
		end

	draw_strip (c: CAIRO_CONTEXT; w, h: INTEGER; s: REAL_64)
			-- The waveform strip, `w' by `h' from the context's origin.
		local
			l_x, l_ax, l_bx: REAL_64
		do
			ensure_layers (w, h)
			c.clip_rectangle (0.0, 0.0, w, h).do_nothing
			if attached layer_dim as al_dim and attached layer_lit as al_lit and is_song_shown then
				c.set_source_surface (al_dim, 0.0, 0.0).paint.do_nothing
				l_x := x_of (shown_position, w)
				if l_x >= 1.0 then
					c.save.clip_rectangle (0.0, 0.0, l_x, h).set_source_surface (al_lit, 0.0, 0.0).paint.reset_clip.restore.do_nothing
				end
				if attached score as al_score then
					draw_bar_lines (c, al_score, w, h, s)
				end
				if state.has_loop_a then
					l_ax := x_of (state.loop_a, w)
				end
				if state.has_loop_b then
					l_bx := x_of (state.loop_b, w)
				end
				if state.has_loop then
					if loop_on then
						c.set_color_rgba (0.96, 0.65, 0.14, 0.22).fill_rect (l_ax, 0.0, l_bx - l_ax, h).do_nothing
					else
						c.set_color_rgba (0.70, 0.70, 0.75, 0.12).fill_rect (l_ax, 0.0, l_bx - l_ax, h).do_nothing
					end
				end
				if state.has_loop_a then
					draw_marker (c, l_ax, h, "A", s)
				end
				if state.has_loop_b then
					draw_marker (c, l_bx, h, "B", s)
				end
				if is_dragging then
					c.set_color_rgba (0.96, 0.65, 0.14, 0.30).fill_rect (press_x.min (drag_x) * s, 0.0, (drag_x - press_x).abs * s, h).do_nothing
				end
				c.set_color_rgb (1.0, 1.0, 1.0).set_line_width (2.0 * s).draw_line (l_x, 0.0, l_x, h).do_nothing
				draw_times (c, w, h, s)
			else
				c.set_color_hex (Background).paint.do_nothing
				c.select_font (font_family, 0, 0).set_font_size (16.0 * s).set_color_rgb (0.62, 0.64, 0.70).do_nothing
				if is_loading then
					centered_text (c, loading_text, w, h)
				else
					centered_text (c, "Drop a song here, or press Control+O", w, h)
				end
			end
		end

	draw_bar_lines (c: CAIRO_CONTEXT; a_score: DRUM_SCORE; w, h: INTEGER; s: REAL_64)
			-- A faint line across the waveform strip where each bar starts (step 3d): where loops snap.
		local
			i: INTEGER
			l_x, l_start: REAL_64
		do
			c.set_color_rgba (1.0, 1.0, 1.0, 0.18).set_line_width (s).do_nothing
			from i := 2 until i > a_score.bar_count loop
				l_start := a_score.bar (i).start_seconds
				if l_start < state.duration then
					l_x := x_of (l_start, w)
					c.draw_line (l_x, 0.0, l_x, h).do_nothing
				end
				i := i + 1
			end
		end

	wave_top (h: INTEGER; s: REAL_64): INTEGER
			-- Device y where the waveform strip starts: 0 without a video, else leaving the strip `Wave_strip' high.
		do
			if (has_video and then (video.is_open or video.is_opening)) or (score /= Void and is_song_shown) then
				Result := h - (Wave_strip * s).rounded.min (h * 2 // 3)
			end
		ensure
			inside: Result >= 0 and Result <= h
		end

	draw_part (c: CAIRO_CONTEXT; a_score: DRUM_SCORE; a_y, w, h: INTEGER; s: REAL_64)
			-- The drum part in the `w' by `h' band from device y `a_y': the kit, the lanes, or the kit at
			-- the left and the lanes at the right, as `view_mode' says.
		local
			l_kit_width: INTEGER
			l_sticking: DRUM_STICKING
		do
			part_lettered := Void
			if h > 0 then
				if selected_hit > 0 and not (attached editor as al_editor and then al_editor.score = a_score) then
						-- another part is shown: the hit picked in the one before is let go
					selected_hit := 0
					lane_view.set_selected_hit (0)
				end
				l_sticking := sticking_for (a_score)
				inspect view_mode
				when View_kit then
					l_kit_width := w
				when View_lanes, View_notation then
					l_kit_width := 0
				else
					l_kit_width := (w * 0.42).rounded.min ((h * {DRUMS_KIT_VIEW}.Design_width / {DRUMS_KIT_VIEW}.Design_height).rounded)
				end
				if l_kit_width > 0 then
					c.save.translate (0.0, a_y).do_nothing
					kit_view.draw (c, l_kit_width, h, s, l_sticking, shown_position)
					c.restore.do_nothing
				end
				if l_kit_width < w then
					c.save.translate (l_kit_width, a_y).do_nothing
					if view_mode = View_kit_notation or view_mode = View_notation then
						notation_view.draw (c, w - l_kit_width, h, s, l_sticking, shown_position, state.loop_a, state.loop_b, state.has_loop, loop_on)
						part_lettered := notation_view
					else
						lane_view.draw (c, w - l_kit_width, h, s, l_sticking, shown_position, state.loop_a, state.loop_b, state.has_loop, loop_on)
						part_lettered := lane_view
					end
					c.restore.do_nothing
					part_left := l_kit_width
					part_top := a_y
					part_width := w - l_kit_width
					part_height := h
				end
				if is_choosing then
					draw_chooser (c, l_sticking, a_y, w, h, s)
				end
			end
		end

	draw_chooser (c: CAIRO_CONTEXT; a_sticking: DRUM_STICKING; a_y, w, h: INTEGER; s: REAL_64)
			-- The family of stickings for the open fill, as a card at the bottom right of the part.
		local
			l_family: ARRAYED_LIST [DRUM_STICKING_CHOICE]
			l_left, l_top, l_width, l_row, y: REAL_64
			l_letters: STRING_8
			k, l_rows: INTEGER
			l_has_yours: BOOLEAN
		do
			chooser_rows.wipe_out
			if attached chooser_passage as al_passage and then a_sticking.passages.has (al_passage) then
				l_family := a_sticking.family (al_passage)
				l_has_yours := across al_passage.strokes as ic some a_sticking.is_user_choice (ic) end
				l_rows := l_family.count
				if l_has_yours then
					l_rows := l_rows + 1
				end
				l_row := 26.0 * s
				l_width := (620.0 * s).min (w * 0.9)
				l_left := w - l_width - 12.0 * s
				l_top := (a_y + h - (l_rows + 2.6) * l_row - 10.0 * s).max (a_y + 10.0 * s)
				chooser_box := [l_left, l_top, l_left + l_width, l_top + (l_rows + 2.6) * l_row]
				c.set_color_rgba (0.07, 0.08, 0.10, 0.94).rounded_rectangle (l_left, l_top, l_width, (l_rows + 2.6) * l_row, 10.0 * s).fill.do_nothing
				c.select_font (font_family, 0, 1).set_font_size (15.0 * s).set_color_rgb (0.92, 0.93, 0.96).do_nothing
				c.move_to (l_left + 14.0 * s, l_top + 0.8 * l_row).show_text ({STRING_32} "Sticking for the fill in bar "
					+ a_sticking.score.bar (a_sticking.score.bar_at_seconds (al_passage.start_seconds)).number.out
					+ {STRING_32} " at " + time_text (al_passage.start_seconds) + {STRING_32} ", " + al_passage.count.out + {STRING_32} " strokes").do_nothing
				from k := 1 until k > l_family.count loop
					y := l_top + (k + 0.4) * l_row
					if l_family [k].is_current then
						c.set_color_rgba (0.22, 0.45, 0.85, 0.28).rounded_rectangle (l_left + 6.0 * s, y, l_width - 12.0 * s, l_row - 2.0 * s, 5.0 * s).fill.do_nothing
					end
					c.select_font (font_family, 0, 0).set_font_size (14.0 * s).set_color_rgb (0.62, 0.65, 0.72).do_nothing
					c.move_to (l_left + 16.0 * s, y + 0.68 * l_row).show_text (k.out).do_nothing
					c.set_color_rgb (0.92, 0.93, 0.96).do_nothing
					c.move_to (l_left + 40.0 * s, y + 0.68 * l_row).show_text (l_family [k].name).do_nothing
					l_letters := l_family [k].letters
					if l_letters.count > 19 then
						l_letters := l_letters.head (19) + "..."
					end
					c.select_font (font_family, 0, 1).set_font_size (14.0 * s).set_color_hex (0x8FB8FF).do_nothing
					c.move_to (l_left + 285.0 * s, y + 0.68 * l_row).show_text (l_letters).do_nothing
					c.select_font (font_family, 0, 0).set_font_size (12.0 * s).do_nothing
					if l_family [k].is_suggested then
						c.set_color_hex (0x3FB950).move_to (l_left + l_width - 140.0 * s, y + 0.68 * l_row).show_text ("easiest").do_nothing
					end
					if l_family [k].is_current then
						c.set_color_hex (0xF0C674).move_to (l_left + l_width - 76.0 * s, y + 0.68 * l_row).show_text ("playing").do_nothing
					end
					chooser_rows.extend ([y, y + l_row, k])
					k := k + 1
				end
				if l_has_yours then
					y := l_top + (l_family.count + 1 + 0.4) * l_row
					c.select_font (font_family, 0, 0).set_font_size (14.0 * s).set_color_rgb (0.62, 0.65, 0.72).do_nothing
					c.move_to (l_left + 16.0 * s, y + 0.68 * l_row).show_text ("0").do_nothing
					c.set_color_rgb (0.92, 0.93, 0.96).move_to (l_left + 40.0 * s, y + 0.68 * l_row).show_text ("Back to the default").do_nothing
					chooser_rows.extend ([y, y + l_row, 0])
				end
				c.select_font (font_family, 0, 0).set_font_size (12.0 * s).set_color_rgb (0.55, 0.58, 0.65).do_nothing
				c.move_to (l_left + 16.0 * s, l_top + (l_rows + 2.15) * l_row).show_text ("Click a row or press its number; Escape closes. Click an R or L to change one hit.").do_nothing
			else
				is_choosing := False
			end
		end

	on_view
			-- Next view of the drum part: kit and lanes, kit and notation, notation, lanes, kit.
		do
			inspect view_mode
			when View_both then
				view_mode := View_kit_notation
			when View_kit_notation then
				view_mode := View_notation
			when View_notation then
				view_mode := View_lanes
			when View_lanes then
				view_mode := View_kit
			else
				view_mode := View_both
			end
			view_button.set_text (view_name)
			redraw
			canvas.focus
		end

	view_name: STRING
			-- What the View button says for `view_mode'.
		do
			inspect view_mode
			when View_kit then Result := "Kit"
			when View_lanes then Result := "Lanes"
			when View_kit_notation then Result := "Kit + notation"
			when View_notation then Result := "Notation"
			else Result := "Kit + lanes"
			end
		end

	lanes_top (a_top: INTEGER): INTEGER
			-- Device y where the lanes start inside the `a_top' above the strip: under the picture
			-- for a video (which keeps 55 percent), at 0 otherwise.
		do
			if has_video and then (video.is_open or video.is_opening) then
				Result := (a_top * 0.55).rounded
			end
		ensure
			inside: Result >= 0 and Result <= a_top
		end

	draw_video (c: CAIRO_CONTEXT; w, a_height: INTEGER; s: REAL_64)
			-- The video's picture, as large as fits in the `a_height' above the strip, centered; asks the
			-- video for pictures of exactly that size.
		local
			l_area, l_vw, l_vh, l_vx, l_vy: INTEGER
			l_aspect: REAL_64
			l_text: STRING_32
		do
			l_area := a_height - (6.0 * s).rounded
			if l_area > 8 and video.is_open and video.width > 0 and video.height > 0 then
				l_aspect := video.width / video.height
				l_vw := w
				l_vh := (w / l_aspect).floor
				if l_vh > l_area then
					l_vh := l_area
					l_vw := (l_area * l_aspect).floor.max (1)
				end
				l_vh := l_vh.max (1)
				l_vx := (w - l_vw) // 2
				l_vy := (l_area - l_vh) // 2
				if l_vw /= video_width or l_vh /= video_height then
					video.set_output_size (l_vw, l_vh)
					video_width := l_vw
					video_height := l_vh
				end
				if attached video_surface as al_picture then
					if al_picture.width = l_vw and al_picture.height = l_vh then
						c.set_source_surface (al_picture, l_vx, l_vy).paint.do_nothing
					else
							-- the window was resized: stretch the last picture until one of the new size comes
						c.save.translate (l_vx, l_vy).scale (l_vw / al_picture.width, l_vh / al_picture.height)
							.set_source_surface (al_picture, 0.0, 0.0).paint.restore.do_nothing
					end
				end
			elseif l_area > 8 then
				if video.is_opening then
					l_text := {STRING_32} "Opening the video%/8230/"
				elseif video.has_error then
					l_text := {STRING_32} "No picture: the video did not open"
				else
					l_text := {STRING_32} ""
				end
				c.select_font (font_family, 0, 0).set_font_size (16.0 * s).set_color_rgb (0.62, 0.64, 0.70).do_nothing
				c.move_to ((w - c.text_width (l_text)) / 2.0, l_area / 2.0).show_text (l_text).do_nothing
			end
		end

	draw_marker (c: CAIRO_CONTEXT; a_x: REAL_64; h: INTEGER; a_name: STRING; s: REAL_64)
			-- A loop end: a line and its letter.
		do
			c.set_color_rgb (0.96, 0.65, 0.14).set_line_width (2.0 * s).draw_line (a_x, 0.0, a_x, h).do_nothing
			c.select_font (font_family, 0, 1).set_font_size (13.0 * s).move_to (a_x + 4.0 * s, 16.0 * s).show_text (a_name).do_nothing
		end

	draw_times (c: CAIRO_CONTEXT; w, h: INTEGER; s: REAL_64)
			-- The cursor time and the length, bottom left; the loop, bottom right.
		local
			l_text: STRING_32
		do
			c.select_font (font_family, 0, 0).set_font_size (13.0 * s).set_color_rgb (0.85, 0.87, 0.92).do_nothing
			l_text := time_text (shown_position) + {STRING_32} " / " + time_text (state.duration) + {STRING_32} "   " + state.speed_percent.out + {STRING_32} "%%"
			c.move_to (8.0 * s, h - 8.0 * s).show_text (l_text).do_nothing
			if state.has_loop then
				l_text := {STRING_32} "Loop " + time_text (state.loop_a) + {STRING_32} " to " + time_text (state.loop_b)
				if not loop_on then
					l_text.append ({STRING_32} " (off)")
				end
				c.move_to (w - c.text_width (l_text) - 8.0 * s, h - 8.0 * s).show_text (l_text).do_nothing
			end
		end

	draw_count (c: CAIRO_CONTEXT; w, h: INTEGER; s: REAL_64)
			-- The count-in beat, large, in the middle.
		local
			l_text: STRING
		do
			l_text := client.count_in_beat.out
			c.select_font (font_family, 0, 1).set_font_size (96.0 * s).set_color_rgba (1.0, 1.0, 1.0, 0.85).do_nothing
			centered_text (c, l_text, w, h)
		end

	centered_text (c: CAIRO_CONTEXT; a_text: READABLE_STRING_GENERAL; w, h: INTEGER)
			-- `a_text' in the middle of the view, in the current font.
		do
			c.move_to ((w - c.text_width (a_text)) / 2.0, (h + c.text_height (a_text)) / 2.0).show_text (a_text).do_nothing
		end

	ensure_layers (w, h: INTEGER)
			-- The two waveform layers (dim for what is ahead, lit for what was played), drawn once per song and size.
		local
			l_dim, l_lit: CAIRO_SURFACE
		do
			if layer_width /= w or layer_height /= h or layer_dim = Void then
				forget_layers
				if is_song_shown and client.peak_count > 0 then
					create l_dim.make (w, h)
					create l_lit.make (w, h)
					draw_wave (l_dim, Wave_dim, w, h)
					draw_wave (l_lit, Wave_lit, w, h)
					layer_dim := l_dim
					layer_lit := l_lit
					layer_width := w
					layer_height := h
				end
			end
		end

	draw_wave (a_surface: CAIRO_SURFACE; a_color: NATURAL_32; w, h: INTEGER)
			-- The waveform in `a_color' on the background: for each pixel column, the lowest and highest sample.
		local
			c: CAIRO_CONTEXT
			l_x, l_first, l_last, b, n: INTEGER
			l_low, l_high: REAL_32
			l_middle, l_half: REAL_64
		do
			create c.make (a_surface)
			c.set_color_hex (Background).paint.do_nothing
			l_middle := h / 2.0
			l_half := h * 0.46
			c.set_color_rgba (1.0, 1.0, 1.0, 0.08).set_line_width (1.0).draw_line (0.0, l_middle, w, l_middle).do_nothing
			c.set_color_hex (a_color).set_line_width (1.0).do_nothing
			n := client.peak_count
			from l_x := 0 until l_x >= w loop
				l_first := (l_x.to_integer_64 * n // w).to_integer_32 + 1
				l_last := ((l_x + 1).to_integer_64 * n // w).to_integer_32.max (l_first).min (n)
				l_low := client.peak_minimum (l_first)
				l_high := client.peak_maximum (l_first)
				from b := l_first + 1 until b > l_last loop
					l_low := l_low.min (client.peak_minimum (b))
					l_high := l_high.max (client.peak_maximum (b))
					b := b + 1
				end
				c.move_to (l_x + 0.5, l_middle - l_high.to_double.max (-1.0).min (1.0) * l_half)
					.line_to (l_x + 0.5, l_middle - l_low.to_double.max (-1.0).min (1.0) * l_half + 1.0).do_nothing
				l_x := l_x + 1
			end
			c.stroke.do_nothing
			c.destroy
		end

	forget_layers
			-- Free the waveform layers.
		do
			if attached layer_dim as al_dim then
				al_dim.destroy
			end
			if attached layer_lit as al_lit then
				al_lit.destroy
			end
			layer_dim := Void
			layer_lit := Void
			layer_width := 0
			layer_height := 0
		ensure
			gone: layer_dim = Void and layer_lit = Void
		end

	shown_position: REAL_64
			-- The cursor to draw: the worker's position, or just after a seek the place sent.
		do
			Result := cursor_seconds
		end

	x_of (a_seconds: REAL_64; w: INTEGER): REAL_64
			-- Device x of `a_seconds'.
		do
			if state.duration > 0.0 then
				Result := (a_seconds / state.duration * w).max (0.0).min (w.to_double)
			end
		end

	seconds_at (a_x: INTEGER): REAL_64
			-- The song second under logical x `a_x'.
		local
			l_width: INTEGER
		do
			l_width := canvas.width.max (1)
			Result := (a_x / l_width * state.duration).max (0.0).min (state.duration)
		ensure
			inside: Result >= 0.0 and Result <= state.duration
		end

feature {NONE} -- Snapshot

	step_snapshot
			-- Play once the song is in; after the seconds, save the view and close.
		do
			if is_song_shown then
				if snapshot_started_at = 0.0 then
					state.set_loop_a ((state.duration * 0.25).min (state.duration - 1.0).max (0.0))
					if snapshot_loop_seconds > 0.0 then
						state.set_loop_b ((state.loop_a + snapshot_loop_seconds.max (0.5)).min (state.duration))
					else
						state.set_loop_b ((state.duration * 0.40).max (state.loop_a + 0.5).min (state.duration))
					end
					state.set_speed_percent (snapshot_speed)
					client.set_speed (snapshot_speed)
					loop_on := True
					apply_loop
					client.seek (state.loop_a)
					client.play
					snapshot_started_at := now_seconds
					if attached (create {EXECUTION_ENVIRONMENT}).item ("SIMPLE_DRUMS_STICKING") as al_open and then al_open.same_string ("open") then
							-- A snapshot of the stickings of the next fill
						if attached score as al_score and then attached fill_near (sticking_for (al_score), state.loop_a) as al_passage then
							chooser_passage := al_passage
							is_choosing := True
						end
					end
				elseif now_seconds - snapshot_started_at >= snapshot_seconds then
					write_frame_list
					if attached snapshot_view as al_view and then al_view.write_png (snapshot_path) then
						snapshot_report ("snapshot written")
					else
						snapshot_report ("snapshot FAILED")
					end
					snapshot_path.wipe_out
					on_close
				end
			elseif not is_loading and shown_serial >= awaited_serial then
				snapshot_report ("the song did not load: " + client.last_error.to_string_8)
				snapshot_path.wipe_out
				on_close
			end
		end

	save_frame (a_view: CAIRO_SURFACE)
			-- Write `a_view' as the next frame and give the previous frame its duration.
		local
			l_name: STRING_32
			l_now: REAL_64
		do
			l_now := now_seconds
			if frame_count > 0 then
				frame_list.append ("duration " + (l_now - last_frame_at).out + "%N")
			end
			frame_count := frame_count + 1
			l_name := frame_count.out
			from until l_name.count >= 5 loop
				l_name.prepend_character ('0')
			end
			l_name := {STRING_32} "frame_" + l_name + {STRING_32} ".png"
			if a_view.write_png (frames_folder + {STRING_32} "/" + l_name) then
				frame_list.append ({STRING_32} "file '" + l_name + {STRING_32} "'%N")
			end
			last_frame_at := l_now
		end

	write_frame_list
			-- frames.txt for ffmpeg's concat reader.
		local
			l_file: PLAIN_TEXT_FILE
		do
			if frame_count > 0 then
				frame_list.append ("duration 0.03%N")
				create l_file.make_open_write (frames_folder + {STRING_32} "/frames.txt")
				l_file.put_string (frame_list.to_string_8)
				l_file.close
			end
		end

	snapshot_report (a_first_line: STRING)
			-- Write `a_first_line' and the player's numbers to the snapshot's .txt beside the picture
			-- (a window program that prints would open a console on Windows).
		local
			l_file: PLAIN_TEXT_FILE
		do
			create l_file.make_open_write (snapshot_path + {STRING_32} ".txt")
			l_file.put_string (a_first_line + "%N")
			l_file.put_string ("position " + client.position_seconds.out + " s of " + client.duration.out + ", playing " + client.is_playing.out + ", counting in " + client.is_counting_in.out + " (beat " + client.count_in_beat.out + "), underruns " + client.underrun_count.out + ", peaks " + client.peak_count.out + ", rate " + client.sample_rate.out + ", channels " + client.song_channels.out + "%N")
			l_file.put_string ("loop " + state.loop_a.out + " to " + state.loop_b.out + ", loop on " + loop_on.out + ", speed " + state.speed_percent.out + "%N")
			l_file.close
		end

feature {NONE} -- Text

	time_text (a_seconds: REAL_64): STRING_32
			-- "1:23.4".
		local
			l_tenths, l_minutes, l_seconds: INTEGER
		do
			l_tenths := (a_seconds.max (0.0) * 10.0).floor
			l_minutes := l_tenths // 600
			l_seconds := (l_tenths // 10) \\ 60
			create Result.make (8)
			Result.append_integer (l_minutes)
			Result.append_character (':')
			if l_seconds < 10 then
				Result.append_character ('0')
			end
			Result.append_integer (l_seconds)
			Result.append_character ('.')
			Result.append_integer (l_tenths \\ 10)
		end

	channel_text (a_channels: INTEGER): STRING_32
			-- "mono", "stereo".
		do
			if a_channels = 1 then
				Result := "mono"
			else
				Result := "stereo"
			end
		end

	file_name_of (a_path: STRING_32): STRING_32
			-- The file name in `a_path'.
		local
			l_start: INTEGER
		do
			l_start := (a_path.last_index_of ('/', a_path.count)).max (a_path.last_index_of ('\', a_path.count)) + 1
			Result := a_path.substring (l_start, a_path.count)
		end

feature {NONE} -- Implementation

	application: GUI_APPLICATION
	control: separate DRUMS_PLAYER_CONTROL
	worker: separate DRUMS_AUDIO_WORKER
	analysis_control: separate DRUMS_ANALYSIS_CONTROL
			-- Shared with the analyzer, which separates the drums of each song (step 3b).
	analysis: DRUMS_ANALYSIS_CLIENT
			-- The window's side of the analyzer.
	shown_analysis_note: STRING_32
			-- The analyzer's note on show.
	shown_analysis_serial: INTEGER
			-- The analyzer's answer last shown.
	timer: detachable GUI_TIMER
	canvas: GUI_CANVAS
	open_button, play_button, start_button, slower_button, faster_button, ladder_button: GUI_BUTTON
	set_a_button, set_b_button, loop_button, clear_button, count_button, tap_button: GUI_BUTTON
	speed_label, status_label: GUI_LABEL

	song_path, song_title, shown_error, snapshot_path: STRING_32
	font_family: STRING
	shown_serial, awaited_serial: INTEGER
	is_loading: BOOLEAN
	is_pressing, is_dragging: BOOLEAN
	press_x, drag_x: INTEGER
	layer_dim, layer_lit, snapshot_view: detachable CAIRO_SURFACE
	video: VIDEO_FEED_CLIENT
			-- The video's pictures, decoded on processors of their own.
	has_video: BOOLEAN
			-- Is the song a video file?
	video_surface: detachable CAIRO_SURFACE
			-- Its last picture.
	video_width, video_height: INTEGER
			-- The picture size asked of it.
	video_error_shown: BOOLEAN
			-- Was its problem put in the status line?
	score: detachable DRUM_SCORE
			-- The drum part beside the song, if any.
	score_path: STRING_32
			-- Where it came from.
	score_note: STRING_32
			-- What the status line says about it.
	score_sticking: STRING_8
			-- The sticking its file marks (a MusicXML chart's fingerings), as DRUM_STICKING text.
		attribute
			create Result.make_empty
		end
	import_note: STRING_32
			-- How `imported_score' read the last file.
		attribute
			create Result.make_empty
		end
	import_error: STRING_32
			-- Why it could not.
		attribute
			create Result.make_empty
		end
	import_sticking: STRING_8
			-- The sticking that file marks.
		attribute
			create Result.make_empty
		end
	lane_view: DRUMS_LANE_VIEW
			-- Draws it as lanes.
	kit_view: DRUMS_KIT_VIEW
			-- Draws it as Larry's kit, played.
	notation_view: DRUMS_NOTATION_VIEW
			-- Draws it as sheet music (step 2f).
	view_button: GUI_BUTTON
			-- Switches between the kit, the lanes, or both.
	sticking_button: GUI_BUTTON
			-- Opens the stickings of the fill at the cursor.
	drums_button: GUI_BUTTON
			-- The whole song, the drums alone, or the song without its drums (step 3c).
	chosen_drums_mode: INTEGER
			-- The drums mode last asked for ({DRUMS_PLAYER_CONTROL} constants).
	attached_stem_serial: INTEGER
			-- The analyzer's answer whose stem was last given to the worker.
	hits_note: STRING_32
			-- What to say about the drum notes when the analyzer's answer is shown.
		attribute
			create Result.make_empty
		end
	gridded_serial: INTEGER
			-- The analyzer's answer whose beats last made the bars.
	export_button: GUI_BUTTON
			-- Saves the drum part as MusicXML or MIDI.
	undo_button: GUI_BUTTON
			-- Takes back the last change to the drum part (step 3f).
	notes_button: GUI_BUTTON
			-- Has the drums of recordings written out as notes, once the model's license is accepted (step 3e).
	noted_serial: INTEGER
			-- The analyzer's answer whose hits were last put in the drum part.
	kept_sticking: detachable DRUM_STICKING
			-- The hands for `score', with the user's choices.
	part_lettered: detachable DRUMS_HAND_MARKS
			-- The lettered view last drawn beside the kit (lanes or notation), if any.
	part_left, part_top, part_width, part_height: INTEGER
			-- Where it was drawn, in device pixels.
	is_choosing: BOOLEAN
			-- Is the chooser of stickings open?
	chooser_passage: detachable DRUM_STICKING_PASSAGE
			-- The fill it is for.
	chooser_rows: ARRAYED_LIST [TUPLE [top, bottom: REAL_64; choice: INTEGER]]
			-- Its rows as last drawn (choice 0 is "Back to the default").
	chooser_box: TUPLE [left, top, right, bottom: REAL_64]
			-- Its card as last drawn.
		attribute
			Result := [0.0, 0.0, 0.0, 0.0]
		end
	view_mode: INTEGER
			-- `View_both', `View_kit' or `View_lanes'.
	shown_note: STRING_32
			-- The worker's loading note as last shown.
		attribute
			Result := ""
		end

	loading_text: STRING_32
			-- What the window says while a song loads: the worker's note when it has one (the kit downloading).
		do
			if client.loading_note.is_empty then
				Result := {STRING_32} "Loading " + song_title + {STRING_32} "%/8230/"
			else
				Result := client.loading_note + {STRING_32} "%/8230/"
			end
		end

	kit_name: STRING_32
			-- The name of the kit `kit_folder' found.
		attribute
			Result := ""
		end
	layer_width, layer_height: INTEGER
	snapshot_seconds, snapshot_started_at, snapshot_loop_seconds: REAL_64
	snapshot_speed: INTEGER
	frames_folder: STRING_32
	frame_list: STRING_32
	frame_count: INTEGER
	last_frame_at: REAL_64

	launch_analyzer (a_analyzer: separate DRUMS_ANALYZER; a_control: separate DRUMS_ANALYSIS_CONTROL)
			-- Give the analyzer its control and start its run on its own processor.
		do
			a_analyzer.attach_control (a_control)
			a_analyzer.run
		end

	launch (a_worker: separate DRUMS_AUDIO_WORKER; a_control: separate DRUMS_PLAYER_CONTROL)
			-- Give the worker its control and start its run on its own processor.
		do
			a_worker.attach_control (a_control)
			a_worker.run
		end

feature {NONE} -- Constants

	Window_width: INTEGER = 1100
	Window_height: INTEGER = 780
	Timer_ms: INTEGER = 15
	Wave_strip: INTEGER = 120
			-- Logical height of the waveform strip below a video.
	Video_background: NATURAL_32 = 0x0E0F12
	Video_extensions: ARRAY [STRING_32]
			-- Files with a picture.
		once
			Result := <<{STRING_32} "mp4", {STRING_32} "m4v", {STRING_32} "mov", {STRING_32} "mkv", {STRING_32} "webm", {STRING_32} "avi", {STRING_32} "wmv">>
		end
	Score_extensions: ARRAY [STRING_32]
			-- MIDI files.
		once
			Result := <<{STRING_32} ".mid", {STRING_32} ".midi">>
		end
	Musicxml_extensions: ARRAY [STRING_32]
			-- MusicXML files.
		once
			Result := <<{STRING_32} ".musicxml", {STRING_32} ".xml">>
		end
	Part_extensions: ARRAY [STRING_32]
			-- Files a drum part comes in: MIDI, then MusicXML.
		once
			Result := <<{STRING_32} ".mid", {STRING_32} ".midi", {STRING_32} ".musicxml", {STRING_32} ".xml">>
		end
	Song_extensions: ARRAY [STRING_32]
			-- What a song beside a MIDI file may be.
		once
			Result := <<{STRING_32} ".wav", {STRING_32} ".mp3", {STRING_32} ".flac", {STRING_32} ".m4a", {STRING_32} ".ogg", {STRING_32} ".aiff",
				{STRING_32} ".mp4", {STRING_32} ".mov", {STRING_32} ".mkv">>
		end
	View_both: INTEGER = 1
	View_kit: INTEGER = 2
	View_lanes: INTEGER = 3
	View_kit_notation: INTEGER = 4
	View_notation: INTEGER = 5
	Peak_buckets: INTEGER = 8000
	Nudge_seconds: REAL_64 = 5.0
	Drag_threshold: INTEGER = 5
	Background: NATURAL_32 = 0x1C1E24
	Wave_dim: NATURAL_32 = 0x3E5C8F
	Wave_lit: NATURAL_32 = 0x8FB8FF

	Key_escape: INTEGER = 0xFF1B
	Key_backspace: INTEGER = 0xFF08
	Key_delete: INTEGER = 0xFFFF
	Key_page_up: INTEGER = 0xFF55
	Key_page_down: INTEGER = 0xFF56
	Key_home: INTEGER = 0xFF50
	Key_left: INTEGER = 0xFF51
	Key_up: INTEGER = 0xFF52
	Key_right: INTEGER = 0xFF53
	Key_pad_minus: INTEGER = 0xFFAD
	Key_pad_plus: INTEGER = 0xFFAB

invariant
	state_attached: state /= Void
	loop_needs_ends: loop_on implies state.has_loop

end
