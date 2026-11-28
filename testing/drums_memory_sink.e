note
	description: "[
		An AUDIO_SINK for tests: it keeps everything written (in a DRUMS_MEMORY_PROBE on its own
		processor) and has a fake `played_frames' that the test advances. No device, no sound. The
		worker, the sink's user, runs on a different processor from the test and from the probe,
		so every call into the probe is one short separate call.
	]"
	author: "Larry Rix"

class
	DRUMS_MEMORY_SINK

inherit
	AUDIO_SINK
		redefine
			has_play_position, played_frames
		end

create
	make

feature {NONE} -- Initialization

	make (a_probe: separate DRUMS_MEMORY_PROBE; a_rate, a_channels: INTEGER)
			-- A sink recording into `a_probe' in the format of the song.
		require
			valid: a_rate > 0 and a_channels >= 1 and a_channels <= 2
		do
			probe := a_probe
			sample_rate := a_rate
			channels := a_channels
			is_ready := True
			configure_probe (a_probe, a_rate, a_channels)
		ensure
			ready: is_ready
		end

feature -- Format

	sample_rate: INTEGER

	channels: INTEGER

	bits_per_sample: INTEGER = 16

feature -- Status

	is_ready: BOOLEAN

	is_started: BOOLEAN

	available_frames: INTEGER
		do
			Result := read_available (probe)
		end

	buffered_frames: INTEGER
		do
			Result := read_buffered (probe)
		end

feature -- Play position

	has_play_position: BOOLEAN = True

	played_frames: INTEGER_64
		do
			Result := read_played (probe)
		end

feature -- Operations

	start
		do
			is_started := True
			put_started (probe, True)
		end

	stop
		do
			is_started := False
			put_started (probe, False)
		end

	write_frames (a_buffer: AUDIO_BUFFER; a_first, a_count: INTEGER): INTEGER
		local
			l_room: INTEGER
		do
			l_room := read_available (probe)
			Result := a_count.min (l_room)
			if Result > 0 then
				put_frames (probe, a_buffer.data.item + a_first * a_buffer.bytes_per_frame, Result)
			end
		end

	discard_buffered
		do
			drop_unplayed (probe)
		end

	close
		do
			is_ready := False
			is_started := False
		end

feature {NONE} -- Implementation

	probe: separate DRUMS_MEMORY_PROBE

	configure_probe (a_probe: separate DRUMS_MEMORY_PROBE; a_rate, a_channels: INTEGER)
		do
			a_probe.configure (a_rate, a_channels)
		end

	read_available (a_probe: separate DRUMS_MEMORY_PROBE): INTEGER
		do
			Result := a_probe.available
		end

	read_buffered (a_probe: separate DRUMS_MEMORY_PROBE): INTEGER
		do
			Result := a_probe.buffered
		end

	read_played (a_probe: separate DRUMS_MEMORY_PROBE): INTEGER_64
		do
			Result := a_probe.played
		end

	put_started (a_probe: separate DRUMS_MEMORY_PROBE; a_started: BOOLEAN)
		do
			a_probe.set_started (a_started)
		end

	put_frames (a_probe: separate DRUMS_MEMORY_PROBE; a_source: POINTER; a_frames: INTEGER)
			-- Hand the frames to the probe and wait until it has copied them: a command on a separate object returns
			-- at once, and `a_source' is the worker's block, which the worker reuses for the next one. The query
			-- after the command is the wait.
		local
			l_recorded: INTEGER_64
		do
			a_probe.append (a_source, a_frames)
			l_recorded := a_probe.recorded_since_configure
			check
				copied: l_recorded >= a_frames
			end
		end

	drop_unplayed (a_probe: separate DRUMS_MEMORY_PROBE)
		do
			a_probe.discard_unplayed
		end

end
