note
	description: "[
		The drum hits of a drum stem (step 3e): ADTOF (DRUM_MODELS.Transcriber, CC BY-NC-SA 4.0, used only
		once the user has accepted that license) through simple_onnx, on the processor: the model is
		small (1.8 MB; half a second for a 4-minute song), and the processor is the same everywhere.

		The front end is simple_dsp's, which matches the PyTorch port's (spike S3): the mean of the two
		channels at 44,100 hertz, an STFT of 2048 with hop 441 (a symmetric Hann window, the signal padded
		with zeros), the lowest 1,024 bins' magnitudes, 84 logarithmic bands (12 an octave from 20 to
		20,000 hertz, each summing to one), and log10 (1 + x): 100 frames a second. The model answers
		each frame with 5 drums: kick, snare, toms, hi-hat, cymbals. DRUMS_HIT_PEAKS picks the hits.

		The model does not tell how hard a hit is. `transcribe' estimates it from the stem itself: the
		magnitude in the drum's own band (Band_low, Band_high) in the 4 frames from the hit, against the
		loudest hit of that drum in the song, as a velocity (127 the loudest; the square root of the
		share, so a hit at a quarter of the loudest's magnitude is 64). An estimate: drums struck
		together share their bands.

		The 5 drums become the voices kick, snare, rack tom 1, closed hi-hat and crash: the model does
		not tell an open hi-hat from a closed one, a ride from a crash, or one tom from another.
	]"
	author: "Larry Rix"

class
	DRUMS_TRANSCRIBER

inherit
	DRUMS_ONNX_SHARED

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to `open'.
		do
			create last_error.make_empty
			create last_hits.make (0)
			create peaks
			create stft.make (Fft_size, Hop, create {DSP_WINDOW}.make_hann (Fft_size, False))
			stft.set_pad_zero
			stft.set_bin_count (Bins)
			create bands.make_logarithmic (Sample_rate, Fft_size, 12, 20.0, 20_000.0, True, True)
		ensure
			closed: not is_open
			bands_as_the_model_takes: bands.bands = Band_count and bands.bins = Bins
		end

feature -- Access

	last_error: STRING_32
			-- Why the last `open' or `transcribe' failed; empty when it worked.

	last_hits: DRUMS_HIT_LIST
			-- The hits the last `transcribe' found.

	load_seconds: REAL_64
			-- How long the last `open' took.

	last_seconds: REAL_64
			-- How long the last `transcribe' took.

	feature_seconds: REAL_64
			-- The front end's part of `last_seconds'.

	model_seconds: REAL_64
			-- The model's part of `last_seconds'.

	last_frames: INTEGER
			-- Frames (100 a second) the last `transcribe' looked at.

	peaks: DRUMS_HIT_PEAKS
			-- Picks the hits out of the model's answer.

	voice_of (a_class: INTEGER): INTEGER
			-- The voice ({DRUM_VOICE}) the model's drum `a_class' is written as.
		require
			class_valid: peaks.is_class (a_class)
		do
			inspect a_class
			when {DRUMS_HIT_PEAKS}.Kick then Result := {DRUM_VOICE}.Kick
			when {DRUMS_HIT_PEAKS}.Snare then Result := {DRUM_VOICE}.Snare
			when {DRUMS_HIT_PEAKS}.Toms then Result := {DRUM_VOICE}.Rack_tom_1
			when {DRUMS_HIT_PEAKS}.Hi_hat then Result := {DRUM_VOICE}.Hi_hat_closed
			else Result := {DRUM_VOICE}.Crash
			end
		ensure
			a_voice: (create {DRUM_VOICE}).is_valid (Result)
		end

	band_low (a_class: INTEGER): INTEGER
			-- The lowest bin (from 0; a bin is 21.5 hertz) of the band a hit of `a_class' is measured in.
		require
			class_valid: peaks.is_class (a_class)
		do
			inspect a_class
			when {DRUMS_HIT_PEAKS}.Kick then Result := 1
			when {DRUMS_HIT_PEAKS}.Snare then Result := 7
			when {DRUMS_HIT_PEAKS}.Toms then Result := 3
			when {DRUMS_HIT_PEAKS}.Hi_hat then Result := 325
			else Result := 186
			end
		ensure
			inside: Result >= 0 and Result <= band_high (a_class)
		end

	band_high (a_class: INTEGER): INTEGER
			-- The highest bin of that band: kick 30 to 130 hertz, toms 70 to 350, snare 150 to 1,000,
			-- hi-hat 7,000 to 16,000, cymbals 4,000 to 16,000.
		require
			class_valid: peaks.is_class (a_class)
		do
			inspect a_class
			when {DRUMS_HIT_PEAKS}.Kick then Result := 6
			when {DRUMS_HIT_PEAKS}.Snare then Result := 46
			when {DRUMS_HIT_PEAKS}.Toms then Result := 16
			else Result := 743
			end
		ensure
			inside: Result < Bins
		end

feature -- Status report

	is_open: BOOLEAN
			-- Is a session ready?
		do
			Result := attached session as al_session and then al_session.is_loaded
		end

	has_error: BOOLEAN
			-- Did the last `open' or `transcribe' fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	open (a_model: PATH)
			-- Build a session for the model at `a_model', on the processor.
		require
			closed: not is_open
		local
			l_clock: DRUMS_KERNELS
			l_started: REAL_64
			l_utf: UTF_CONVERTER
			l_session: ONNX_SESSION
		do
			create l_clock
			l_started := l_clock.now_seconds
			last_error.wipe_out
			if not (create {RAW_FILE}.make_with_path (a_model)).exists then
				last_error := {STRING_32} "The drum transcription model is not at " + a_model.name
			elseif not onnx.environment.is_ready then
				last_error := {STRING_32} "ONNX Runtime is not ready: an older onnxruntime library was loaded"
			else
				create l_session.make (create {ONNX_MODEL}.make (l_utf.string_32_to_utf_8_string_8 (a_model.name)), onnx.environment)
				l_session.load
				if l_session.is_loaded then
					session := l_session
				elseif attached l_session.last_error as al_reason and then not al_reason.is_empty then
					last_error := {STRING_32} "The drum transcription model could not be loaded: " + al_reason.to_string_32
				else
					last_error := {STRING_32} "The drum transcription model could not be loaded"
				end
			end
			load_seconds := l_clock.now_seconds - l_started
		ensure
			open_or_explained: is_open xor has_error
		end

	transcribe (a_stem: DRUMS_STEREO_AUDIO)
			-- Put the hits of the drum stem `a_stem' (at Sample_rate) in `last_hits'.
		require
			open: is_open
			rate: a_stem.sample_rate = Sample_rate
			not_empty: a_stem.frames > 0
		local
			l_clock: DRUMS_KERNELS
			l_started, l_run_started: REAL_64
			l_spectrum, l_features: DSP_MATRIX
			l_input: ONNX_TENSOR
			l_inputs: ARRAYED_LIST [TUPLE [name: STRING; tensor: ONNX_TENSOR]]
			l_names: ARRAYED_LIST [STRING]
			l_result: ONNX_RESULT
			l_answer: MANAGED_POINTER
			l_frames: INTEGER
		do
			create l_clock
			l_started := l_clock.now_seconds
			last_error.wipe_out
			create last_hits.make (0)
			model_seconds := 0.0
			l_spectrum := stft.magnitude (a_stem.new_mono)
			l_features := bands.apply (l_spectrum)
			l_features.apply_log10_1p
			feature_seconds := l_clock.now_seconds - l_started
			l_frames := l_features.rows
			last_frames := l_frames
			if l_frames >= 1 and then attached session as al_session then
				create l_input.make_float32 (onnx.create_shape (<<1, l_frames, Band_count, 1>>))
				l_input.set_data_from_pointer (l_features.data.item)
				create l_inputs.make (1)
				l_inputs.extend (["features", l_input])
				create l_names.make (1)
				l_names.extend ("activations")
				l_run_started := l_clock.now_seconds
				l_result := al_session.execute_all (l_inputs, l_names)
				model_seconds := l_clock.now_seconds - l_run_started
				if l_result.is_success and then l_result.output_tensors.count = 1
					and then l_result.output_tensors [1].element_count = l_frames * {DRUMS_HIT_PEAKS}.Class_count
				then
					create l_answer.make (l_frames * {DRUMS_HIT_PEAKS}.Class_count * 4)
					l_result.output_tensors [1].copy_data_to (l_answer.item)
					last_hits := hits_of (l_answer, l_frames, l_spectrum)
				elseif l_result.is_success then
					last_error := {STRING_32} "The drum transcription model gave an answer of the wrong size"
				else
					last_error := {STRING_32} "The drum transcription model failed: " + l_result.error_message.to_string_32
				end
			end
			last_seconds := l_clock.now_seconds - l_started
		ensure
			found_or_explained: has_error implies last_hits.count = 0
		end

	close
			-- Release the session.
		do
			if attached session as al_session and then al_session.is_loaded then
				al_session.unload
			end
			session := Void
		ensure
			closed: not is_open
		end

feature -- Constants

	Sample_rate: INTEGER = 44_100
			-- The rate the model was trained at.

	Fft_size: INTEGER = 2048
			-- The STFT's length.

	Hop: INTEGER = 441
			-- Samples from one frame to the next (100 frames a second).

	Bins: INTEGER = 1024
			-- The lowest bins of the STFT, the ones the bands are made of.

	Band_count: INTEGER = 84
			-- Bands a frame.

	Strength_frames: INTEGER = 4
			-- Frames from a hit in which its magnitude is measured.

feature {NONE} -- Implementation

	session: detachable ONNX_SESSION
			-- The model's session.

	stft: DSP_STFT
			-- The front end's transform.

	bands: DSP_FILTERBANK
			-- The front end's bands.

	hits_of (a_answer: MANAGED_POINTER; a_frames: INTEGER; a_spectrum: DSP_MATRIX): DRUMS_HIT_LIST
			-- The hits in the model's answer `a_answer' (`a_frames' rows of 5), in time order, each as
			-- hard as `a_spectrum' (frames by Bins) shows it.
		require
			answer_fits: a_answer.count >= a_frames * {DRUMS_HIT_PEAKS}.Class_count * 4
			spectrum_fits: a_spectrum.rows >= a_frames and a_spectrum.columns = Bins
		local
			l_frames: ARRAY [ARRAYED_LIST [INTEGER]]
			l_levels: ARRAY [ARRAYED_LIST [REAL_64]]
			l_loudest: ARRAY [REAL_64]
			l_next: ARRAY [INTEGER]
			l_onsets: ARRAYED_LIST [INTEGER]
			l_strengths: ARRAYED_LIST [REAL_64]
			l_level: REAL_64
			c, l_class, l_frame, l_velocity, l_total: INTEGER
		do
			create l_frames.make_filled (create {ARRAYED_LIST [INTEGER]}.make (0), 0, {DRUMS_HIT_PEAKS}.Class_count - 1)
			create l_levels.make_filled (create {ARRAYED_LIST [REAL_64]}.make (0), 0, {DRUMS_HIT_PEAKS}.Class_count - 1)
			create l_loudest.make_filled (0.0, 0, {DRUMS_HIT_PEAKS}.Class_count - 1)
			create l_next.make_filled (1, 0, {DRUMS_HIT_PEAKS}.Class_count - 1)
			from c := 0 until c >= {DRUMS_HIT_PEAKS}.Class_count loop
				l_onsets := peaks.onset_frames (a_answer, a_frames, c)
				create l_strengths.make (l_onsets.count)
				across l_onsets as ic loop
					l_level := c_band_peak (a_spectrum.data.item, Bins, a_frames, ic, Strength_frames, band_low (c), band_high (c))
					l_strengths.extend (l_level)
					l_loudest [c] := l_loudest [c].max (l_level)
				end
				l_frames [c] := l_onsets
				l_levels [c] := l_strengths
				l_total := l_total + l_onsets.count
				c := c + 1
			end
				-- the five lists into one, by time (a drum earlier in the model's order first at the same frame)
			create Result.make (l_total)
			from until Result.count >= l_total loop
				l_class := -1
				from c := 0 until c >= {DRUMS_HIT_PEAKS}.Class_count loop
					if l_next [c] <= l_frames [c].count and then (l_class < 0 or else l_frames [c] [l_next [c]] < l_frame) then
						l_class := c
						l_frame := l_frames [c] [l_next [c]]
					end
					c := c + 1
				end
				check found: l_class >= 0 then
					if l_loudest [l_class] > 0.0 then
						l_velocity := (127.0 * {DOUBLE_MATH}.sqrt (l_levels [l_class] [l_next [l_class]] / l_loudest [l_class])).rounded.max (1).min (127)
					else
						l_velocity := 64
					end
					Result.extend (l_frame / {DRUMS_HIT_PEAKS}.Frames_per_second, voice_of (l_class), l_velocity)
					l_next [l_class] := l_next [l_class] + 1
				end
			end
		end

	c_band_peak (a_spectrum: POINTER; a_bins, a_frames, a_frame, a_count, a_low, a_high: INTEGER): REAL_64
			-- The largest, over the `a_count' frames from `a_frame' (those there are), of the sum of bins
			-- `a_low' to `a_high' of the spectrum `a_spectrum' (`a_frames' rows of `a_bins' float32).
		require
			spectrum_given: a_spectrum /= default_pointer
			frame_inside: a_frame >= 0 and a_frame < a_frames
			count_positive: a_count >= 1
			band_inside: a_low >= 0 and a_low <= a_high and a_high < a_bins
		external
			"C inline"
		alias
			"[
				{
					const float *l_rows = (const float *) $a_spectrum;
					double l_best = 0.0;
					EIF_INTEGER f, b;
					for (f = $a_frame; f < $a_frame + $a_count && f < $a_frames; f++) {
						const float *l_row = l_rows + (size_t) f * (size_t) $a_bins;
						double l_sum = 0.0;
						for (b = $a_low; b <= $a_high; b++) {
							l_sum += (double) l_row [b];
						}
						if (l_sum > l_best) {
							l_best = l_sum;
						}
					}
					return (EIF_REAL_64) l_best;
				}
			]"
		ensure
			not_negative: Result >= 0.0
		end

invariant
	error_attached: last_error /= Void

end
