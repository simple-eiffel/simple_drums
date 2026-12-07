note
	description: "[
		The window's side of the player: ordinary (non-separate) commands and queries over the
		separate DRUMS_PLAYER_CONTROL. Each command is one short call that locks the control for an
		instant and returns; `refresh' copies the whole status into this object in one call (a
		30-millisecond timer of the window calls it), so the queries here never wait for the
		audio worker. Created on the processor that uses it (the window's or a test's).
	]"
	author: "Larry Rix"

class
	DRUMS_PLAYER_CLIENT

inherit
	DRUMS_SEPARATE_TEXT

create
	make

feature {NONE} -- Initialization

	make (a_control: separate DRUMS_PLAYER_CONTROL)
			-- A client of `a_control'.
		do
			control := a_control
			create last_error.make_empty
			create loading_note.make_empty
			create peaks.make (8)
			speed_percent := 100
		ensure
			nothing_read_yet: status_serial = 0
		end

feature -- Commands

	load (a_path: READABLE_STRING_GENERAL)
			-- Ask the worker to load the song at `a_path'.
		require
			path_given: not a_path.is_empty
		do
			put_load (control, a_path)
		end

	play
			-- Start or resume.
		do
			put_play (control)
		end

	pause
			-- Pause.
		do
			put_pause (control)
		end

	toggle
			-- Play or pause.
		do
			put_toggle (control)
		end

	seek (a_seconds: REAL_64)
			-- Go to `a_seconds'.
		require
			not_negative: a_seconds >= 0.0
		do
			put_seek (control, a_seconds)
		end

	set_speed (a_percent: INTEGER)
			-- Play at `a_percent' of the song's speed.
		require
			valid: a_percent >= 25 and a_percent <= 150
		do
			put_speed (control, a_percent)
		end

	set_loop (a_start, a_end: REAL_64)
			-- Loop from `a_start' to `a_end' seconds.
		require
			start_not_negative: a_start >= 0.0
			long_enough: a_end - a_start >= 0.25
		do
			put_loop (control, a_start, a_end)
		end

	clear_loop
			-- Leave the loop.
		do
			put_clear_loop (control)
		end

	set_count_in (a_beats: INTEGER; a_each_pass: BOOLEAN; a_bpm: REAL_64)
			-- Count in `a_beats' clicks at `a_bpm' (0: use 120).
		require
			beats_valid: a_beats >= 0 and a_beats <= 8
			tempo_valid: a_bpm = 0.0 or (a_bpm >= 20.0 and a_bpm <= 400.0)
		do
			put_count_in (control, a_beats, a_each_pass, a_bpm)
		end

	set_peak_buckets (a_count: INTEGER)
			-- Waveform buckets for the next load.
		require
			valid: a_count >= 1 and a_count <= 20000
		do
			put_peak_buckets (control, a_count)
		end

	attach_stem (a_path: READABLE_STRING_GENERAL; a_song_serial: INTEGER)
			-- Ask the worker to play the drum stem at `a_path' beside the song of load number `a_song_serial'.
		require
			path_given: not a_path.is_empty
			serial_valid: a_song_serial >= 1
		do
			put_attach_stem (control, a_path, a_song_serial)
		end

	set_drums_mode (a_mode: INTEGER)
			-- Hear the whole song, the drums alone, or the song without its drums ({DRUMS_PLAYER_CONTROL} constants).
		require
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		do
			put_drums_mode (control, a_mode)
		end

	quit
			-- Ask the worker to finish.
		do
			put_quit (control)
		end

feature -- Status (as of the last `refresh')

	refresh
			-- Copy the control's status (and the peaks, when a new song came in) into this object.
		do
			take (control)
		end

	is_loaded, is_loading, is_playing, is_counting_in, has_stopped: BOOLEAN
			-- The worker's state.

	duration, position_seconds, raw_position_seconds, status_wall: REAL_64
			-- Song length and the AUDIBLE position, in seconds.

	sample_rate, song_channels, count_in_beat, speed_percent, underrun_count, speed_change_delay, available_frames, status_serial, song_serial, peak_count: INTEGER
			-- The numbers the worker published.

	played_frames, written_frames: INTEGER_64
			-- The output's count and the worker's count, in frames.

	stem_state, drums_mode: INTEGER
			-- The drum stem's state and what is heard ({DRUMS_PLAYER_CONTROL} constants).

	last_error: STRING_32
			-- The latest problem; empty when none.

	loading_note: STRING_32
			-- What a long load is doing (the drum kit downloading); empty when nothing worth saying.

	peaks: MANAGED_POINTER
			-- The waveform: 2 float32 per bucket (minimum, maximum), `peak_count' buckets.

	peak_minimum (a_bucket: INTEGER): REAL_32
			-- Lowest sample of bucket `a_bucket' (1 is the first).
		require
			valid: a_bucket >= 1 and a_bucket <= peak_count
		do
			Result := peaks.read_real_32 ((a_bucket - 1) * 8)
		end

	peak_maximum (a_bucket: INTEGER): REAL_32
			-- Highest sample of bucket `a_bucket'.
		require
			valid: a_bucket >= 1 and a_bucket <= peak_count
		do
			Result := peaks.read_real_32 ((a_bucket - 1) * 8 + 4)
		end

feature {NONE} -- Implementation

	control: separate DRUMS_PLAYER_CONTROL
			-- The shared object.

	take (a_control: separate DRUMS_PLAYER_CONTROL)
			-- Copy the status out of `a_control'.
		do
			is_loaded := a_control.is_loaded
			is_loading := a_control.is_loading
			is_playing := a_control.is_playing
			is_counting_in := a_control.is_counting_in
			has_stopped := a_control.has_stopped
			duration := a_control.duration
			position_seconds := a_control.position_seconds
			raw_position_seconds := a_control.raw_position_seconds
			status_wall := a_control.status_wall
			sample_rate := a_control.sample_rate
			song_channels := a_control.song_channels
			count_in_beat := a_control.count_in_beat
			speed_percent := a_control.speed_percent
			underrun_count := a_control.underrun_count
			speed_change_delay := a_control.speed_change_delay
			available_frames := a_control.available_frames
			played_frames := a_control.played_frames
			written_frames := a_control.written_frames
			stem_state := a_control.stem_state
			drums_mode := a_control.drums_mode
			last_error := copied_text (a_control.last_error)
			loading_note := copied_text (a_control.loading_note)
			if a_control.song_serial /= song_serial then
				peak_count := a_control.peak_count
				create peaks.make ((peak_count * 8).max (8))
				a_control.copy_peaks_to (peaks.item)
				song_serial := a_control.song_serial
					-- the query above waited for the copy: a command on a separate object returns at once
			end
			status_serial := a_control.status_serial
		end

	put_load (a_control: separate DRUMS_PLAYER_CONTROL; a_path: READABLE_STRING_GENERAL)
		do
			a_control.load (a_path)
		end

	put_play (a_control: separate DRUMS_PLAYER_CONTROL)
		do
			a_control.play
		end

	put_pause (a_control: separate DRUMS_PLAYER_CONTROL)
		do
			a_control.pause
		end

	put_toggle (a_control: separate DRUMS_PLAYER_CONTROL)
		do
			a_control.toggle
		end

	put_seek (a_control: separate DRUMS_PLAYER_CONTROL; a_seconds: REAL_64)
		do
			a_control.seek (a_seconds)
		end

	put_speed (a_control: separate DRUMS_PLAYER_CONTROL; a_percent: INTEGER)
		do
			a_control.set_speed (a_percent)
		end

	put_loop (a_control: separate DRUMS_PLAYER_CONTROL; a_start, a_end: REAL_64)
		do
			a_control.set_loop (a_start, a_end)
		end

	put_clear_loop (a_control: separate DRUMS_PLAYER_CONTROL)
		do
			a_control.clear_loop
		end

	put_count_in (a_control: separate DRUMS_PLAYER_CONTROL; a_beats: INTEGER; a_each_pass: BOOLEAN; a_bpm: REAL_64)
		do
			a_control.set_count_in (a_beats, a_each_pass, a_bpm)
		end

	put_peak_buckets (a_control: separate DRUMS_PLAYER_CONTROL; a_count: INTEGER)
		do
			a_control.set_peak_buckets (a_count)
		end

	put_attach_stem (a_control: separate DRUMS_PLAYER_CONTROL; a_path: READABLE_STRING_GENERAL; a_song_serial: INTEGER)
		require
			path_given: not a_path.is_empty
			serial_valid: a_song_serial >= 1
		do
			a_control.attach_stem (a_path, a_song_serial)
		end

	put_drums_mode (a_control: separate DRUMS_PLAYER_CONTROL; a_mode: INTEGER)
		require
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		do
			a_control.set_drums_mode (a_mode)
		end

	put_quit (a_control: separate DRUMS_PLAYER_CONTROL)
		do
			a_control.quit
		end

end
