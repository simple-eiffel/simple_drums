note
	description: "[
		The window's side of the analyzer (step 3b): ordinary commands and queries over the separate
		DRUMS_ANALYSIS_CONTROL, each one short call. `refresh' copies the status out; the queries read
		that copy, so the window never waits for the analyzer.
	]"
	author: "Larry Rix"

class
	DRUMS_ANALYSIS_CLIENT

inherit
	DRUMS_SEPARATE_TEXT

create
	make

feature {NONE} -- Initialization

	make (a_control: separate DRUMS_ANALYSIS_CONTROL)
			-- Talk to the analyzer through `a_control'.
		do
			control := a_control
			create status_note.make_empty
			create stem_path.make_empty
			create last_error.make_empty
			create beats.make (0)
			create downbeats.make (0)
			create beat_error.make_empty
			create hits.make (0)
			create hit_error.make_empty
		ensure
			set: control = a_control
		end

feature -- Commands

	analyze (a_path: READABLE_STRING_GENERAL)
			-- Ask for the drums of the song at `a_path'.
		require
			path_given: not a_path.is_empty
		do
			put_analyze (control, a_path)
			request_serial := request_serial + 1
		ensure
			counted: request_serial = old request_serial + 1
		end

	quit
			-- Ask the analyzer to stop.
		do
			put_quit (control)
		end

	refresh
			-- Copy the status out of the control.
		do
			take (control)
		end

feature -- Status (as of the last `refresh')

	request_serial: INTEGER
			-- Requests this client has made.

	status_note: STRING_32
			-- What the analyzer is doing; empty when nothing.

	is_busy: BOOLEAN
			-- Is a request being worked on?

	done_serial: INTEGER
			-- The request the result answers.

	stem_path: STRING_32
			-- The drum stem's file of request `done_serial'; empty when it failed.

	last_error: STRING_32
			-- Why request `done_serial' failed.

	is_on_gpu: BOOLEAN
			-- Did the graphics card separate it?

	seconds: REAL_64
			-- How long the separation took (0 when the stem was already there).

	is_current: BOOLEAN
			-- Does the result answer this client's latest request?
		do
			Result := request_serial > 0 and done_serial = request_serial
		end

	beats_serial: INTEGER
			-- The request the beats answer.

	beats: ARRAYED_LIST [REAL_64]
			-- The beats of request `beats_serial', in seconds.

	downbeats: ARRAYED_LIST [REAL_64]
			-- Its downbeats.

	beat_error: STRING_32
			-- Why no beats were found.

	beat_seconds: REAL_64
			-- How long finding them took.

	are_beats_on_gpu: BOOLEAN
			-- Did the graphics card find them?

	has_current_beats: BOOLEAN
			-- Do the beats answer this client's latest request?
		do
			Result := request_serial > 0 and beats_serial = request_serial
		end

	hits_serial: INTEGER
			-- The request the hits answer.

	hits: DRUMS_HIT_LIST
			-- The drum hits of request `hits_serial' (step 3e).

	hit_error: STRING_32
			-- Why no hits were found.

	is_license_needed: BOOLEAN
			-- Were no hits looked for because the transcription model's license is not accepted yet?

	hit_seconds_taken: REAL_64
			-- How long finding them took.

	has_current_hits: BOOLEAN
			-- Do the hits answer this client's latest request?
		do
			Result := request_serial > 0 and hits_serial = request_serial
		end

feature {NONE} -- Implementation

	control: separate DRUMS_ANALYSIS_CONTROL
			-- The shared object.

	take (a_control: separate DRUMS_ANALYSIS_CONTROL)
			-- Copy the status out of `a_control'.
		do
			status_note := copied_text (a_control.status_note)
			is_busy := a_control.is_busy
			done_serial := a_control.done_serial
			stem_path := copied_text (a_control.stem_path)
			last_error := copied_text (a_control.last_error)
			is_on_gpu := a_control.is_on_gpu
			seconds := a_control.seconds
			if a_control.beats_serial /= beats_serial then
					-- copied once a request: the lists can hold hundreds of beats
				beats := copied_reals (a_control.beats)
				downbeats := copied_reals (a_control.downbeats)
				beat_error := copied_text (a_control.beat_error)
				are_beats_on_gpu := a_control.are_beats_on_gpu
				beat_seconds := a_control.beat_seconds
				beats_serial := a_control.beats_serial
			end
			if a_control.hits_serial /= hits_serial then
				hits := copied_hits (a_control.hit_seconds, a_control.hit_voices, a_control.hit_velocities)
				hit_error := copied_text (a_control.hit_error)
				is_license_needed := a_control.is_license_needed
				hit_seconds_taken := a_control.hit_seconds_taken
				hits_serial := a_control.hits_serial
			end
		end

	copied_hits (a_seconds: separate ARRAYED_LIST [REAL_64]; a_voices, a_velocities: separate ARRAYED_LIST [INTEGER]): DRUMS_HIT_LIST
			-- The hits in the three lists, on this processor; those that cannot follow the ones before are left out.
		local
			i, n: INTEGER
			l_seconds: REAL_64
			l_voice, l_velocity: INTEGER
		do
			n := a_seconds.count.min (a_voices.count).min (a_velocities.count)
			create Result.make (n)
			from i := 1 until i > n loop
				l_seconds := a_seconds.i_th (i)
				l_voice := a_voices.i_th (i)
				l_velocity := a_velocities.i_th (i)
				if Result.is_valid_hit (l_seconds, l_voice, l_velocity) then
					Result.extend (l_seconds, l_voice, l_velocity)
				end
				i := i + 1
			end
		end

	put_analyze (a_control: separate DRUMS_ANALYSIS_CONTROL; a_path: READABLE_STRING_GENERAL)
		require
			path_given: not a_path.is_empty
		do
			a_control.analyze (a_path)
		end

	put_quit (a_control: separate DRUMS_ANALYSIS_CONTROL)
		do
			a_control.quit
		end

invariant
	texts_attached: status_note /= Void and stem_path /= Void and last_error /= Void
	beats_attached: beats /= Void and downbeats /= Void and beat_error /= Void
	hits_attached: hits /= Void and hit_error /= Void

end
