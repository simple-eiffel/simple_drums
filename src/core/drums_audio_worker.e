note
	description: "[
		The audio worker of the practice player. It runs on its own SCOOP processor (create it as a
		separate object and call `run'), so nothing a window does can stall the sound. It never calls
		into the window: it talks to the window only through the DRUMS_PLAYER_CONTROL they share,
		holding that object for one short call at a time.

		One turn of `run': take the waiting commands, apply them in order, keep the output topped up
		to a lead of about 100 milliseconds, publish the status, sleep about 5 milliseconds.

		Topping up: whenever the output holds less than the lead and has room for a block, the worker
		renders a block of 512 frames with STRETCH_PLAYER, mixes in the count-in clicks, converts to
		16 bits with clipping (all in C) and writes it. A command takes effect at the next block it
		renders, so it is heard after the audio already waiting in the output (the lead), at most.
		Pause fades out over 5 milliseconds and stops writing; resume fades in over 5 milliseconds.

		Count-in: when play starts at the start of a loop, and before each later pass when the count-in
		is for each pass, the worker plays `count_in_beats' clicks (accent on beat 1) at the tempo, with
		no song audio, and the first song frame comes exactly one beat after the last click. The beat is
		60 / bpm / speed seconds, so a slower song gets a slower count-in. When each pass is counted
		in, the worker ends each pass itself (the last 5 milliseconds fade out) and seeks back to the
		loop start; otherwise STRETCH_PLAYER loops with its own cross-fade.

		The audible position: the output reports how many frames it has played; the worker keeps a
		table of (output frame, song position) for every piece it wrote and reads the song position at
		that count, so the cursor is where the loudspeaker is, not where the worker has rendered to
		(about 100 milliseconds ahead). An output that cannot say what it has played (has_play_position
		false) is read as written frames minus buffered frames.

		The output comes from `new_sink', a factory feature: it opens the default device at the
		song's rate. A test worker redefines it to give a memory sink.

		Drums solo and muted (step 3c): asked to attach a drum stem (a float WAV at the song's rate,
		from the analyzer), the worker reads it a piece per turn (`Stem_piece_frames') with plain file
		reads (DRUMS_FLOAT_WAV_READER: the platform decoders stalled up to 55 ms at fixed places), so
		playback never waits on the disk, then gives it to the stretched player as the stretcher's companion.
		The drums mode then picks the mix, switched over 10 milliseconds at the next block. A stem for
		an earlier song (a load has finished since it was asked for) is ignored. A new song starts with
		no stem and the whole song heard.
	]"
	author: "Larry Rix"

class
	DRUMS_AUDIO_WORKER

inherit
	DRUMS_KERNELS

create
	make

feature {NONE} -- Initialization

	make
			-- A worker with no control yet: call `attach_control' (from a routine that holds the control), then `run'.
		do
			create pending.make (16)
			create song.make
			create error_text.make_empty
			create environment
			create e_start.make_filled (0, 1, Table_size)
			create e_count.make_filled (0, 1, Table_size)
			create e_beat.make_filled (0, 1, Table_size)
			create e_pos_a.make_filled (0.0, 1, Table_size)
			create e_pos_b.make_filled (0.0, 1, Table_size)
			create e_wrap_end.make_filled (0.0, 1, Table_size)
			create e_wrap_len.make_filled (0.0, 1, Table_size)
			speed_percent := 100
			peak_buckets := 1000
			count_in_beats := 4
			count_in_each_pass := True
			create mix.make (8)
		ensure
			idle: not is_playing and not is_loaded and not has_finished
		end

feature -- Running

	attach_control (a_control: separate DRUMS_PLAYER_CONTROL)
			-- Use `a_control' for commands and status.
		do
			control := a_control
		ensure
			attached_control: control /= Void
		end

	run
			-- Work until a quit command: take commands, keep the output topped up, publish, sleep.
		do
			from
			until
				quit_requested
			loop
				turn
				if not quit_requested then
					environment.sleep (Idle_nanoseconds)
				end
			end
			shut_down
			tell_finished
			has_finished := True
		ensure
			finished: has_finished
		end

	turn
			-- One turn of the run: take the commands, apply them, top the output up, publish. A test that owns the worker
			-- calls this itself, on its own processor, to step the worker without a thread.
		do
			take_commands
			apply_commands
			top_up
			read_stem_piece
			tell_status
		end

	has_finished: BOOLEAN
			-- Has `run' returned? (A query from another processor waits until it has.)

feature -- Status

	is_playing: BOOLEAN
			-- Is the song playing, counting in included?

	is_loaded: BOOLEAN
			-- Is a song ready?
		do
			Result := player /= Void
		end

	underrun_count: INTEGER
			-- Times the output ran dry while playing.

	speed_change_delay: INTEGER
			-- Output frames from the next block until the player applies the speed last set (its next frame boundary).

	written_frames: INTEGER_64
			-- Frames handed to the output since the song was loaded.

	has_stem: BOOLEAN
			-- Is the song's drum stem attached?

	is_reading_stem: BOOLEAN
			-- Is a drum stem being read, a piece per turn?
		do
			Result := stem_reader /= Void
		end

	drums_mode: INTEGER
			-- What is heard ({DRUMS_PLAYER_CONTROL}.Drums_all, Drums_solo or Drums_muted).

	stem_pieces: INTEGER
			-- Pieces the last stem took to read.

	longest_stem_piece_seconds: REAL_64
			-- The longest a piece of a stem took to read and copy, since the worker was made.

	block_frames: INTEGER
			-- Frames rendered at a time.
		do
			Result := Block_frames_constant
		end

	lead_frames: INTEGER
			-- Frames the worker keeps queued in the output ahead of what is heard (about 100 milliseconds).
		require
			loaded: is_loaded
		do
			Result := rate // 10
		ensure
			about_a_tenth: Result * 10 <= rate
		end

feature -- Direct use (tests and tools that own the worker; `run' does the same through the control)

	load_now (a_path: READABLE_STRING_GENERAL)
			-- Load the song at `a_path' at once (what the load command does).
		require
			path_given: not a_path.is_empty
		do
			do_load (a_path.to_string_32)
		end

	attach_stem_now (a_path: READABLE_STRING_GENERAL)
			-- Start reading the drum stem at `a_path' for the song held (what the attach command does, without the check
			-- that it is for this song); `turn' reads it.
		require
			path_given: not a_path.is_empty
		do
			begin_stem (a_path.to_string_32)
		end

	set_drums_mode_now (a_mode: INTEGER)
			-- What the drums-mode command does.
		require
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		do
			do_set_drums_mode (a_mode)
		end

	time_block (a_frames: INTEGER): REAL_64
			-- Render, mix and convert `a_frames' of the next output, without writing it, and say how many seconds that took.
		require
			loaded: is_loaded
			frames_valid: a_frames >= 1 and a_frames <= Block_frames_constant
		local
			l_start: REAL_64
		do
			l_start := now_seconds
			produce (a_frames)
			convert_block (produced, False)
			Result := now_seconds - l_start
			if song_ended then
				seek_to_frame (0)
				song_ended := False
			end
		ensure
			not_negative: Result >= 0.0
		end

feature {NONE} -- Output (the factory)

	new_sink (a_rate, a_channels: INTEGER): detachable AUDIO_SINK
			-- An output for `a_channels' channels of 16-bit frames at `a_rate'; Void when none can be opened.
			-- The default is the default output device; a test worker redefines this to give a memory sink.
		require
			rate_valid: a_rate > 0
			channels_valid: a_channels >= 1 and a_channels <= 2
		local
			l_audio: SIMPLE_AUDIO
			l_stream: detachable AUDIO_STREAM
		do
			if attached audio_system as al_audio then
				l_audio := al_audio
			else
				create l_audio.make
				audio_system := l_audio
			end
			if attached l_audio.default_output as al_device then
				l_stream := l_audio.create_output_stream (al_device, a_rate, a_channels, 16)
				if attached l_stream as al_stream then
					create {AUDIO_STREAM_SINK} Result.make (al_stream)
				end
			end
		ensure
			format_when_given: attached Result as al_sink implies (al_sink.sample_rate = a_rate and al_sink.channels = a_channels and al_sink.bits_per_sample = 16)
		end

	audio_system: detachable SIMPLE_AUDIO
			-- Kept alive while its streams are in use (its disposal releases the audio system).

feature {NONE} -- Commands

	fetch_commands (a_control: separate DRUMS_PLAYER_CONTROL)
			-- Copy the waiting commands out of `a_control' and clear them there.
		local
			i, j, n, l_length: INTEGER
			l_text: STRING_32
		do
			n := a_control.pending_count
			from i := 1 until i > n loop
				l_length := a_control.text_count_at (i)
				create l_text.make (l_length)
				from j := 1 until j > l_length loop
					l_text.extend (a_control.text_code_at (i, j).to_character_32)
					j := j + 1
				end
				pending.extend (create {DRUMS_COMMAND}.make (a_control.kind_at (i), l_text, a_control.first_at (i), a_control.second_at (i), a_control.number_at (i), a_control.flag_at (i)))
				i := i + 1
			end
			if n > 0 then
				a_control.clear_pending
			end
		end

	apply_commands
			-- Apply the copied commands in order.
		local
			l_command: DRUMS_COMMAND
		do
			from
			until
				pending.is_empty or quit_requested
			loop
				l_command := pending.first
				pending.start
				pending.remove
				apply (l_command)
			end
		end

	apply (a_command: DRUMS_COMMAND)
			-- Apply one command.
		do
			inspect
				a_command.kind
			when 1 then
				tell_loading (True)
				do_load (a_command.text)
				tell_loading (False)
			when 2 then
				do_play
			when 3 then
				do_pause
			when 4 then
				if is_playing and not ramp_down_pending then
					do_pause
				else
					do_play
				end
			when 5 then
				do_seek (a_command.first)
			when 6 then
				do_set_speed (a_command.number)
			when 7 then
				do_set_loop (a_command.first, a_command.second)
			when 8 then
				do_clear_loop
			when 9 then
				do_set_count_in (a_command.number, a_command.flag, a_command.first)
			when 10 then
				quit_requested := True
			when 11 then
				peak_buckets := a_command.number
				tell_peak_buckets (a_command.number)
			when 12 then
				if a_command.number = songs_told then
					begin_stem (a_command.text)
				end
			when 13 then
				if a_command.number >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_command.number <= {DRUMS_PLAYER_CONTROL}.Drums_muted then
					do_set_drums_mode (a_command.number)
				end
			else
				do_nothing
			end
		end

	do_load (a_path: STRING_32)
			-- Decode `a_path' (or render it, for a drum part's performance file), make the player, the click, the buffers,
			-- the peaks and the output.
		local
			l_peaks: MANAGED_POINTER
			l_buckets: INTEGER
		do
			stop_output_for_new_song
			drop_stem
			drums_mode := {DRUMS_PLAYER_CONTROL}.Drums_all
			player := Void
			if a_path.ends_with (Performance_extension) then
				load_performance (a_path)
			else
				song.load (a_path)
				if song.is_loaded then
					create {DRUMS_STRETCHED_PLAYER} player.make (song.source)
				end
			end
			if song.is_loaded and player /= Void then
				rate := song.sample_rate
				channels := song.channels
				create click.make (rate, channels)
				create mix.make (Block_frames_constant * channels * 4)
				create pcm.make (Block_frames_constant, channels, 16)
				if attached player as al_player and then speed_percent /= 100 then
					al_player.set_speed (speed_percent / 100.0)
				end
				l_buckets := peak_buckets.min (song.frame_count)
				l_peaks := song.peaks (l_buckets)
				prepare_sink
				set_error ("")
				if sink = Void then
					set_error ("No audio output device could be opened")
				end
				tell_song (True, song.duration, rate, channels, l_peaks.item, l_buckets)
			else
				player := Void
				click := Void
				set_error (song.last_error)
				create l_peaks.make (8)
				tell_song (False, 0.0, 0, 0, l_peaks.item, 0)
			end
		end

	load_performance (a_path: STRING_32)
			-- Read the performance file `a_path', the kit it names (kept for the next one on the same kit), render it at its
			-- own speed for the waveform, and play it with a DRUM_SAMPLER: the samples mixed live at the practice speed.
			-- When it names the downloaded kit's home and the kit is not there yet, fetch it first (DRUM_KIT_DOWNLOAD),
			-- telling the window while it waits.
		local
			l_performance: DRUM_PERFORMANCE
			l_render: DRUM_SCORE_RENDER
			l_sampler: DRUM_SAMPLER
			l_kit: detachable DRUM_KIT
			l_download: DRUM_KIT_DOWNLOAD
			l_note: STRING_32
		do
			create l_performance.make_from_file (a_path)
			create l_download.make
			if l_performance.has_error then
				song.reject (l_performance.last_error)
			elseif l_performance.kit_folder.is_empty then
				song.reject ("The performance names no kit")
			else
				if l_download.home.name.same_string (l_performance.kit_folder) and then not l_download.is_installed then
					l_note := {STRING_32} "Downloading the drum kit (" + l_download.Kit_name + {STRING_32} ", about "
						+ l_download.Megabytes.out + {STRING_32} " megabytes, only this once)"
					tell_loading_note (l_note)
					l_download.set_progress_action (agent tell_download_progress (l_note, ?, ?))
					l_download.fetch
					tell_loading_note ("")
				end
				if l_download.has_error then
					song.reject (l_download.last_error)
				else
					if attached kit as al_kit and then al_kit.folder.name.same_string (l_performance.kit_folder) then
						l_kit := al_kit
					else
						kit := Void
						create l_kit.make_from_folder (l_performance.kit_folder)
					end
					if l_kit.has_error then
						song.reject (l_kit.last_error)
					else
						kit := l_kit
						create l_render.make (l_kit)
						song.load_buffer (l_render.render_performance (l_performance), title_of_performance (a_path))
						create l_sampler.make (l_kit, l_performance, l_render.Tail_seconds)
						l_sampler.set_gain (l_render.gain_applied)
						player := l_sampler
					end
				end
			end
		ensure
			player_when_loaded: song.is_loaded = (player /= Void)
		end

	title_of_performance (a_path: STRING_32): STRING_32
			-- The song's name: the file's name without its folder and `Performance_extension'.
		local
			i, l_start: INTEGER
		do
			l_start := 1
			from i := 1 until i > a_path.count loop
				if a_path [i] = '/' or a_path [i] = '%/92/' then
					l_start := i + 1
				end
				i := i + 1
			end
			Result := a_path.substring (l_start, (a_path.count - Performance_extension.count).max (l_start))
			if Result.is_empty then
				Result := {STRING_32} "drum part"
			end
		ensure
			not_empty: not Result.is_empty
		end

	stop_output_for_new_song
			-- Stop playing and forget the old song's blocks before a new load.
		do
			is_playing := False
			ramp_down_pending := False
			resume_ramp := False
			in_count_in := False
			song_ended := False
			loop_set := False
			held_position := 0.0
			written_frames := 0
			clock_valid := False
			clock_trim := 0.0
			e_total := 0
			if attached sink as al_sink and then al_sink.is_ready and then al_sink.is_started then
				al_sink.discard_buffered
				write_head := now_played
			end
		end

	prepare_sink
			-- Make the output match the song's rate and channels, keeping the one in use when it already does.
		do
			if attached sink as al_sink and then not (al_sink.is_ready and al_sink.sample_rate = rate and al_sink.channels = channels) then
				if al_sink.is_ready then
					if al_sink.is_started then
						al_sink.stop
					end
					al_sink.close
				end
				sink := Void
			end
			if sink = Void then
				sink := new_sink (rate, channels)
				write_head := 0
			end
		end

	do_play
			-- Start or resume playing; begin a count-in when one is due.
		do
			if attached player as al_player and then attached sink as al_sink and then al_sink.is_ready then
				if not is_playing then
					if not in_count_in then
						if al_player.is_at_end then
							seek_to_frame (start_frame)
						end
						if count_in_beats > 0 and then loop_set and then (al_player.timeline_position - loop_a_frame).abs <= rate * 0.01 then
							begin_count_in
						end
					end
					if resume_ramp then
						ramp_up_left := Ramp_frames
					end
					resume_ramp := False
					song_ended := False
					write_refused := False
					snap_pending := True
					is_playing := True
					if not al_sink.is_started then
						al_sink.start
					end
				elseif ramp_down_pending then
					ramp_down_pending := False
				end
			elseif is_loaded then
				set_error ("No audio output device could be opened")
			else
				set_error ("Load a song first")
			end
		end

	do_pause
			-- Fade out over 5 milliseconds at the next block, then stop writing.
		do
			if is_playing then
				ramp_down_pending := True
			end
		end

	do_seek (a_seconds: REAL_64)
			-- Go to `a_seconds' at once: what is queued in the output is thrown away.
		do
			if is_loaded then
				seek_to_frame (frame_of (a_seconds))
				in_count_in := False
				song_ended := False
				ramp_down_pending := False
				snap_pending := True
				if attached sink as al_sink and then al_sink.is_ready then
					al_sink.discard_buffered
					write_head := now_played
				end
				e_total := 0
				if attached player as al_player then
					held_position := al_player.timeline_position / rate
				end
			end
		end

	do_set_speed (a_percent: INTEGER)
			-- Change the speed; it takes effect at the next frame boundary of the next block.
		do
			speed_percent := a_percent
			if attached player as al_player then
				al_player.set_speed (a_percent / 100.0)
				speed_change_delay := al_player.frames_to_speed_change
			end
		end

	do_set_loop (a_start, a_end: REAL_64)
			-- Loop between two seconds.
		local
			l_a, l_b: INTEGER
		do
			if is_loaded then
				l_a := frame_of (a_start)
				l_b := frame_of (a_end)
				if l_b > song.frame_count or l_b - l_a < Minimum_loop_frames then
					set_error ("The loop is outside the song or too short")
				else
					loop_a_frame := l_a
					loop_b_frame := l_b
					loop_set := True
					apply_loop
				end
			end
		end

	do_clear_loop
			-- Leave the loop.
		do
			loop_set := False
			in_count_in := False
			apply_loop
		end

	do_set_count_in (a_beats: INTEGER; a_each_pass: BOOLEAN; a_bpm: REAL_64)
			-- Choose the count-in.
		do
			count_in_beats := a_beats
			count_in_each_pass := a_each_pass
			count_in_bpm := a_bpm
			apply_loop
		end

	apply_loop
			-- Give the player its loop, unless every pass is counted in (then the worker ends each pass itself).
		do
			if attached player as al_player then
				if loop_set and not is_pass_mode then
					al_player.set_loop (loop_a_frame, loop_b_frame)
				else
					al_player.clear_loop
				end
			end
		end

	is_pass_mode: BOOLEAN
			-- Does the worker end each pass of the loop itself, to count in before the next?
		do
			Result := loop_set and count_in_beats > 0 and count_in_each_pass
		end

	do_set_drums_mode (a_mode: INTEGER)
			-- Hear the whole song, the drums alone, or the song without its drums: at once when the stem is attached,
			-- when it is attached otherwise.
		require
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		do
			drums_mode := a_mode
			if has_stem and then attached {DRUMS_STRETCHED_PLAYER} player as al_player then
				al_player.set_drums_mode (a_mode)
			end
			tell_stem
		ensure
			mode_set: drums_mode = a_mode
		end

feature {NONE} -- Drum stem

	begin_stem (a_path: STRING_32)
			-- Open the drum stem at `a_path' to read a piece per turn; a stem that is not a stereo float WAV at the song's
			-- rate and length (within a tenth of a second) is refused with an error. Only a recording takes a stem.
		local
			l_reader: DRUMS_FLOAT_WAV_READER
		do
			drop_stem
			if attached {DRUMS_STRETCHED_PLAYER} player then
				create l_reader.make
				l_reader.open (create {PATH}.make_from_string (a_path))
				if not l_reader.is_open then
					set_error ({STRING_32} "The drum stem cannot be read: " + l_reader.last_error)
				elseif l_reader.sample_rate /= rate or l_reader.channels /= 2 or (l_reader.frames - song.frame_count).abs > rate // 10 then
					l_reader.close
					set_error ("The drum stem does not match the song")
				else
					stem_reader := l_reader
					create stem_source.make (channels, rate, song.frame_count)
					if channels /= 2 then
						create stem_buffer.make (Stem_piece_frames * 8)
					end
					stem_filled := 0
					stem_pieces := 0
				end
			end
			tell_stem
		end

	read_stem_piece
			-- Read the next piece of the stem being read straight into the stem; at its end, attach it (with the drums
			-- mode) or report why not.
		local
			l_start: REAL_64
			l_count, l_read: INTEGER
		do
			if attached stem_reader as al_reader and attached stem_source as al_stem then
				l_start := now_seconds
				l_count := Stem_piece_frames.min (al_stem.frames - stem_filled).min (al_reader.frames - al_reader.position)
				if l_count > 0 then
					if channels = 2 then
						l_read := al_reader.read (al_stem.data, stem_filled * 8, l_count)
					elseif attached stem_buffer as al_buffer then
						l_read := al_reader.read (al_buffer, 0, l_count)
						stereo_to_mono (al_buffer.item, l_read, al_stem.data.item + stem_filled * 4)
					end
					stem_filled := stem_filled + l_read
					stem_pieces := stem_pieces + 1
				end
				if l_count <= 0 or al_reader.has_error then
					al_reader.close
					stem_reader := Void
					stem_buffer := Void
					if al_reader.has_error then
						set_error ({STRING_32} "The drum stem could not be read to the end: " + al_reader.last_error)
						drop_stem
					elseif (stem_filled - al_stem.frames).abs > rate // 10 then
						set_error ("The drum stem does not match the song")
						drop_stem
					elseif attached {DRUMS_STRETCHED_PLAYER} player as al_player then
						al_player.attach_stem (al_stem)
						al_player.set_drums_mode (drums_mode)
						has_stem := True
					end
					tell_stem
				end
				longest_stem_piece_seconds := longest_stem_piece_seconds.max (now_seconds - l_start)
			end
		end

	drop_stem
			-- Stop reading a stem and let the attached one go.
		do
			if attached stem_reader as al_reader then
				al_reader.close
			end
			stem_reader := Void
			stem_buffer := Void
			if attached {DRUMS_STRETCHED_PLAYER} player as al_player and then al_player.has_stem then
				al_player.detach_stem
			end
			stem_source := Void
			stem_filled := 0
			has_stem := False
		ensure
			none: not has_stem and not is_reading_stem
		end

	tell_stem
			-- Tell the control the stem's state and the mode.
		local
			l_state: INTEGER
		do
			if has_stem then
				l_state := {DRUMS_PLAYER_CONTROL}.Stem_ready
			elseif is_reading_stem then
				l_state := {DRUMS_PLAYER_CONTROL}.Stem_reading
			end
			if attached control as al_control then
				announce_stem (al_control, l_state, drums_mode)
			end
		end

	announce_stem (a_control: separate DRUMS_PLAYER_CONTROL; a_state, a_mode: INTEGER)
			-- Publish the stem's state and the mode.
		require
			state_valid: a_state >= {DRUMS_PLAYER_CONTROL}.Stem_none and a_state <= {DRUMS_PLAYER_CONTROL}.Stem_ready
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		do
			a_control.publish_stem (a_state, a_mode)
		end

feature {NONE} -- Topping up

	top_up
			-- Write blocks while the output holds less than the lead and has room. The control is looked at again
			-- after every block, so a command takes effect at the next block, not at the next turn.
		local
			l_going, l_first: BOOLEAN
		do
			l_going := True
			l_first := True
			from
			until
				not l_going or quit_requested
			loop
				if is_playing and then attached sink as al_sink and then al_sink.is_ready and then al_sink.is_started then
					if l_first then
						check_underrun (al_sink)
						l_first := False
					end
					if not write_refused and (ramp_down_pending or al_sink.buffered_frames < lead_frames) and al_sink.available_frames >= Block_frames_constant then
						write_block (al_sink)
						take_commands
						apply_commands
					else
						l_going := False
					end
				else
					l_going := False
					if not is_playing then
						starving := False
					end
				end
			end
		end

	check_underrun (a_sink: AUDIO_SINK)
			-- Count a stretch of dry output once.
		do
			if written_frames > 0 and a_sink.buffered_frames = 0 then
				if not starving then
					underrun_count := underrun_count + 1
					starving := True
				end
			else
				starving := False
			end
		end

	write_block (a_sink: AUDIO_SINK)
			-- Render, mix, convert and write one block (the short fade-out block when a pause is waiting).
		local
			l_frames, l_written: INTEGER
			l_fading_out: BOOLEAN
		do
			if a_sink.buffered_frames = 0 then
				write_head := write_head.max (now_played)
			end
			l_frames := Block_frames_constant
			l_fading_out := ramp_down_pending
			if l_fading_out then
				l_frames := Ramp_frames
			end
			produce (l_frames)
			convert_block (produced, l_fading_out)
			if produced > 0 and attached pcm as al_pcm then
				l_written := a_sink.write_frames (al_pcm, 0, produced)
				write_head := write_head + l_written
				written_frames := written_frames + l_written
				write_refused := l_written = 0
			end
			if l_fading_out then
				ramp_down_pending := False
				is_playing := False
				resume_ramp := True
			end
			if song_ended then
				song_ended := False
				is_playing := False
			end
		end

	produce (a_frames: INTEGER)
			-- Fill `mix' with the next `a_frames' of output (fewer when the song ends): count-in clicks and song audio,
			-- and note each piece in the position table. Sets `produced'.
		local
			l_done, l_piece, l_remaining, l_beat, l_offset, l_valid, i: INTEGER
			l_before, l_after: REAL_64
			l_target: POINTER
			l_wrapped, l_pass_ends: BOOLEAN
			l_speed: REAL_64
			l_wrap_end, l_wrap_len, l_pos_b: REAL_64
		do
			produced := 0
			if attached player as al_player and then attached click as al_click then
				from
					l_done := 0
				until
					l_done >= a_frames or song_ended
				loop
					l_target := mix.item + l_done * channels * 4
					if in_count_in then
						l_beat := count_in_position // count_in_interval
						l_piece := (a_frames - l_done).min (count_in_total - count_in_position).min (count_in_interval - count_in_position \\ count_in_interval)
						l_target.memory_set (0, l_piece * channels * 4)
						from i := 0 until i >= count_in_beats loop
							l_offset := i * count_in_interval - count_in_position
							if l_offset < l_piece and l_offset + al_click.click_frames > 0 then
								al_click.mix_into (l_target, l_piece, l_offset, i = 0)
							end
							i := i + 1
						end
						record_piece (l_done, l_piece, held_loop_start_seconds, held_loop_start_seconds, l_beat + 1, 0.0, 0.0)
						count_in_position := count_in_position + l_piece
						l_done := l_done + l_piece
						if count_in_position >= count_in_total then
							in_count_in := False
						end
					else
						l_speed := al_player.speed
						l_piece := a_frames - l_done
						l_pass_ends := False
						l_remaining := 0
						if is_pass_mode then
							l_remaining := ((loop_b_frame - al_player.timeline_position) / l_speed - Pass_epsilon).ceiling
							if l_remaining <= 0 then
								start_pass
								l_piece := 0
							else
								l_piece := l_piece.min (l_remaining)
								l_pass_ends := l_remaining - Ramp_frames < l_piece
							end
						elseif al_player.is_at_end then
							song_ended := True
							l_piece := 0
						end
						if l_piece > 0 then
							l_before := al_player.timeline_position
							al_player.render (l_target, l_piece)
							l_after := al_player.timeline_position
							l_valid := l_piece
							if not loop_set and then al_player.is_at_end then
								l_valid := al_player.last_render_audio_frames
								song_ended := True
							end
							l_wrapped := l_after < l_before and loop_set and not is_pass_mode
							l_wrap_end := 0.0
							l_wrap_len := 0.0
							l_pos_b := l_after / rate
							if l_wrapped then
								l_wrap_end := loop_b_frame / rate
								l_wrap_len := (loop_b_frame - loop_a_frame) / rate
								l_pos_b := l_pos_b + l_wrap_len
							end
							if l_valid > 0 then
								record_piece (l_done, l_valid, l_before / rate, l_pos_b, 0, l_wrap_end, l_wrap_len)
							end
							if l_pass_ends then
								fade_pass_end (l_target, l_piece, l_remaining)
							end
							l_done := l_done + l_valid
							held_position := l_after / rate
						end
					end
				end
			end
			produced := l_done
		ensure
			bounded: produced >= 0 and produced <= a_frames
		end

	fade_pass_end (a_target: POINTER; a_piece, a_remaining: INTEGER)
			-- Fade the last 5 milliseconds of a pass out. `a_remaining' frames of the pass were left when the piece began.
		local
			l_first: INTEGER
		do
			l_first := (a_remaining - Ramp_frames).max (0)
			if l_first < a_piece then
				ramp_gain (a_target + l_first * channels * 4, a_piece - l_first, channels, (a_remaining - l_first) / Ramp_frames, (a_remaining - a_piece) / Ramp_frames)
			end
		end

	convert_block (a_frames: INTEGER; a_fading_out: BOOLEAN)
			-- Apply the pause and resume fades to the first `a_frames' of `mix' and convert them to 16 bits in `pcm'.
		local
			l_ramp: INTEGER
		do
			if a_frames > 0 then
				if a_fading_out then
					ramp_gain (mix.item, a_frames, channels, 1.0, 0.0)
				elseif ramp_up_left > 0 then
					l_ramp := ramp_up_left.min (a_frames)
					ramp_gain (mix.item, l_ramp, channels, (Ramp_frames - ramp_up_left) / Ramp_frames, (Ramp_frames - ramp_up_left + l_ramp) / Ramp_frames)
					ramp_up_left := ramp_up_left - l_ramp
				end
				if attached pcm as al_pcm then
					float_to_pcm16 (mix.item, a_frames.to_integer_64 * channels, al_pcm.data.item)
				end
			end
		end

	start_pass
			-- The pass is over: go back to the loop start and count in again.
		do
			seek_to_frame (loop_a_frame)
			if count_in_beats > 0 then
				begin_count_in
			end
		end

	begin_count_in
			-- Start the click track: `count_in_beats' beats at the tempo, scaled by the speed.
		local
			l_bpm: REAL_64
		do
			if attached click as al_click and then attached player as al_player then
				l_bpm := count_in_bpm
				if l_bpm < 20.0 or l_bpm > 400.0 then
					l_bpm := Default_tempo
				end
				count_in_interval := al_click.beat_interval (l_bpm, al_player.speed)
				count_in_total := count_in_beats * count_in_interval
				count_in_position := 0
				held_loop_start_seconds := loop_a_frame / rate
				in_count_in := True
			end
		end

	seek_to_frame (a_frame: INTEGER)
			-- Put the player on `a_frame'.
		do
			if attached player as al_player then
				al_player.seek (a_frame.max (0).min (song.frame_count))
			end
		end

feature {NONE} -- Position table

	record_piece (a_offset, a_count: INTEGER; a_from, a_to: REAL_64; a_beat: INTEGER; a_wrap_end, a_wrap_len: REAL_64)
			-- Note that `a_count' frames written at `a_offset' into this block go from song position `a_from' to `a_to' seconds.
		local
			i: INTEGER
		do
			e_total := e_total + 1
			i := slot (e_total)
			e_start [i] := write_head + a_offset
			e_count [i] := a_count
			e_pos_a [i] := a_from
			e_pos_b [i] := a_to
			e_beat [i] := a_beat
			e_wrap_end [i] := a_wrap_end
			e_wrap_len [i] := a_wrap_len
		end

	slot (a_serial: INTEGER): INTEGER
			-- Place of piece number `a_serial' in the ring.
		do
			Result := (a_serial - 1) \\ Table_size + 1
		ensure
			in_ring: Result >= 1 and Result <= Table_size
		end

	find_audible (a_frame: INTEGER_64)
			-- Set `audible_position' and `audible_beat' for output frame `a_frame'.
		local
			k, l_found, i, l_oldest: INTEGER
			l_offset: INTEGER_64
			l_fraction, l_value: REAL_64
		do
			audible_beat := 0
			audible_position := held_position
			if e_total > 0 then
				l_oldest := (e_total - Table_size + 1).max (1)
				from
					k := e_total
				until
					k < l_oldest or l_found > 0
				loop
					if e_start [slot (k)] <= a_frame then
						l_found := k
					end
					k := k - 1
				end
				if l_found = 0 then
					i := slot (l_oldest)
					audible_position := e_pos_a [i]
					audible_beat := e_beat [i]
				else
					i := slot (l_found)
					l_offset := a_frame - e_start [i]
					audible_beat := e_beat [i]
					if l_offset >= e_count [i] then
						l_value := e_pos_b [i]
					else
						l_fraction := l_offset / e_count [i]
						l_value := e_pos_a [i] + (e_pos_b [i] - e_pos_a [i]) * l_fraction
					end
					if e_wrap_len [i] > 0.0 and l_value >= e_wrap_end [i] then
						l_value := l_value - e_wrap_len [i]
					end
					audible_position := l_value
				end
			end
		end

	output_room: INTEGER
			-- Frames the output can take now; 0 with no output.
		do
			if attached sink as al_sink and then al_sink.is_ready then
				Result := al_sink.available_frames
			end
		end

	now_played: INTEGER_64
			-- Frames the output has played: its own count, or what was written minus what is still queued.
		do
			if attached sink as al_sink and then al_sink.is_ready then
				if al_sink.has_play_position then
					Result := al_sink.played_frames
				else
					Result := (write_head - al_sink.buffered_frames).max (0)
				end
			end
		ensure
			not_negative: Result >= 0
		end

feature {NONE} -- Publishing

	take_commands
			-- Copy the waiting commands out of the control.
		do
			if attached control as al_control then
				fetch_commands (al_control)
			end
		end

	tell_status
			-- Publish the audible state to the control.
		do
			if attached control as al_control then
				publish (al_control)
			end
		end

	tell_finished
			-- Tell the control the run is over.
		do
			if attached control as al_control then
				finish (al_control)
			end
		end

	tell_loading (a_loading: BOOLEAN)
			-- Tell the control a decode starts or ends.
		do
			if attached control as al_control then
				announce_loading (al_control, a_loading)
			end
		end

	tell_loading_note (a_text: READABLE_STRING_GENERAL)
			-- Tell the control what a long load is doing now (empty when nothing worth saying).
		do
			if attached control as al_control then
				announce_loading_note (al_control, a_text)
			end
		end

	tell_download_progress (a_what: STRING_32; a_done, a_size: INTEGER_64)
			-- Tell the control that the download `a_what' has `a_done' of its `a_size' bytes.
		require
			positive_size: a_size > 0
		do
			tell_loading_note (a_what + {STRING_32} ": " + (a_done * 100 // a_size).out + {STRING_32} " percent")
		end

	tell_peak_buckets (a_count: INTEGER)
			-- Tell the control how many buckets the next load computes.
		do
			if attached control as al_control then
				announce_peak_buckets (al_control, a_count)
			end
		end

	tell_song (a_loaded: BOOLEAN; a_duration: REAL_64; a_rate, a_channels: INTEGER; a_peaks: POINTER; a_count: INTEGER)
			-- Tell the control about the new song (it counts them, as `songs_told' does here).
		do
			songs_told := songs_told + 1
			if attached control as al_control then
				announce_song (al_control, a_loaded, a_duration, a_rate, a_channels, a_peaks, a_count)
			end
		end

	publish (a_control: separate DRUMS_PLAYER_CONTROL)
			-- Publish the audible state: the position and the count-in beat are read at the smoothed clock; the raw
			-- reading (at the output's own frame count) goes along for tests and diagnostics.
		local
			l_played: INTEGER_64
		do
			l_played := now_played
			find_audible (l_played)
			raw_position := audible_position
			update_clock (l_played)
			find_audible (clock_frames.truncated_to_integer_64)
			a_control.publish_status (is_playing, audible_beat > 0, audible_beat, audible_position, raw_position, clock_wall, speed_percent, underrun_count, speed_change_delay, output_room, l_played, written_frames)
			if error_dirty then
				a_control.publish_error (error_text)
				error_dirty := False
			end
		end

	update_clock (a_played: INTEGER_64)
			-- Move the smoothed clock, which counts output frames. It runs on the wall clock at the output's rate (so
			-- the cursor and the count-in beat do not step when the device reports its position in bursts), is pulled
			-- toward the output's reading by a phase correction of dt * `Clock_phase_gain' of the error per poll and a
			-- rate trim of at most `Clock_trim_limit', and never moves backward. It snaps to the reading at play start,
			-- after a seek, when nothing is queued any more, and when the error passes `Clock_snap_seconds'.
		local
			l_wall, l_dt, l_error, l_rate, l_new: REAL_64
			l_active: BOOLEAN
		do
			l_wall := wall_clock
			l_rate := rate
			l_active := is_playing or output_queued > 0
			if not clock_valid or snap_pending or not l_active or rate <= 0 then
				clock_frames := a_played / 1
			else
				l_dt := (l_wall - clock_wall).max (0.0).min (0.5)
				l_new := clock_frames + l_dt * l_rate * (1.0 + clock_trim)
				l_error := a_played - l_new
				if l_error.abs > Clock_snap_seconds * l_rate then
					clock_frames := a_played / 1
				else
					l_new := l_new + (l_dt * Clock_phase_gain).min (1.0) * l_error
					clock_trim := (clock_trim + Clock_trim_gain * (l_error / l_rate) * l_dt).max (-Clock_trim_limit).min (Clock_trim_limit)
					clock_frames := l_new.max (clock_frames)
				end
			end
			clock_frames := clock_frames.max (0.0)
			clock_wall := l_wall
			clock_valid := True
			snap_pending := False
		ensure
			not_negative: clock_frames >= 0.0
			trim_bounded: clock_trim.abs <= Clock_trim_limit
		end

	output_queued: INTEGER
			-- Frames waiting in the output; 0 with no output.
		do
			if attached sink as al_sink and then al_sink.is_ready then
				Result := al_sink.buffered_frames
			end
		end

	wall_clock: REAL_64
			-- The monotonic wall clock, in seconds. A factory feature like `new_sink': a test worker redefines it to run a fake one.
		do
			Result := now_seconds
		end

	announce_loading (a_control: separate DRUMS_PLAYER_CONTROL; a_loading: BOOLEAN)
			-- Tell the window a decode starts or ends.
		do
			a_control.publish_loading (a_loading)
		end

	announce_loading_note (a_control: separate DRUMS_PLAYER_CONTROL; a_text: READABLE_STRING_GENERAL)
			-- Tell the window what a long load is doing.
		do
			a_control.publish_loading_note (a_text)
		end

	announce_song (a_control: separate DRUMS_PLAYER_CONTROL; a_loaded: BOOLEAN; a_duration: REAL_64; a_rate, a_channels: INTEGER; a_peaks: POINTER; a_count: INTEGER)
			-- Tell the window about the new song, and wait until the control has copied the peaks: a command on a
			-- separate object returns at once, and `a_peaks' is memory of this processor that is freed after the load.
		local
			l_serial: INTEGER
		do
			a_control.publish_song (a_loaded, a_duration, a_rate, a_channels, a_peaks, a_count)
			a_control.publish_error (error_text)
			error_dirty := False
			l_serial := a_control.song_serial
			check
				peaks_copied: l_serial >= 1
			end
		end

	announce_peak_buckets (a_control: separate DRUMS_PLAYER_CONTROL; a_count: INTEGER)
			-- Tell the control how many buckets the next load computes.
		do
			a_control.publish_peak_buckets (a_count)
		end

	finish (a_control: separate DRUMS_PLAYER_CONTROL)
			-- Tell the window the run is over.
		do
			a_control.publish_stopped
		end

	set_error (a_text: READABLE_STRING_GENERAL)
			-- Keep `a_text' to publish on the next turn.
		do
			error_text.wipe_out
			error_text.append_string_general (a_text)
			error_dirty := True
		end

	shut_down
			-- Stop and close the output.
		do
			is_playing := False
			if attached sink as al_sink and then al_sink.is_ready then
				if al_sink.is_started then
					al_sink.stop
				end
				al_sink.close
			end
			sink := Void
		end

feature {NONE} -- Conversions

	frame_of (a_seconds: REAL_64): INTEGER
			-- The frame at `a_seconds', kept inside the song.
		do
			Result := (a_seconds * rate + 0.5).floor.max (0).min (song.frame_count)
		ensure
			inside: Result >= 0 and Result <= song.frame_count
		end

	start_frame: INTEGER
			-- Where a song that ended starts again: the loop start, or the beginning.
		do
			if loop_set then
				Result := loop_a_frame
			end
		end

feature {NONE} -- State

	control: detachable separate DRUMS_PLAYER_CONTROL
			-- The shared object.

	song: DRUMS_SONG
			-- The song held.

	player: detachable DRUMS_BLOCK_PLAYER
			-- Renders the song.

	kit: detachable DRUM_KIT
			-- The recorded kit the last performance was played on, kept for the next.

	click: detachable DRUMS_CLICK
			-- The count-in clicks.

	sink: detachable AUDIO_SINK
			-- Where the sound goes.

	pcm: detachable AUDIO_BUFFER
			-- One block as 16-bit frames.

	mix: MANAGED_POINTER
			-- One block as float32 frames, before conversion.

	pending: ARRAYED_LIST [DRUMS_COMMAND]
			-- Commands taken from the control and not yet applied.

	environment: EXECUTION_ENVIRONMENT
			-- For the idle sleep.

	error_text: STRING_32
			-- The latest problem, published on the next turn.

	error_dirty: BOOLEAN
			-- Is `error_text' not yet published?

	quit_requested: BOOLEAN
			-- Has the window asked the worker to finish?

	rate, channels: INTEGER
			-- Of the song held (and so of the output).

	speed_percent, peak_buckets: INTEGER
			-- The speed in use; buckets for the next load.

	count_in_beats: INTEGER
			-- Clicks before a pass; 0 is off.

	count_in_each_pass: BOOLEAN
			-- Is every pass counted in?

	count_in_bpm: REAL_64
			-- The tempo of the count-in; outside 20 to 400 means 120.

	loop_set: BOOLEAN
			-- Is a loop in force?

	loop_a_frame, loop_b_frame: INTEGER
			-- The loop, in song frames.

	in_count_in: BOOLEAN
			-- Is the click track being written?

	count_in_interval, count_in_total, count_in_position: INTEGER
			-- Frames per beat, in the whole count-in, and written of it.

	held_loop_start_seconds: REAL_64
			-- Where the count-in cursor rests.

	ramp_down_pending: BOOLEAN
			-- Is a pause waiting for its fade-out block?

	resume_ramp: BOOLEAN
			-- Did a pause stop the sound, so the next play fades in?

	ramp_up_left: INTEGER
			-- Frames of fade-in still to apply.

	song_ended: BOOLEAN
			-- Has the song's last frame been rendered?

	write_refused: BOOLEAN
			-- Did the output take nothing from the last block (the turn stops topping up)?

	starving: BOOLEAN
			-- Is the output dry now (the stretch is counted once)?

	produced: INTEGER
			-- Frames `produce' made.

	write_head: INTEGER_64
			-- The output frame where the next written frame will be played.

	held_position: REAL_64
			-- The song position (seconds) when the table says nothing.

	audible_position: REAL_64
			-- The song position (seconds) of the frame being played.

	audible_beat: INTEGER
			-- The count-in beat being played; 0 outside a count-in.

	raw_position: REAL_64
			-- The song position (seconds) at the output's own frame count.

	clock_frames: REAL_64
			-- The smoothed clock, in output frames.

	clock_trim: REAL_64
			-- The rate trim of the smoothed clock, as a fraction.

	clock_wall: REAL_64
			-- The wall time of the last clock update.

	clock_valid, snap_pending: BOOLEAN
			-- Has the clock been set? Must it snap to the output's reading at the next update?

	e_total: INTEGER
			-- Pieces noted so far (the ring keeps the last `Table_size').

	e_start: ARRAY [INTEGER_64]
			-- Output frame of each piece.

	e_count, e_beat: ARRAY [INTEGER]
			-- Length and count-in beat of each piece.

	e_pos_a, e_pos_b, e_wrap_end, e_wrap_len: ARRAY [REAL_64]
			-- Song seconds at the piece's start and end, and the loop wrap.

	songs_told: INTEGER
			-- Loads told to the control (its `song_serial' counts the same), so a stem asked for an earlier song is known.

	stem_reader: detachable DRUMS_FLOAT_WAV_READER
			-- The drum stem being read.

	stem_buffer: detachable MANAGED_POINTER
			-- A piece of the stem before it is folded to mono (a mono song).

	stem_source: detachable STRETCH_SOURCE
			-- The drum stem in the song's format, filled a piece per turn.

	stem_filled: INTEGER
			-- Frames of the stem read so far.

feature -- Constants

	Performance_extension: STRING_32 = ".drums_performance"
			-- The ending of a drum part's performance file (DRUM_PERFORMANCE), which is played from the kit, not decoded.

	Block_frames_constant: INTEGER = 512
			-- Frames rendered at a time: 11.6 milliseconds at 44,100 hertz.

	Ramp_frames: INTEGER = 220
			-- Pause, resume and pass-end fades: 5 milliseconds at 44,100 hertz.

	Idle_nanoseconds: INTEGER_64 = 5000000
			-- The sleep of one turn: 5 milliseconds.

	Minimum_loop_frames: INTEGER = 4096
			-- Shortest loop the player accepts.

	Default_tempo: REAL_64 = 120.0
			-- The count-in tempo when none was tapped.

	Pass_epsilon: REAL_64 = 0.000001
			-- Slack for the end of a pass, against rounding in the position.

	Clock_phase_gain: REAL_64 = 2.0
			-- Phase correction: each poll takes dt times this (per second) of the error between the smoothed clock and the
			-- output's reading. With the trim gain it makes a critically damped loop of 1 radian per second.

	Clock_trim_gain: REAL_64 = 1.0
			-- Rate trim: per second, this fraction of the error in seconds is added to the trim (so an error of 10 ms held
			-- for a second changes the rate by 1 percent).

	Clock_trim_limit: REAL_64 = 0.06
			-- The trim never passes plus or minus 6 percent (Larry 2026-11-28: the WSLg device consumes at about 95 percent
			-- for its first 5.5 seconds, and the clock follows the device).

	Clock_snap_seconds: REAL_64 = 0.15
			-- An error above this snaps the clock to the output's reading.

	Table_size: INTEGER = 512
			-- Pieces the position table keeps.

	Stem_piece_frames: INTEGER = 32768
			-- Frames of a drum stem read in one turn (0.74 seconds at 44,100 hertz).

invariant
	pending_attached: pending /= Void
	speed_valid: speed_percent >= 25 and speed_percent <= 150
	count_in_valid: count_in_beats >= 0 and count_in_beats <= 8
	count_in_inside: in_count_in implies (count_in_position >= 0 and count_in_position < count_in_total)
	ring_arrays_sized: e_start.count = Table_size and e_pos_a.count = Table_size
	stem_with_source: (has_stem or is_reading_stem) implies stem_source /= Void
	drums_mode_valid: drums_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and drums_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted

end
