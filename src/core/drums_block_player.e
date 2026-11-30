note
	description: "[
		What the audio worker plays from, a block at a time: a song stretched to the practice speed
		(DRUMS_STRETCHED_PLAYER) or a drum part mixed from recorded samples at the practice speed
		(DRUM_SAMPLER, step 2e). Positions are in song frames; at speed s the song advances s frames
		for each output frame.
	]"
	author: "Larry Rix"

deferred class
	DRUMS_BLOCK_PLAYER

feature -- Access

	frame_total: INTEGER
			-- Song frames.
		deferred
		end

	speed: REAL_64
			-- The speed last set: 1 is original, 0.5 is half as fast.
		deferred
		end

	timeline_position: REAL_64
			-- The song position of the next output frame, in song frames.
		deferred
		ensure
			in_song: Result >= 0.0 and Result <= frame_total
		end

	last_render_audio_frames: INTEGER
			-- Frames of the last `render' that are song; the rest is silence after the end.
		deferred
		ensure
			not_negative: Result >= 0
		end

	frames_to_speed_change: INTEGER
			-- Output frames to render until a new speed takes effect.
		deferred
		ensure
			not_negative: Result >= 0
		end

	is_at_end: BOOLEAN
			-- Has the end of the song been rendered, with no loop to wrap into?
		deferred
		end

	has_loop: BOOLEAN
			-- Is a loop set?
		deferred
		end

feature -- Change

	set_speed (a_speed: REAL_64)
			-- Play at `a_speed' times the original speed.
		require
			speed_valid: a_speed >= Minimum_speed and a_speed <= Maximum_speed
		deferred
		ensure
			speed_set: speed = a_speed
		end

	seek (a_frame: INTEGER)
			-- Restart at song frame `a_frame'.
		require
			frame_valid: a_frame >= 0 and a_frame <= frame_total
		deferred
		ensure
			timeline_at_frame: timeline_position = a_frame
		end

	set_loop (a_start, a_end: INTEGER)
			-- Wrap from song frame `a_end' back to `a_start' while rendering.
		require
			start_valid: a_start >= 0
			end_valid: a_end <= frame_total
			long_enough: a_end - a_start >= Minimum_loop_frames
		deferred
		ensure
			loop_set: has_loop
		end

	clear_loop
			-- Play on to the end of the song.
		deferred
		ensure
			no_loop: not has_loop
		end

	render (a_target: POINTER; a_frame_count: INTEGER)
			-- Write the next `a_frame_count' output frames, interleaved float32, to `a_target'.
		require
			count_not_negative: a_frame_count >= 0
			target_given: a_frame_count > 0 implies a_target /= default_pointer
		deferred
		ensure
			audio_fits: last_render_audio_frames <= a_frame_count
		end

feature -- Constants

	Minimum_speed: REAL_64 = 0.25
			-- Slowest speed.

	Maximum_speed: REAL_64 = 2.0
			-- Fastest speed.

	Minimum_loop_frames: INTEGER = 4096
			-- Shortest loop.

invariant
	speed_valid: speed >= Minimum_speed and speed <= Maximum_speed

end
