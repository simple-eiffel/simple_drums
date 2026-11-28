note
	description: "[
		The recorder behind DRUMS_MEMORY_SINK. It lives on a processor of its own (create it as a
		separate object), so the test and the audio worker both reach it without waiting for each
		other. It keeps every 16-bit frame written, and a fake `played' count that only the test
		moves: the test advances it to say how much the loudspeaker has played.
	]"
	author: "Larry Rix"

class
	DRUMS_MEMORY_PROBE

create
	make

feature {NONE} -- Initialization

	make
			-- An unconfigured, empty recorder.
		do
			sample_rate := 44100
			channels := 2
			create data.make (4096)
		ensure
			empty: frames_recorded = 0 and played = 0
		end

feature -- Access

	sample_rate, channels: INTEGER
			-- Format of the song being recorded.

	frames_recorded: INTEGER_64
			-- Frames written and kept.

	played: INTEGER_64
			-- The fake count of frames played, which the test moves.

	is_started: BOOLEAN
			-- Has the sink been started?

	data: MANAGED_POINTER
			-- Every frame recorded, 16-bit interleaved.

	capacity_frames: INTEGER
			-- Frames the output holds at once (one second).
		do
			Result := sample_rate
		end

	available: INTEGER
			-- Room left in the output.
		do
			Result := (capacity_frames - buffered).max (0)
		ensure
			not_negative: Result >= 0
		end

	buffered: INTEGER
			-- Frames written and not yet played.
		do
			Result := (frames_recorded - played).max (0).as_integer_32
		ensure
			not_negative: Result >= 0
		end

	bytes_per_frame: INTEGER
			-- Bytes in one recorded frame.
		do
			Result := channels * 2
		end

feature -- Element change

	configure (a_rate, a_channels: INTEGER)
			-- A new song: forget the recording, keep the played count (the stream's clock does not go back).
		require
			valid: a_rate > 0 and a_channels >= 1 and a_channels <= 2
		do
			sample_rate := a_rate
			channels := a_channels
			frames_recorded := played
			create data.make (4096)
			data_base := played
		ensure
			format_set: sample_rate = a_rate and channels = a_channels
		end

	append (a_source: POINTER; a_frames: INTEGER)
			-- Record `a_frames' frames from `a_source'.
		require
			source_given: a_frames > 0 implies a_source /= default_pointer
			room: a_frames <= available
		local
			l_offset: INTEGER
		do
			if a_frames > 0 then
				l_offset := ((frames_recorded - data_base) * bytes_per_frame).as_integer_32
				if l_offset + a_frames * bytes_per_frame > data.count then
					data.resize ((data.count * 2).max (l_offset + a_frames * bytes_per_frame))
				end
				(data.item + l_offset).memory_copy (a_source, a_frames * bytes_per_frame)
				frames_recorded := frames_recorded + a_frames
			end
		ensure
			recorded: frames_recorded = old frames_recorded + a_frames
		end

	advance_to (a_played: INTEGER_64)
			-- Say the loudspeaker has now played `a_played' frames in all.
		require
			never_back: a_played >= played
		do
			played := a_played
		ensure
			set: played = a_played
		end

	discard_unplayed
			-- What the sink holds and the loudspeaker has not played is thrown away.
		do
			if frames_recorded > played then
				frames_recorded := played
			end
		ensure
			emptied: buffered = 0
		end

	wall: REAL_64
			-- The fake wall clock, in seconds, when `is_wall_fake'.

	is_wall_fake: BOOLEAN
			-- Does the test run the worker's wall clock?

	set_wall (a_seconds: REAL_64)
			-- Run the worker's wall clock from the test.
		do
			wall := a_seconds
			is_wall_fake := True
		ensure
			set: wall = a_seconds and is_wall_fake
		end

	set_started (a_started: BOOLEAN)
			-- The sink started or stopped.
		do
			is_started := a_started
		end

feature -- Copying out

	data_base: INTEGER_64
			-- The device frame number at which the recording began (the last `configure').

	copy_out (a_target: POINTER; a_first_frame: INTEGER_64; a_frames: INTEGER)
			-- Copy `a_frames' recorded frames, counted from the first kept, into the caller's memory.
		require
			target_given: a_frames > 0 implies a_target /= default_pointer
			inside: a_first_frame >= 0 and a_first_frame + a_frames <= frames_recorded - data_base
		do
			if a_frames > 0 then
				a_target.memory_copy (data.item + (a_first_frame * bytes_per_frame).as_integer_32, a_frames * bytes_per_frame)
			end
		end

	recorded_since_configure: INTEGER_64
			-- Frames recorded since the last `configure'.
		do
			Result := frames_recorded - data_base
		end

end
