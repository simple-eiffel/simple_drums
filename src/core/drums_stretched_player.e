note
	description: "[
		A song played at the practice speed through STRETCH_PLAYER (simple_stretch): the pitch is kept
		and the timing follows the speed. What the worker plays a recording from.

		Drums solo and drums muted (step 3c): the song's drum stem rides along as the stretcher's
		companion, stretched in lockstep (the same positions, so the two never drift apart). The
		mode picks the mix: the song (1, 0), the drums (0, 1), or the song less the drums (1, -1),
		reached over 10 milliseconds, so a switch has no gap and no click.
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

feature -- Drum stem

	has_stem: BOOLEAN
			-- Is the drum stem riding along?
		do
			Result := stretch.companion /= Void
		end

	drums_mode: INTEGER
			-- {DRUMS_PLAYER_CONTROL}.Drums_all, Drums_solo or Drums_muted.

	attach_stem (a_stem: STRETCH_SOURCE)
			-- Play `a_stem' (the song's drums, as long as the song, in its format) in lockstep with the song.
		require
			same_frames: a_stem.frames = frame_total
			same_channels: a_stem.channels = stretch.source.channels
			same_rate: a_stem.sample_rate = stretch.source.sample_rate
			room: stretch.source.channels <= stretch.Max_companion_channels
		do
			stretch.set_companion (a_stem)
		ensure
			attached_stem: has_stem
			mode_kept: drums_mode = old drums_mode
		end

	detach_stem
			-- Play the song alone again.
		do
			stretch.remove_companion
		ensure
			no_stem: not has_stem
		end

	set_drums_mode (a_mode: INTEGER)
			-- Hear the whole song, the drums alone, or the song without its drums, from the next frame on (a 10-millisecond
			-- ramp). Without a stem the song plays as it is.
		require
			mode_valid: a_mode >= {DRUMS_PLAYER_CONTROL}.Drums_all and a_mode <= {DRUMS_PLAYER_CONTROL}.Drums_muted
		do
			drums_mode := a_mode
			if a_mode = {DRUMS_PLAYER_CONTROL}.Drums_solo then
				stretch.set_mix (0.0, 1.0)
			elseif a_mode = {DRUMS_PLAYER_CONTROL}.Drums_muted then
				stretch.set_mix (1.0, -1.0)
			else
				stretch.set_mix (1.0, 0.0)
			end
		ensure
			mode_set: drums_mode = a_mode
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
