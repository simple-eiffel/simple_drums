note
	description: "[
		The object the window and the audio worker share, each on its own processor. Commands go
		in (the window calls them, the worker drains them in order); status comes out (the worker
		publishes, the window reads). It lives on a processor of its own, so neither side ever
		calls into the other, and the audio worker is never made to wait for the window: each side
		holds the control for one short call.

		Payloads are copied in and copied out (the rule of simple_gui's GUI_MAILBOX): the path of a
		load is copied into a new string, the waveform peaks are copied into memory this object
		owns, and the window copies what it reads. The commands have preconditions on their
		arguments only; none looks at the status, because under SCOOP a precondition on a separate
		object waits until it holds.

		Position is the AUDIBLE position: the song position of the frame the loudspeaker is
		playing now (see DRUMS_AUDIO_WORKER).
	]"
	author: "Larry Rix"

class
	DRUMS_PLAYER_CONTROL

inherit
	DRUMS_SEPARATE_TEXT

create
	make

feature {NONE} -- Initialization

	make
			-- An idle control: nothing loaded, nothing pending.
		do
			create commands.make (16)
			create last_error.make_empty
			create loading_note.make_empty
			create peak_data.make (8)
			speed_percent := 100
			peak_buckets := Default_peak_buckets
		ensure
			idle: not is_loaded and not is_playing and pending_count = 0
			full_speed: speed_percent = 100
		end

feature -- Commands from the window

	load (a_path: separate READABLE_STRING_GENERAL)
			-- Ask the worker to decode and prepare the song at `a_path'.
		require
			path_given: not a_path.is_empty
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_load, copied_text (a_path), 0.0, 0.0, 0, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	play
			-- Start or resume playing (a count-in first when one is due).
		do
			enqueue (Command_play)
		ensure
			queued: pending_count = old pending_count + 1
		end

	pause
			-- Stop playing, with a 5 millisecond fade.
		do
			enqueue (Command_pause)
		ensure
			queued: pending_count = old pending_count + 1
		end

	toggle
			-- Play when paused, pause when playing.
		do
			enqueue (Command_toggle)
		ensure
			queued: pending_count = old pending_count + 1
		end

	seek (a_seconds: REAL_64)
			-- Go to `a_seconds' from the start of the song (the worker keeps it inside the song).
		require
			not_negative: a_seconds >= 0.0
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_seek, "", a_seconds, 0.0, 0, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	set_speed (a_percent: INTEGER)
			-- Play at `a_percent' of the song's speed, pitch kept.
		require
			valid: a_percent >= 25 and a_percent <= 150
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_set_speed, "", 0.0, 0.0, a_percent, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	set_loop (a_start, a_end: REAL_64)
			-- Loop from `a_start' to `a_end' seconds (at least 0.25 seconds long; the worker checks it against the song).
		require
			start_not_negative: a_start >= 0.0
			long_enough: a_end - a_start >= 0.25
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_set_loop, "", a_start, a_end, 0, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	clear_loop
			-- Play on to the end of the song.
		do
			enqueue (Command_clear_loop)
		ensure
			queued: pending_count = old pending_count + 1
		end

	set_count_in (a_beats: INTEGER; a_each_pass: BOOLEAN; a_bpm: REAL_64)
			-- Count in `a_beats' clicks (0 is off) at `a_bpm' beats per minute (0 when nothing was tapped: 120 is used),
			-- before every pass of a loop or only when play starts at the loop start.
		require
			beats_valid: a_beats >= 0 and a_beats <= 8
			tempo_valid: a_bpm = 0.0 or (a_bpm >= 20.0 and a_bpm <= 400.0)
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_set_count_in, "", a_bpm, 0.0, a_beats, a_each_pass))
		ensure
			queued: pending_count = old pending_count + 1
		end

	set_peak_buckets (a_count: INTEGER)
			-- How many waveform buckets the next load should compute.
		require
			valid: a_count >= 1 and a_count <= 20000
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_set_peak_buckets, "", 0.0, 0.0, a_count, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	attach_stem (a_path: separate READABLE_STRING_GENERAL; a_song_serial: INTEGER)
			-- Ask the worker to play the drum stem at `a_path' beside the song of load number `a_song_serial'
			-- (`song_serial' when the window asked); the worker ignores it when another song has come in since.
		require
			path_given: not a_path.is_empty
			serial_valid: a_song_serial >= 1
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_attach_stem, copied_text (a_path), 0.0, 0.0, a_song_serial, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	set_drums_mode (a_mode: INTEGER)
			-- Hear the whole song (`Drums_all'), the drums alone (`Drums_solo') or the song without its drums (`Drums_muted').
		require
			mode_valid: a_mode >= Drums_all and a_mode <= Drums_muted
		do
			commands.extend (create {DRUMS_COMMAND}.make (Command_set_drums_mode, "", 0.0, 0.0, a_mode, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

	quit
			-- Ask the worker to finish its run (it stops the device and returns).
		do
			enqueue (Command_quit)
		ensure
			queued: pending_count = old pending_count + 1
		end

feature -- Status for the window

	is_loaded: BOOLEAN
			-- Is a song ready to play?

	is_loading: BOOLEAN
			-- Is the worker decoding a song now?

	loading_note: STRING_32
			-- What a long load is doing (the drum kit downloading); empty when nothing worth saying.

	duration: REAL_64
			-- Seconds in the loaded song.

	sample_rate: INTEGER
			-- Frames per second of the loaded song (and of the output stream).

	song_channels: INTEGER
			-- Channels of the loaded song as played: 1 or 2.

	is_playing: BOOLEAN
			-- Is the song playing (or counting in)?

	is_counting_in: BOOLEAN
			-- Is a count-in click track what is audible now?

	count_in_beat: INTEGER
			-- The beat audible now during a count-in (1 to the number of beats); 0 outside a count-in.

	position_seconds: REAL_64
			-- The AUDIBLE song position, in seconds, from the worker's smoothed clock: where the loudspeaker is, not where the worker has rendered to.

	status_wall: REAL_64
			-- The worker's wall clock (seconds) when it made the latest status: the age of a reading is now minus this.

	raw_position_seconds: REAL_64
			-- The song position at the output's own reported frame count, unsmoothed (it steps in bursts on some platforms);
			-- for tests and diagnostics. `position_seconds' is the smoothed clock.

	speed_percent: INTEGER
			-- The speed in use.

	underrun_count: INTEGER
			-- Times the output ran dry while playing.

	last_error: STRING_32
			-- The latest problem (a load that failed, a loop outside the song, no output device); empty when none.

	available_frames: INTEGER
			-- Room left in the output, in frames, as last published (0 with no output).

	speed_change_delay: INTEGER
			-- Output frames after the last set_speed until the player applies the new speed (it does so at a frame
			-- boundary, at most 512 frames on); 0 before any speed change.

	played_frames: INTEGER_64
			-- The output's own count of frames played, as last published (for diagnostics and tests).

	written_frames: INTEGER_64
			-- Frames the worker has handed to the output since the song was loaded (for diagnostics and tests).

	status_serial: INTEGER
			-- Counts the worker's status publications.

	song_serial: INTEGER
			-- Counts loads that finished (a new song, new peaks).

	has_stopped: BOOLEAN
			-- Has the worker finished its run?

	peak_count: INTEGER
			-- Buckets in the published peaks.

	stem_state: INTEGER
			-- The song's drum stem: `Stem_none', `Stem_reading' or `Stem_ready'.

	drums_mode: INTEGER
			-- What is heard: `Drums_all', `Drums_solo' or `Drums_muted' (the last two once the stem is ready).

	peak_buckets: INTEGER
			-- Buckets the next load will compute.

	copy_peaks_to (a_target: POINTER)
			-- Copy the published peaks (2 float32 per bucket: minimum, maximum) into the caller's memory.
		require
			target_given: peak_count > 0 implies a_target /= default_pointer
		do
			if peak_count > 0 then
				a_target.memory_copy (peak_data.item, peak_count * 8)
			end
		end

feature -- Worker side: commands

	pending_count: INTEGER
			-- Commands waiting for the worker.
		do
			Result := commands.count
		ensure
			not_negative: Result >= 0
		end

	kind_at (a_index: INTEGER): INTEGER
			-- Kind of command number `a_index' (1 is the oldest).
		require
			valid: a_index >= 1 and a_index <= pending_count
		do
			Result := commands.i_th (a_index).kind
		end

	first_at (a_index: INTEGER): REAL_64
			-- First number of command `a_index'.
		require
			valid: a_index >= 1 and a_index <= pending_count
		do
			Result := commands.i_th (a_index).first
		end

	second_at (a_index: INTEGER): REAL_64
			-- Second number of command `a_index'.
		require
			valid: a_index >= 1 and a_index <= pending_count
		do
			Result := commands.i_th (a_index).second
		end

	number_at (a_index: INTEGER): INTEGER
			-- Whole number of command `a_index'.
		require
			valid: a_index >= 1 and a_index <= pending_count
		do
			Result := commands.i_th (a_index).number
		end

	flag_at (a_index: INTEGER): BOOLEAN
			-- Flag of command `a_index'.
		require
			valid: a_index >= 1 and a_index <= pending_count
		do
			Result := commands.i_th (a_index).flag
		end

	text_count_at (a_index: INTEGER): INTEGER
			-- Characters in the text of command `a_index'.
		require
			valid: a_index >= 1 and a_index <= pending_count
		do
			Result := commands.i_th (a_index).text.count
		end

	text_code_at (a_index, a_character: INTEGER): NATURAL_32
			-- Code of character `a_character' of the text of command `a_index' (the worker copies a text one code at a time).
		require
			valid: a_index >= 1 and a_index <= pending_count
			character_valid: a_character >= 1 and a_character <= text_count_at (a_index)
		do
			Result := commands.i_th (a_index).text.code (a_character)
		end

	clear_pending
			-- The worker has taken what it copied.
		do
			commands.wipe_out
		ensure
			none_left: pending_count = 0
		end

feature -- Worker side: status

	publish_status (a_playing, a_counting: BOOLEAN; a_beat: INTEGER; a_position, a_raw, a_wall: REAL_64; a_speed, a_underruns, a_speed_delay, a_available: INTEGER; a_played, a_written: INTEGER_64)
			-- Publish the audible state, once per turn of the worker's loop.
		do
			is_playing := a_playing
			is_counting_in := a_counting
			count_in_beat := a_beat
			position_seconds := a_position
			raw_position_seconds := a_raw
			status_wall := a_wall
			speed_percent := a_speed
			underrun_count := a_underruns
			speed_change_delay := a_speed_delay
			available_frames := a_available
			played_frames := a_played
			written_frames := a_written
			status_serial := status_serial + 1
		ensure
			serial_moved: status_serial = old status_serial + 1
			set: position_seconds = a_position and played_frames = a_played and written_frames = a_written
		end

	publish_error (a_text: separate READABLE_STRING_GENERAL)
			-- Publish a problem, or an empty text to clear it.
		do
			last_error := copied_text (a_text)
		end

	publish_loading_note (a_text: separate READABLE_STRING_GENERAL)
			-- Say what a long load is doing, or an empty text when it is done.
		do
			loading_note := copied_text (a_text)
		end

	publish_loading (a_loading: BOOLEAN)
			-- The worker starts or finishes decoding.
		do
			is_loading := a_loading
		ensure
			set: is_loading = a_loading
		end

	publish_song (a_loaded: BOOLEAN; a_duration: REAL_64; a_rate, a_channels: INTEGER; a_peaks: POINTER; a_peak_count: INTEGER)
			-- Publish a finished load (or the loss of the song when `a_loaded' is False); the peaks are copied in.
		require
			peaks_given: a_loaded implies (a_peak_count >= 1 and a_peaks /= default_pointer)
		do
			is_loaded := a_loaded
			stem_state := Stem_none
			drums_mode := Drums_all
			duration := a_duration
			sample_rate := a_rate
			song_channels := a_channels
			if a_loaded then
				create peak_data.make (a_peak_count * 8)
				peak_data.item.memory_copy (a_peaks, a_peak_count * 8)
				peak_count := a_peak_count
			else
				create peak_data.make (8)
				peak_count := 0
				is_playing := False
				is_counting_in := False
				count_in_beat := 0
				position_seconds := 0.0
			end
			song_serial := song_serial + 1
		ensure
			loaded_set: is_loaded = a_loaded
			peaks_copied: a_loaded implies peak_count = a_peak_count
			serial_moved: song_serial = old song_serial + 1
		end

	publish_stem (a_state, a_mode: INTEGER)
			-- Publish the state of the drum stem and the mode.
		require
			state_valid: a_state >= Stem_none and a_state <= Stem_ready
			mode_valid: a_mode >= Drums_all and a_mode <= Drums_muted
		do
			stem_state := a_state
			drums_mode := a_mode
		ensure
			set: stem_state = a_state and drums_mode = a_mode
		end

	publish_peak_buckets (a_count: INTEGER)
			-- The worker took a set_peak_buckets command.
		require
			valid: a_count >= 1
		do
			peak_buckets := a_count
		ensure
			set: peak_buckets = a_count
		end

	publish_stopped
			-- The worker's run has ended.
		do
			has_stopped := True
			is_playing := False
			is_counting_in := False
			count_in_beat := 0
		ensure
			stopped: has_stopped and not is_playing
		end

feature -- Constants

	Command_load: INTEGER = 1
	Command_play: INTEGER = 2
	Command_pause: INTEGER = 3
	Command_toggle: INTEGER = 4
	Command_seek: INTEGER = 5
	Command_set_speed: INTEGER = 6
	Command_set_loop: INTEGER = 7
	Command_clear_loop: INTEGER = 8
	Command_set_count_in: INTEGER = 9
	Command_quit: INTEGER = 10
	Command_set_peak_buckets: INTEGER = 11
	Command_attach_stem: INTEGER = 12
	Command_set_drums_mode: INTEGER = 13

	Drums_all: INTEGER = 0
			-- The whole song.
	Drums_solo: INTEGER = 1
			-- The drum stem alone.
	Drums_muted: INTEGER = 2
			-- The song less its drum stem.

	Stem_none: INTEGER = 0
	Stem_reading: INTEGER = 1
	Stem_ready: INTEGER = 2

	Default_peak_buckets: INTEGER = 1000

	is_command_kind (a_kind: INTEGER): BOOLEAN
			-- Is `a_kind' one of the command constants?
		do
			Result := a_kind >= Command_load and a_kind <= Command_set_drums_mode
		end

feature {NONE} -- Implementation

	commands: ARRAYED_LIST [DRUMS_COMMAND]
			-- Waiting commands, oldest first.

	peak_data: MANAGED_POINTER
			-- The published peaks.

	enqueue (a_kind: INTEGER)
			-- Queue a command with no payload.
		require
			kind_valid: is_command_kind (a_kind)
		do
			commands.extend (create {DRUMS_COMMAND}.make (a_kind, "", 0.0, 0.0, 0, False))
		ensure
			queued: pending_count = old pending_count + 1
		end

invariant
	commands_attached: commands /= Void
	peaks_sized: peak_data.count >= peak_count * 8
	speed_valid: speed_percent >= 25 and speed_percent <= 150
	beat_when_counting: is_counting_in implies count_in_beat >= 1
	stem_state_valid: stem_state >= Stem_none and stem_state <= Stem_ready
	drums_mode_valid: drums_mode >= Drums_all and drums_mode <= Drums_muted

end
