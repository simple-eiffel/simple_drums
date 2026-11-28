note
	description: "[
		One test session of the player, wired the way the window will be: a control object on its own
		processor, a memory probe on its own, the worker (with a memory sink) running on its own, and a
		client on the test's processor. The test drives the fake output clock in lock step with the
		worker: it moves `played' forward and waits until the worker has written the lead.
	]"
	author: "Larry Rix"

class
	DRUMS_SESSION

inherit
	DRUMS_KERNELS

create
	make,
	make_device

feature {NONE} -- Initialization

	make
			-- Start a worker whose output is a memory sink.
		local
			l_worker: separate DRUMS_TEST_WORKER
		do
			create control.make
			create probe.make
			create l_worker.make
			launch_memory (l_worker, control, probe)
			worker := l_worker
			create client.make (control)
			create environment
		end

	make_device
			-- Start the real worker, whose output is the default device.
		local
			l_worker: separate DRUMS_AUDIO_WORKER
		do
			create control.make
			create probe.make
			create l_worker.make
			launch_device (l_worker, control)
			worker := l_worker
			create client.make (control)
			create environment
		end

feature -- Access

	client: DRUMS_PLAYER_CLIENT
			-- The test's side of the control.

	last_wait_seconds: REAL_64
			-- How long the last wait took.

feature -- Waiting

	wait_for_song (a_serial: INTEGER; a_seconds: REAL_64): BOOLEAN
			-- Wait until the song number `a_serial' has been published (loaded or failed).
		local
			l_start: REAL_64
		do
			l_start := now_seconds
			from
				client.refresh
			until
				client.song_serial >= a_serial or now_seconds - l_start > a_seconds
			loop
				sleep_ms (2)
				client.refresh
			end
			Result := client.song_serial >= a_serial
			last_wait_seconds := now_seconds - l_start
		end

	wait_for_written (a_frames: INTEGER_64; a_seconds: REAL_64): BOOLEAN
			-- Wait until the worker has written at least `a_frames' frames.
		local
			l_start: REAL_64
		do
			l_start := now_seconds
			from
				client.refresh
			until
				client.written_frames >= a_frames or now_seconds - l_start > a_seconds
			loop
				sleep_ms (1)
				client.refresh
			end
			Result := client.written_frames >= a_frames
			last_wait_seconds := now_seconds - l_start
		end

	wait_for_played (a_frames: INTEGER_64; a_seconds: REAL_64): BOOLEAN
			-- Wait until the worker has published a status at the fake clock `a_frames'.
		local
			l_start: REAL_64
		do
			l_start := now_seconds
			from
				client.refresh
			until
				client.played_frames = a_frames or now_seconds - l_start > a_seconds
			loop
				sleep_ms (1)
				client.refresh
			end
			Result := client.played_frames = a_frames
			last_wait_seconds := now_seconds - l_start
		end

	wait_for_serial (a_serial: INTEGER; a_seconds: REAL_64): BOOLEAN
			-- Wait until the worker has published status number `a_serial'.
		local
			l_start: REAL_64
		do
			l_start := now_seconds
			from
				client.refresh
			until
				client.status_serial >= a_serial or now_seconds - l_start > a_seconds
			loop
				sleep_ms (1)
				client.refresh
			end
			Result := client.status_serial >= a_serial
		end

	set_wall (a_seconds: REAL_64)
			-- Run the worker's wall clock from the test.
		do
			put_wall (probe, a_seconds)
		end

	wait_for_idle: BOOLEAN
			-- Wait until the worker has published two turns with nothing new written (it holds its lead).
		local
			l_start: REAL_64
			l_written: INTEGER_64
			l_serial: INTEGER
		do
			l_start := now_seconds
			from
				client.refresh
				l_written := client.written_frames
				l_serial := client.status_serial
				sleep_ms (12)
				client.refresh
			until
				(client.written_frames = l_written and client.status_serial >= l_serial + 2) or now_seconds - l_start > 3.0
			loop
				l_written := client.written_frames
				l_serial := client.status_serial
				sleep_ms (12)
				client.refresh
			end
			Result := client.written_frames = l_written
			last_wait_seconds := now_seconds - l_start
		end

	advance_to (a_target: INTEGER_64; a_step: INTEGER; a_lead: INTEGER): BOOLEAN
			-- Move the fake clock to `a_target' in steps of at most `a_step' frames, after each step waiting for the worker
			-- to write the lead again; False when the worker stopped writing (the song ended or a pause) or took too long.
		local
			l_next: INTEGER_64
			l_ok: BOOLEAN
		do
			Result := True
				-- Let the worker write its first lead before the clock moves: a clock that runs ahead of the first
				-- write is a device that played silence first, and the audible position is right to show it.
			l_ok := wait_for_written (current_played + a_lead, 5.0)
			if not l_ok then
				Result := False
			end
			from
			until
				not l_ok or current_played >= a_target
			loop
				l_next := (current_played + a_step).min (a_target)
				set_played (probe, l_next)
				current_played := l_next
				l_ok := wait_for_written (l_next + a_lead, 5.0)
				if not l_ok then
					Result := False
				end
			end
		end

	current_played: INTEGER_64
			-- The fake clock as the test last set it.

feature -- Probe access

	set_clock (a_frames: INTEGER_64)
			-- Move the fake clock without waiting.
		require
			never_back: a_frames >= current_played
		do
			set_played (probe, a_frames)
			current_played := a_frames
		end

	recorded_frames: INTEGER_64
			-- Frames the sink has been given since the song was loaded.
		do
			Result := read_recorded (probe)
		end

	copy_recorded (a_target: POINTER; a_first: INTEGER_64; a_frames: INTEGER)
			-- Copy recorded frames out.
		do
			copy_out (probe, a_target, a_first, a_frames)
		end

feature -- Ending

	finish: BOOLEAN
			-- Ask the worker to quit and wait for its run to end; False when the worker is still running after the status says it stopped.
		do
			client.quit
			Result := worker_finished (worker)
			client.refresh
		end

feature {NONE} -- Implementation

	control: separate DRUMS_PLAYER_CONTROL

	probe: separate DRUMS_MEMORY_PROBE

	worker: separate DRUMS_AUDIO_WORKER

	environment: EXECUTION_ENVIRONMENT

	sleep_ms (a_milliseconds: INTEGER)
			-- Sleep a little.
		do
			environment.sleep (a_milliseconds.to_integer_64 * 1000000)
		end

	launch_memory (a_worker: separate DRUMS_TEST_WORKER; a_control: separate DRUMS_PLAYER_CONTROL; a_probe: separate DRUMS_MEMORY_PROBE)
			-- Give the worker its control and probe and start its run on its own processor.
		do
			a_worker.attach_control (a_control)
			a_worker.attach_probe (a_probe)
			a_worker.run
		end

	launch_device (a_worker: separate DRUMS_AUDIO_WORKER; a_control: separate DRUMS_PLAYER_CONTROL)
			-- Give the worker its control and start its run on its own processor.
		do
			a_worker.attach_control (a_control)
			a_worker.run
		end

	worker_finished (a_worker: separate DRUMS_AUDIO_WORKER): BOOLEAN
			-- Has the run ended? Waits until it has.
		do
			Result := a_worker.has_finished
		end

	put_wall (a_probe: separate DRUMS_MEMORY_PROBE; a_seconds: REAL_64)
		do
			a_probe.set_wall (a_seconds)
		end

	set_played (a_probe: separate DRUMS_MEMORY_PROBE; a_frames: INTEGER_64)
		do
			a_probe.advance_to (a_frames)
		end

	read_recorded (a_probe: separate DRUMS_MEMORY_PROBE): INTEGER_64
		do
			Result := a_probe.recorded_since_configure
		end

	copy_out (a_probe: separate DRUMS_MEMORY_PROBE; a_target: POINTER; a_first: INTEGER_64; a_frames: INTEGER)
			-- Copy and wait: the query after the command is the wait (a command on a separate object returns at once).
		local
			l_recorded: INTEGER_64
		do
			a_probe.copy_out (a_target, a_first, a_frames)
			l_recorded := a_probe.recorded_since_configure
			check
				copied: l_recorded >= 0
			end
		end

end
