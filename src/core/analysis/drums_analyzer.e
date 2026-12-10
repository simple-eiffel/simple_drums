note
	description: "[
		Separates the drums of a song on a processor of its own (step 3b), so playback and the window
		never wait for it. The window launches it like the audio worker (create it separate, attach a
		DRUMS_ANALYSIS_CONTROL, call `run'); a test calls `analyze' directly.

		`analyze' fetches what is missing on first use (the drum separation model; NVIDIA's graphics card
		plug-in where it is wanted), reads the song as 44.1 kHz stereo, separates it (DRUMS_STEM_SEPARATOR,
		on the card when it loads), takes the stem back to the song's own rate (so the player can play it
		beside the song, step 3c) and writes it as a float WAV named by the song's SHA-256 in the data
		folder's stems folder. A stem already there is used as it is when it is at the song's rate; one at
		another rate (a stem kept from step 3b, at 44.1 kHz) is made again. The stem is written under a
		.part name and renamed when whole, so a stem file is always complete.

		Before the stem, `analyze' finds the song's beats and downbeats (step 3d, DRUMS_BEAT_TRACKER, about
		a second) and publishes them at once, so the bars show while the drums are being separated. A
		failure there is told in `beat_error' and does not stop the separation. The beats of the song asked
		last are kept, so asking again answers at once (step 3g keeps them on disk).

		Once the stem is there, `analyze' finds the drum hits in it (step 3e, DRUMS_TRANSCRIBER, under a
		second) and publishes them before the stem's answer. The transcription model is ADTOF, licensed for
		non-commercial use: it is fetched and used only when the user has accepted that license
		(DRUM_MODELS.is_license_accepted); until then `is_license_needed' says so and everything else works.
		The hits of the song asked last are kept, like its beats.

		What was found is kept beside the stem (step 3g, DRUMS_ANALYSIS_CACHE): a song asked again, in
		this run or a later one, gets its beats and hits from those files and its stem from the stem file,
		so no model is opened for it. `were_beats_kept' and `were_hits_kept' say so.

		A failed plug-in download is not a failure: the processor separates the song instead. The
		separator and the beat tracker stay open between songs (the card's engine builds cost seconds).
	]"
	author: "Larry Rix"

class
	DRUMS_ANALYZER

inherit
	DRUMS_SEPARATE_TEXT

create
	make,
	make_with_stems_folder

feature {NONE} -- Initialization

	make
			-- Ready, with stems in the data folder.
		do
			stems_folder := (create {DRUMS_DATA_FOLDER}).stems
			create models.make
			create plugin.make
			create last_error.make_empty
			create pending_path.make_empty
			create environment
			create last_beats.make (0)
			create last_downbeats.make (0)
			create beat_error.make_empty
			create beats_key.make_empty
			create last_hits.make (0)
			create hit_error.make_empty
			create hits_key.make_empty
			create cache.make
		ensure
			no_error: not has_error
		end

	make_with_stems_folder (a_folder: separate READABLE_STRING_GENERAL)
			-- Ready, with stems in the folder `a_folder' (tests, from another processor).
		require
			named: not a_folder.is_empty
		do
			make
			create stems_folder.make_from_string (copied_text (a_folder))
		ensure
			no_error: not has_error
		end

feature -- Running (on its own processor)

	attach_control (a_control: separate DRUMS_ANALYSIS_CONTROL)
			-- Take requests from `a_control' and publish there.
		do
			control := a_control
		ensure
			attached_control: control = a_control
		end

	run
			-- Work until the control asks to quit: take the latest request, analyze it, publish, sleep.
		local
			l_serial: INTEGER
			l_path: STRING_32
		do
			from until quit_requested loop
				if attached control as al_control then
					take_request (al_control)
				end
				if pending_serial > answered_serial and not quit_requested then
					l_serial := pending_serial
					l_path := pending_path.twin
					tell_busy (True)
					working_serial := l_serial
					analyze (create {PATH}.make_from_string (l_path))
					answered_serial := l_serial
					tell_done (l_serial)
					tell_busy (False)
				end
				if not quit_requested then
					environment.sleep (Idle_nanoseconds)
				end
			end
			if attached tracker as al_tracker then
				al_tracker.close
			end
			if attached separator as al_separator then
				al_separator.close
			end
			if attached transcriber as al_transcriber then
				al_transcriber.close
			end
			has_finished := True
		ensure
			finished: has_finished
		end

	has_finished: BOOLEAN
			-- Has `run' returned?

feature -- Access

	stems_folder: PATH
			-- Where the stems are kept.

	last_stem_path: detachable PATH
			-- The drum stem of the last `analyze'.

	last_error: STRING_32
			-- Why the last `analyze' failed; empty when it worked.

	last_seconds: REAL_64
			-- How long the last separation took (0 when the stem was already there).

	was_cached: BOOLEAN
			-- Was the stem of the last `analyze' already there?

	was_on_gpu: BOOLEAN
			-- Did the graphics card separate the last song?

	note_count: INTEGER
			-- Notes told during the last `analyze' (tests).

	last_beats: ARRAYED_LIST [REAL_64]
			-- The beats of the song of the last `analyze', in seconds; empty when none were found.

	last_downbeats: ARRAYED_LIST [REAL_64]
			-- Its downbeats, each one of `last_beats'.

	beat_error: STRING_32
			-- Why the last `analyze' found no beats; empty when it did.

	beat_seconds: REAL_64
			-- How long finding them took (the song's decoding included).

	were_beats_on_gpu: BOOLEAN
			-- Did the graphics card find them?

	last_hits: DRUMS_HIT_LIST
			-- The drum hits of the song of the last `analyze'; empty when none were looked for or found.

	hit_error: STRING_32
			-- Why the last `analyze' could not find hits; empty when it did or did not look.

	is_license_needed: BOOLEAN
			-- Did the last `analyze' not look for hits because the transcription model's license is not accepted?

	hit_seconds: REAL_64
			-- How long finding the hits took (reading the stem included).

	were_beats_kept: BOOLEAN
			-- Did the beats of the last `analyze' come from an earlier look at the song (step 3g)?

	were_hits_kept: BOOLEAN
			-- Did its hits?

	cache: DRUMS_ANALYSIS_CACHE
			-- What was found in each song, kept beside its stem.

	models: DRUM_MODELS
			-- The analysis models.

	plugin: DRUMS_GPU_PLUGIN
			-- The graphics card plug-in.

	stem_path (a_song: PATH): detachable PATH
			-- Where the stem of `a_song' goes: its SHA-256 and ".drums.wav" in `stems_folder'; Void when the
			-- song cannot be read.
		do
			if attached (create {SIMPLE_HASH}.make).sha256_path (a_song) as al_hash then
				Result := stems_folder.extended (al_hash + Stem_extension)
			end
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `analyze' fail?
		do
			Result := not last_error.is_empty
		end

	is_stem_current (a_song, a_stem: PATH): BOOLEAN
			-- Is there a stem file at `a_stem' at `a_song''s own rate? A stem kept from step 3b is at 44.1 kHz
			-- whatever the song's rate, and the player takes a stem only at its song's rate (step 3c).
		local
			l_rate: INTEGER
		do
			if (create {RAW_FILE}.make_with_path (a_stem)).exists then
				l_rate := rate_of (a_stem)
				Result := l_rate > 0 and l_rate = rate_of (a_song)
			end
		end

feature -- Change

	set_transcription_model (a_path: separate READABLE_STRING_GENERAL)
			-- Use the transcription model at `a_path' instead of the data folder's, whatever the license's
			-- state there (tests, which keep the model in test_media and leave the user's acceptance alone).
		require
			named: not a_path.is_empty
		do
			create transcription_model.make_from_string (copied_text (a_path))
		ensure
			set: attached transcription_model
		end

	set_stems_folder (a_folder: PATH)
			-- Keep the stems in `a_folder' instead (tests).
		do
			stems_folder := a_folder
		ensure
			set: stems_folder = a_folder
		end

feature -- Basic operations

	analyze (a_song: PATH)
			-- Put the drum stem of `a_song' in `last_stem_path', fetching and separating what is needed.
		local
			l_song: DRUMS_STEREO_AUDIO
			l_folder: DIRECTORY
			l_part: PATH
			l_file: RAW_FILE
			l_stem: detachable PATH
		do
			last_error.wipe_out
			last_stem_path := Void
			last_seconds := 0.0
			was_cached := False
			was_on_gpu := False
			note_count := 0
			l_stem := stem_path (a_song)
			find_beats (a_song, l_stem)
			if attached l_stem as al_stem then
				if is_stem_current (a_song, al_stem) then
					was_cached := True
					last_stem_path := al_stem
					find_hits (Void, al_stem)
				else
					create l_file.make_with_path (al_stem)
					if l_file.exists then
							-- a stem at another rate (kept from step 3b): made again, and a rename cannot replace a file
						l_file.delete
					end
					open_separator
					if not has_error and then attached separator as al_separator then
						tell_note ({STRING_32} "Reading the song for its drums")
						create l_song.make (0, al_separator.Sample_rate)
						l_song.read (a_song, al_separator.Sample_rate)
						if l_song.has_error then
							last_error := l_song.last_error.twin
						elseif l_song.frames = 0 then
							last_error := {STRING_32} "The song has no sound to separate"
						else
							tell_note (separating_note (0, 1))
							al_separator.extract_drums (l_song, agent tell_separation)
							if al_separator.has_error then
								last_error := al_separator.last_error.twin
							elseif attached al_separator.last_stem as al_drums then
									-- the hits from the stem as separated, before it goes to the song's rate
								find_hits (al_drums, al_stem)
								if l_song.source_rate /= al_drums.sample_rate then
									al_drums.resample_to (l_song.source_rate)
								end
								create l_folder.make_with_path (stems_folder)
								if not l_folder.exists then
									l_folder.recursive_create_dir
								end
								if attached al_stem.entry as al_entry then
									l_part := stems_folder.extended (al_entry.name + {STRING_32} ".part")
								else
									l_part := stems_folder.extended ("stem.part")
								end
								al_drums.save (l_part)
								if al_drums.has_error then
									last_error := al_drums.last_error.twin
								else
									create l_file.make_with_path (l_part)
									l_file.rename_path (al_stem)
									last_stem_path := al_stem
									last_seconds := al_separator.last_seconds
									was_on_gpu := al_separator.is_on_gpu
								end
							end
						end
					end
				end
			else
				last_error := {STRING_32} "The song cannot be read: " + a_song.name
			end
			tell_note ({STRING_32} "")
		ensure
			stem_or_explained: attached last_stem_path xor has_error
		end

feature {NONE} -- Implementation

	rate_of (a_path: PATH): INTEGER
			-- The rate of the recording at `a_path', from its header; 0 when it cannot be read.
		local
			l_decoder: AUDIO_FLOAT_DECODER
		do
			create l_decoder.make
			if l_decoder.open (a_path.name) then
				Result := l_decoder.sample_rate
				l_decoder.close
			end
		ensure
			not_negative: Result >= 0
		end

	control: detachable separate DRUMS_ANALYSIS_CONTROL
			-- Where requests come from and results go.

	tracker: detachable DRUMS_BEAT_TRACKER
			-- Open once, kept for the next songs.

	working_serial: INTEGER
			-- The request `analyze' is answering (0 when a test calls it directly).

	beats_key: STRING_32
			-- The stem name (SHA-256) of the song whose beats `last_beats' holds; empty when none.

	transcriber: detachable DRUMS_TRANSCRIBER
			-- Open once, kept for the next songs.

	transcription_model: detachable PATH
			-- The model to use instead of the data folder's (tests).

	hits_key: STRING_32
			-- The stem name (SHA-256) of the song whose hits `last_hits' holds; empty when none.

	find_hits (a_drums: detachable DRUMS_STEREO_AUDIO; a_stem: PATH)
			-- Put the drum hits of the stem in `last_hits' and publish them: of `a_drums' (at the transcriber's
			-- rate) when given, else of the stem file `a_stem'. The song asked last keeps its hits.
		require
			at_the_rate: attached a_drums as al_given implies al_given.sample_rate = {DRUMS_TRANSCRIBER}.Sample_rate
		local
			l_clock: DRUMS_KERNELS
			l_started: REAL_64
			l_drums: DRUMS_STEREO_AUDIO
		do
			create l_clock
			l_started := l_clock.now_seconds
			if a_stem.name.same_string (hits_key) and last_hits.count > 0 then
					-- the song asked last time: its hits as they were
				hit_seconds := 0.0
				were_hits_kept := True
			else
				hits_key.wipe_out
				hit_error.wipe_out
				create last_hits.make (0)
				is_license_needed := False
				were_hits_kept := False
				cache.load_hits (a_stem)
				if cache.is_loaded then
						-- found when the song was looked at before
					last_hits := cache.last_hits
					hits_key := a_stem.name.twin
					were_hits_kept := True
				else
					open_transcriber
				end
				if were_hits_kept then
						-- nothing to find
				elseif hit_error.is_empty and not is_license_needed and then attached transcriber as al_transcriber then
					tell_note ({STRING_32} "Finding the drum hits")
					if attached a_drums as al_given then
						l_drums := al_given
					else
						create l_drums.make (0, al_transcriber.Sample_rate)
						l_drums.read_float_wav (a_stem, al_transcriber.Sample_rate)
					end
					if l_drums.has_error then
						hit_error := l_drums.last_error.twin
					elseif l_drums.frames = 0 then
						hit_error := {STRING_32} "The drum stem has no sound to find hits in"
					else
						al_transcriber.transcribe (l_drums)
						if al_transcriber.has_error then
							hit_error := al_transcriber.last_error.twin
						else
							last_hits := al_transcriber.last_hits
							if last_hits.count > 0 then
								hits_key := a_stem.name.twin
								keep_folder
								cache.save_hits (a_stem, last_hits)
							end
						end
					end
				end
				hit_seconds := l_clock.now_seconds - l_started
			end
			if working_serial >= 1 and then attached control as al_control then
				announce_hits (al_control, working_serial, last_hits.seconds, last_hits.voices, last_hits.velocities, hit_error, is_license_needed, hit_seconds)
			end
		ensure
			found_or_explained: last_hits.count = 0 or (hit_error.is_empty and not is_license_needed)
		end

	keep_folder
			-- Make sure the stems folder is there to keep files in.
		local
			l_folder: DIRECTORY
		do
			create l_folder.make_with_path (stems_folder)
			if not l_folder.exists then
				l_folder.recursive_create_dir
			end
		end

	open_transcriber
			-- Make `transcriber' ready, fetching the transcription model first when it is missing and the user
			-- has accepted its license; without the acceptance, set `is_license_needed'.
		local
			l_transcriber: DRUMS_TRANSCRIBER
			l_model: detachable PATH
		do
			if not attached transcriber as al_open or else not al_open.is_open then
				if attached transcription_model as al_given then
					l_model := al_given
				elseif models.is_installed (models.Transcriber) and models.is_license_accepted then
					l_model := models.path (models.Transcriber)
				elseif models.is_license_accepted then
					models.set_progress_action (agent tell_download (models.title (models.Transcriber), models.megabytes (models.Transcriber), ?, ?))
					models.fetch (models.Transcriber)
					models.set_progress_action (Void)
					if models.has_error then
						hit_error := models.last_error.twin
					else
						l_model := models.path (models.Transcriber)
					end
				else
					is_license_needed := True
				end
				if attached l_model as al_model then
					create l_transcriber.make
					l_transcriber.open (al_model)
					if l_transcriber.has_error then
						hit_error := l_transcriber.last_error.twin
					else
						transcriber := l_transcriber
					end
				end
			end
		ensure
			ready_or_explained: hit_error.is_empty and not is_license_needed implies (attached transcriber as al_ready and then al_ready.is_open)
		end

	announce_hits (a_control: separate DRUMS_ANALYSIS_CONTROL; a_serial: INTEGER; a_seconds: ARRAYED_LIST [REAL_64]; a_voices, a_velocities: ARRAYED_LIST [INTEGER];
			a_error: READABLE_STRING_GENERAL; a_license_needed: BOOLEAN; a_taken: REAL_64)
			-- Publish the hits.
		require
			serial_valid: a_serial >= 1
			side_by_side: a_seconds.count = a_voices.count and a_voices.count = a_velocities.count
		do
			a_control.publish_hits (a_serial, a_seconds, a_voices, a_velocities, a_error, a_license_needed, a_taken)
		end

	find_beats (a_song: PATH; a_key: detachable PATH)
			-- Put the beats of `a_song' (named `a_key' by its SHA-256) in `last_beats' and `last_downbeats', and
			-- publish them. The song asked last keeps its beats.
		local
			l_clock: DRUMS_KERNELS
			l_started: REAL_64
		do
			create l_clock
			l_started := l_clock.now_seconds
			if attached a_key as al_key and then al_key.name.same_string (beats_key) and not last_beats.is_empty then
					-- the song asked last time: its beats as they were
				beat_seconds := 0.0
				were_beats_kept := True
			else
				beats_key.wipe_out
				beat_error.wipe_out
				create last_beats.make (0)
				create last_downbeats.make (0)
				beat_seconds := 0.0
				were_beats_on_gpu := False
				were_beats_kept := False
				if attached a_key as al_key then
					cache.load_beats (al_key)
				end
				if attached a_key and cache.is_loaded then
						-- found when the song was looked at before
					last_beats := cache.last_beats
					last_downbeats := cache.last_downbeats
					were_beats_kept := True
				else
					find_new_beats (a_song)
					if attached a_key as al_key and not last_beats.is_empty then
						keep_folder
						cache.save_beats (al_key, last_beats, last_downbeats)
					end
				end
				if attached a_key as al_key and not last_beats.is_empty then
					beats_key := al_key.name.twin
				end
				beat_seconds := l_clock.now_seconds - l_started
			end
			if working_serial >= 1 and then attached control as al_control then
				announce_beats (al_control, working_serial, last_beats, last_downbeats, beat_error, were_beats_on_gpu, beat_seconds)
			end
		ensure
			found_or_explained: last_beats.is_empty or beat_error.is_empty
		end

	find_new_beats (a_song: PATH)
			-- Find the beats of `a_song' with the tracker.
		local
			l_song: DRUMS_STEREO_AUDIO
		do
			open_tracker
			if beat_error.is_empty and then attached tracker as al_tracker then
				tell_note ({STRING_32} "Finding the beats")
				create l_song.make (0, al_tracker.Sample_rate)
				l_song.read (a_song, al_tracker.Sample_rate)
				if l_song.has_error then
					beat_error := l_song.last_error.twin
				elseif l_song.frames = 0 then
					beat_error := {STRING_32} "The song has no sound to find beats in"
				else
					al_tracker.find_beats (l_song)
					if al_tracker.has_error then
						beat_error := al_tracker.last_error.twin
					else
						last_beats := al_tracker.last_beats
						last_downbeats := al_tracker.last_downbeats
						were_beats_on_gpu := al_tracker.is_on_gpu
					end
				end
			end
		end

	open_tracker
			-- Make `tracker' ready, fetching the beat model and the plug-in first when they are missing.
		local
			l_tracker: DRUMS_BEAT_TRACKER
			l_plugin_folder, l_cache: detachable PATH
		do
			if not attached tracker as al_open or else not al_open.is_open then
				if not models.is_installed (models.Beats) then
					models.set_progress_action (agent tell_download (models.title (models.Beats), models.megabytes (models.Beats), ?, ?))
					models.fetch (models.Beats)
					models.set_progress_action (Void)
					if models.has_error then
						beat_error := models.last_error.twin
					end
				end
				if beat_error.is_empty then
					fetch_plugin
					if plugin.is_installed then
						l_plugin_folder := plugin.home
						l_cache := plugin.cache
						tell_note ({STRING_32} "Getting the graphics card ready to find the beats")
					else
						tell_note ({STRING_32} "Getting ready to find the beats")
					end
					create l_tracker.make
					l_tracker.open (models.path (models.Beats), l_plugin_folder, l_cache)
					if l_tracker.has_error then
						beat_error := l_tracker.last_error.twin
					else
						tracker := l_tracker
					end
				end
			end
		ensure
			ready_or_explained: beat_error.is_empty implies (attached tracker as al_ready and then al_ready.is_open)
		end

	fetch_plugin
			-- Fetch the graphics card plug-in where it is wanted and missing (a failure leaves the processor).
		do
			if plugin.is_wanted and not plugin.is_installed then
				plugin.set_progress_action (agent tell_plugin_download (?, ?))
				plugin.fetch
				plugin.set_progress_action (Void)
			end
		end

	announce_beats (a_control: separate DRUMS_ANALYSIS_CONTROL; a_serial: INTEGER; a_beats, a_downbeats: ARRAYED_LIST [REAL_64]; a_error: READABLE_STRING_GENERAL; a_on_gpu: BOOLEAN; a_seconds: REAL_64)
			-- Publish the beats.
		require
			serial_valid: a_serial >= 1
		do
			a_control.publish_beats (a_serial, a_beats, a_downbeats, a_error, a_on_gpu, a_seconds)
		end

	environment: EXECUTION_ENVIRONMENT
			-- For sleeping.

	separator: detachable DRUMS_STEM_SEPARATOR
			-- Open once, kept for the next songs.

	pending_path: STRING_32
			-- The song of the latest request taken.

	pending_serial: INTEGER
			-- The latest request taken.

	answered_serial: INTEGER
			-- The latest request answered.

	quit_requested: BOOLEAN
			-- Has the control asked to quit?

	open_separator
			-- Make `separator' ready, fetching the model and the plug-in first when they are missing.
		local
			l_separator: DRUMS_STEM_SEPARATOR
			l_plugin_folder, l_cache: detachable PATH
		do
			if not attached separator as al_open or else not al_open.is_open then
				if not models.is_installed (models.Separator) then
					models.set_progress_action (agent tell_download (models.title (models.Separator), models.megabytes (models.Separator), ?, ?))
					models.fetch (models.Separator)
					models.set_progress_action (Void)
					if models.has_error then
						last_error := models.last_error.twin
					end
				end
				if not has_error then
					fetch_plugin
				end
				if not has_error then
					if plugin.is_installed then
						l_plugin_folder := plugin.home
						l_cache := plugin.cache
						tell_note ({STRING_32} "Getting the graphics card ready to separate the drums")
					else
						tell_note ({STRING_32} "Getting ready to separate the drums")
					end
					create l_separator.make
					l_separator.open (models.path (models.Separator), l_plugin_folder, l_cache)
					if l_separator.has_error then
						last_error := l_separator.last_error.twin
					else
						separator := l_separator
					end
				end
			end
		ensure
			ready_or_explained: not has_error implies (attached separator as al_ready and then al_ready.is_open)
		end

	separating_note (a_done, a_all: INTEGER): STRING_32
			-- "Separating the drums: N percent".
		require
			counts_valid: a_all >= 1 and a_done >= 0 and a_done <= a_all
		do
			Result := {STRING_32} "Separating the drums: " + (a_done * 100 // a_all).out + {STRING_32} " percent"
		end

	tell_separation (a_done, a_all: INTEGER)
			-- Tell how far the separation is.
		do
			if a_all >= 1 and a_done >= 0 and a_done <= a_all then
				tell_note (separating_note (a_done, a_all))
			end
		end

	tell_download (a_title: READABLE_STRING_GENERAL; a_megabytes: INTEGER; a_done, a_size: INTEGER_64)
			-- Tell how far the download of the model called `a_title' is.
		do
			if a_size > 0 then
				tell_note ({STRING_32} "Downloading " + a_title.to_string_32 + {STRING_32} " (" + a_megabytes.out + {STRING_32} " MB, only this once): "
					+ (a_done * 100 // a_size).out + {STRING_32} " percent")
			end
		end

	tell_plugin_download (a_done, a_size: INTEGER_64)
			-- Tell how far the plug-in's download is.
		do
			if a_size > 0 then
				tell_note ({STRING_32} "Downloading NVIDIA's graphics card plug-in (" + plugin.Megabytes.out + {STRING_32} " MB, only this once): "
					+ (a_done * 100 // a_size).out + {STRING_32} " percent")
			end
		end

	tell_note (a_text: READABLE_STRING_GENERAL)
			-- Publish `a_text' as the note.
		do
			note_count := note_count + 1
			if attached control as al_control then
				announce_note (al_control, a_text)
			end
		end

	tell_busy (a_busy: BOOLEAN)
			-- Publish that a request starts or ends.
		do
			if attached control as al_control then
				announce_busy (al_control, a_busy)
			end
		end

	tell_done (a_serial: INTEGER)
			-- Publish the answer to request `a_serial'.
		require
			serial_valid: a_serial >= 1
		local
			l_stem: STRING_32
		do
			if attached last_stem_path as al_stem then
				l_stem := al_stem.name
			else
				create l_stem.make_empty
			end
			if attached control as al_control then
				announce_done (al_control, a_serial, l_stem, last_error, was_on_gpu, last_seconds)
			end
		end

	take_request (a_control: separate DRUMS_ANALYSIS_CONTROL)
			-- Copy the latest request and the quit flag out of `a_control'.
		do
			quit_requested := a_control.quit_requested
			if a_control.request_serial > pending_serial then
				pending_serial := a_control.request_serial
				pending_path := copied_text (a_control.requested_path)
			end
		end

	announce_note (a_control: separate DRUMS_ANALYSIS_CONTROL; a_text: READABLE_STRING_GENERAL)
			-- Publish the note.
		do
			a_control.publish_note (a_text)
		end

	announce_busy (a_control: separate DRUMS_ANALYSIS_CONTROL; a_busy: BOOLEAN)
			-- Publish busy or idle.
		do
			a_control.publish_busy (a_busy)
		end

	announce_done (a_control: separate DRUMS_ANALYSIS_CONTROL; a_serial: INTEGER; a_stem, a_error: READABLE_STRING_GENERAL; a_on_gpu: BOOLEAN; a_seconds: REAL_64)
			-- Publish an answer.
		require
			serial_valid: a_serial >= 1
		do
			a_control.publish_done (a_serial, a_stem, a_error, a_on_gpu, a_seconds)
		end

feature -- Constants

	Stem_extension: STRING_8 = ".drums.wav"
			-- After the song's SHA-256 in a stem's name.

	Idle_nanoseconds: INTEGER_64 = 50_000_000
			-- Sleep between looks at the control (50 ms).

invariant
	error_attached: last_error /= Void
	beats_attached: last_beats /= Void and last_downbeats /= Void and beat_error /= Void
	hits_attached: last_hits /= Void and hit_error /= Void
	answered_not_ahead: answered_serial <= pending_serial

end
