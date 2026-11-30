note
	description: "[
		A song played at the practice speed through STRETCH_PLAYER (simple_stretch): the pitch is kept
		and the timing follows the speed. What the worker plays a recording from.
	]"
	author: "Larry Rix"

class
	DRUMS_STRETCHED_PLAYER

inherit
	DRUMS_BLOCK_PLAYER

create
	make

feature {NONE} -- Initialization

	make (a_source: STRETCH_SOURCE)
			-- Play `a_source'.
		require
			analyzed: a_source.is_analyzed
		do
			create stretch.make (a_source)
		ensure
			at_original_speed: speed = 1.0
		end

feature -- Access

	stretch: STRETCH_PLAYER
			-- The stretcher doing the work.

	frame_total: INTEGER
			-- Song frames.
		do
			Result := stretch.source.frames
		end

	speed: REAL_64
			-- The speed last set.
		do
			Result := stretch.speed
		end

	timeline_position: REAL_64
			-- The song position of the next output frame on the ideal clock (see STRETCH_PLAYER).
		do
			Result := stretch.timeline_position
		end

	last_render_audio_frames: INTEGER
			-- Frames of the last `render' that are song.
		do
			Result := stretch.last_render_audio_frames
		end

	frames_to_speed_change: INTEGER
			-- Output frames to render until the next frame boundary, where a new speed takes effect.
		do
			Result := stretch.frames_to_speed_change
		end

	is_at_end: BOOLEAN
			-- Has the end been rendered, with no loop to wrap into?
		do
			Result := stretch.is_at_end
		end

	has_loop: BOOLEAN
			-- Is a loop set?
		do
			Result := stretch.has_loop
		end

feature -- Change

	set_speed (a_speed: REAL_64)
			-- Play at `a_speed' from the next frame boundary on.
		do
			stretch.set_speed (a_speed)
		end

	seek (a_frame: INTEGER)
			-- Restart cleanly at `a_frame'.
		do
			stretch.seek (a_frame)
		end

	set_loop (a_start, a_end: INTEGER)
			-- Wrap from `a_end' back to `a_start', with the stretcher's cross-fade.
		do
			stretch.set_loop (a_start, a_end)
		end

	clear_loop
			-- Play on to the end.
		do
			stretch.clear_loop
		end

	render (a_target: POINTER; a_frame_count: INTEGER)
			-- Write the next `a_frame_count' output frames.
		do
			stretch.render (a_target, a_frame_count)
		end

end
