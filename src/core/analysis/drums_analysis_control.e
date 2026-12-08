note
	description: "[
		The object the window and the analyzer share (step 3b), on a processor of its own like
		DRUMS_PLAYER_CONTROL: the window asks for a song to be analyzed and reads how it goes; the
		analyzer takes the request and publishes its notes and result. Each side holds it for one short
		call, so a long separation never makes the window wait. Texts are copied in and copied out.

		Requests are numbered: a new request replaces one not yet taken, and the result names the request
		it answers, so the window can tell a stale result from the one it wants. The beats (step 3d) come
		first, under their own serial, so the bars show while the drums are still being separated.
	]"
	author: "Larry Rix"

class
	DRUMS_ANALYSIS_CONTROL

inherit
	DRUMS_SEPARATE_TEXT

create
	make

feature {NONE} -- Initialization

	make
			-- Nothing asked, nothing done.
		do
			create requested_path.make_empty
			create status_note.make_empty
			create stem_path.make_empty
			create last_error.make_empty
			create beats.make (0)
			create downbeats.make (0)
			create beat_error.make_empty
			create hit_seconds.make (0)
			create hit_voices.make (0)
			create hit_velocities.make (0)
			create hit_error.make_empty
		ensure
			no_hits: hits_serial = 0
			idle: request_serial = 0 and done_serial = 0 and not is_busy
			no_beats: beats_serial = 0
		end

feature -- Commands from the window

	analyze (a_path: separate READABLE_STRING_GENERAL)
			-- Ask for the drums of the song at `a_path'.
		require
			path_given: not a_path.is_empty
		do
			requested_path := copied_text (a_path)
			request_serial := request_serial + 1
		ensure
			counted: request_serial = old request_serial + 1
		end

	quit
			-- Ask the analyzer to finish its run.
		do
			quit_requested := True
		ensure
			asked: quit_requested
		end

feature -- Requests, for the analyzer

	requested_path: STRING_32
			-- The song of the latest request.

	request_serial: INTEGER
			-- How many requests have been made.

	quit_requested: BOOLEAN
			-- Should the analyzer stop?

feature -- Status, for the window

	status_note: STRING_32
			-- What the analyzer is doing now, for the user; empty when nothing.

	is_busy: BOOLEAN
			-- Is a request being worked on?

	done_serial: INTEGER
			-- The request the result below answers (0: none yet).

	stem_path: STRING_32
			-- The drum stem's file for request `done_serial'; empty when it failed.

	last_error: STRING_32
			-- Why request `done_serial' failed; empty when it worked.

	is_on_gpu: BOOLEAN
			-- Did the graphics card separate it?

	seconds: REAL_64
			-- How long the separation took (0 when the stem was already there).

	beats_serial: INTEGER
			-- The request the beats below answer (0: none yet).

	beats: ARRAYED_LIST [REAL_64]
			-- The beats of request `beats_serial', in seconds; empty when none were found.

	downbeats: ARRAYED_LIST [REAL_64]
			-- Its downbeats, each one of `beats'.

	beat_error: STRING_32
			-- Why no beats were found for request `beats_serial'; empty when they were.

	beat_seconds: REAL_64
			-- How long finding them took.

	are_beats_on_gpu: BOOLEAN
			-- Did the graphics card find them?

	hits_serial: INTEGER
			-- The request the hits below answer (0: none yet).

	hit_seconds: ARRAYED_LIST [REAL_64]
			-- When the drum hits of request `hits_serial' are (step 3e); empty when none were found.

	hit_voices: ARRAYED_LIST [INTEGER]
			-- Which drum ({DRUM_VOICE}) each is on.

	hit_velocities: ARRAYED_LIST [INTEGER]
			-- How hard each is, 1 to 127.

	hit_error: STRING_32
			-- Why no hits were looked for or found for request `hits_serial'; empty when they were.

	is_license_needed: BOOLEAN
			-- Were no hits looked for because the user has not accepted the transcription model's license?

	hit_seconds_taken: REAL_64
			-- How long finding the hits took.

feature -- Publishing, from the analyzer

	publish_note (a_text: separate READABLE_STRING_GENERAL)
			-- Say what the analyzer is doing (`status_note').
		do
			status_note := copied_text (a_text)
		end

	publish_busy (a_busy: BOOLEAN)
			-- The analyzer starts or finishes a request.
		do
			is_busy := a_busy
		ensure
			set: is_busy = a_busy
		end

	publish_done (a_serial: INTEGER; a_stem, a_error: separate READABLE_STRING_GENERAL; a_on_gpu: BOOLEAN; a_seconds: REAL_64)
			-- Publish the answer to request `a_serial'.
		require
			serial_valid: a_serial >= 1
		do
			done_serial := a_serial
			stem_path := copied_text (a_stem)
			last_error := copied_text (a_error)
			is_on_gpu := a_on_gpu
			seconds := a_seconds
		ensure
			set: done_serial = a_serial and is_on_gpu = a_on_gpu and seconds = a_seconds
		end

	publish_beats (a_serial: INTEGER; a_beats, a_downbeats: separate ARRAYED_LIST [REAL_64]; a_error: separate READABLE_STRING_GENERAL; a_on_gpu: BOOLEAN; a_seconds: REAL_64)
			-- Publish the beats of request `a_serial'.
		require
			serial_valid: a_serial >= 1
		do
			beats := copied_reals (a_beats)
			downbeats := copied_reals (a_downbeats)
			beat_error := copied_text (a_error)
			are_beats_on_gpu := a_on_gpu
			beat_seconds := a_seconds
			beats_serial := a_serial
		ensure
			set: beats_serial = a_serial and beats.count = a_beats.count and downbeats.count = a_downbeats.count
		end

	publish_hits (a_serial: INTEGER; a_seconds: separate ARRAYED_LIST [REAL_64]; a_voices, a_velocities: separate ARRAYED_LIST [INTEGER];
			a_error: separate READABLE_STRING_GENERAL; a_license_needed: BOOLEAN; a_taken: REAL_64)
			-- Publish the drum hits of request `a_serial'.
		require
			serial_valid: a_serial >= 1
			side_by_side: a_seconds.count = a_voices.count and a_voices.count = a_velocities.count
		do
			hit_seconds := copied_reals (a_seconds)
			hit_voices := copied_integers (a_voices)
			hit_velocities := copied_integers (a_velocities)
			hit_error := copied_text (a_error)
			is_license_needed := a_license_needed
			hit_seconds_taken := a_taken
			hits_serial := a_serial
		ensure
			set: hits_serial = a_serial and hit_seconds.count = a_seconds.count and is_license_needed = a_license_needed
		end

invariant
	hits_side_by_side: hit_seconds.count = hit_voices.count and hit_voices.count = hit_velocities.count
	texts_attached: requested_path /= Void and status_note /= Void and stem_path /= Void and last_error /= Void
	beats_attached: beats /= Void and downbeats /= Void and beat_error /= Void
	beats_serial_not_negative: beats_serial >= 0
	serials_not_negative: request_serial >= 0 and done_serial >= 0

end
