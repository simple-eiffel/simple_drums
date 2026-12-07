note
	description: "[
		The beats and downbeats of a song (step 3d): Beat This! (DRUM_MODELS.Beats, MIT) through
		simple_onnx, on the graphics card when NVIDIA's TensorRT for RTX plug-in is given and loads, on the
		processor otherwise, as DRUMS_STEM_SEPARATOR does. The front end is simple_dsp's, which matches the
		official one: the mean of the two channels at 22,050 hertz, an STFT of 1024 with hop 441
		(normalized), 128 mel bands from 30 to 11,000 hertz, and log(1 + 1000 x): 50 frames a second.

		The model takes exactly 1500 frames (29.8 seconds) a window, so `find_beats' does what the
		official split_piece and aggregate_prediction do (spike S4): windows 1500 apart less a border of
		6 frames on each side, the first answer for a frame kept, the last window moved back to end at
		the song's end, and a song shorter than one window padded with silent frames (log of silence is
		exactly 0). S4 measured what the padding costs: a few beats on pieces under 29.8 seconds. Then
		DRUMS_BEAT_PEAKS picks the beats and downbeats.
	]"
	author: "Larry Rix"

class
	DRUMS_BEAT_TRACKER

inherit
	DRUMS_ONNX_SHARED

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to `open'.
		do
			create last_error.make_empty
			create gpu_error.make_empty
			create last_beats.make (0)
			create last_downbeats.make (0)
			create stft.make (Fft_size, Hop, create {DSP_WINDOW}.make_hann (Fft_size, True))
			stft.set_normalized (True)
			create mel.make_mel (Sample_rate, Fft_size, Mel_bands, 30.0, 11_000.0, False, False)
		ensure
			closed: not is_open
		end

feature -- Access

	last_error: STRING_32
			-- Why the last `open' or `find_beats' failed; empty when it worked.

	gpu_error: STRING_32
			-- Why the last `open' did not use the graphics card; empty when it did or was not asked to.

	last_beats: ARRAYED_LIST [REAL_64]
			-- The beats the last `find_beats' found, in seconds from the song's start.

	last_downbeats: ARRAYED_LIST [REAL_64]
			-- The first beats of the bars, each one of `last_beats'.

	load_seconds: REAL_64
			-- How long the last `open' took (the engine build on the card included).

	last_seconds: REAL_64
			-- How long the last `find_beats' took.

	feature_seconds: REAL_64
			-- The front end's part of `last_seconds'.

	model_seconds: REAL_64
			-- The model's part of `last_seconds'.

	last_windows: INTEGER
			-- Windows the last `find_beats' ran.

	last_frames: INTEGER
			-- Frames (50 a second) the last `find_beats' looked at.

	provider_name: STRING_8
			-- The execution provider the session runs on.
		do
			if attached session as al_session then
				Result := al_session.active_provider_name
			else
				Result := ""
			end
		end

feature -- Status report

	is_open: BOOLEAN
			-- Is a session ready?
		do
			Result := attached session as al_session and then al_session.is_loaded
		end

	is_on_gpu: BOOLEAN
			-- Does the session run on the graphics card?
		do
			Result := is_open and then provider_name.same_string (Gpu_provider)
		end

	has_error: BOOLEAN
			-- Did the last `open' or `find_beats' fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	open (a_model: PATH; a_plugin: detachable PATH; a_cache: detachable PATH)
			-- Build a session for the model at `a_model': on the graphics card through the plug-in folder
			-- `a_plugin' when given (keeping its engines in `a_cache' when given), else on the processor.
		require
			closed: not is_open
		local
			l_clock: DRUMS_KERNELS
			l_started: REAL_64
			l_utf: UTF_CONVERTER
			l_model_name: STRING_8
			l_folder: DIRECTORY
		do
			create l_clock
			l_started := l_clock.now_seconds
			last_error.wipe_out
			gpu_error.wipe_out
			l_model_name := l_utf.string_32_to_utf_8_string_8 (a_model.name)
			if not (create {RAW_FILE}.make_with_path (a_model)).exists then
				last_error := {STRING_32} "The beat model is not at " + a_model.name
			elseif not onnx.environment.is_ready then
				last_error := {STRING_32} "ONNX Runtime is not ready: an older onnxruntime library was loaded"
			else
				if attached a_plugin as al_plugin then
					if not {PLATFORM}.is_windows then
						gpu_error := {STRING_32} "the graphics card plug-in is used on Windows only so far"
					elseif not (create {RAW_FILE}.make_with_path (al_plugin.extended (Gpu_library))).exists then
						gpu_error := {STRING_32} "the plug-in is not in " + al_plugin.name
					else
						if not holds_gpu then
							hold_gpu (Gpu_provider, al_plugin.extended (Gpu_library).name)
						end
						if not holds_gpu then
							gpu_error := {STRING_32} "the plug-in did not register: " + text_of (onnx.environment.last_error)
						elseif attached onnx.environment.ep_device_named (Gpu_provider) as al_device then
							session := new_session (l_model_name)
							if attached session as al_session then
								al_session.use_ep_device (al_device)
								al_session.set_cpu_fallback_allowed (False)
								if attached a_cache as al_cache then
									create l_folder.make_with_path (al_cache)
									if not l_folder.exists then
										l_folder.recursive_create_dir
									end
									al_session.set_provider_option ("nv_runtime_cache_path", l_utf.string_32_to_utf_8_string_8 (al_cache.name))
								end
								al_session.load
								if not al_session.is_loaded then
									gpu_error := {STRING_32} "the card's session did not load: " + text_of (al_session.last_error)
									session := Void
								end
							end
						else
							gpu_error := {STRING_32} "the plug-in found no NVIDIA card it can use"
						end
					end
				end
				if not is_open then
					session := new_session (l_model_name)
					if attached session as al_session then
						al_session.load
						if not al_session.is_loaded then
							last_error := {STRING_32} "The beat model could not be loaded: " + text_of (al_session.last_error)
							session := Void
						end
					end
				end
			end
			load_seconds := l_clock.now_seconds - l_started
		ensure
			open_or_explained: is_open xor has_error
			card_or_why: is_open and attached a_plugin and not is_on_gpu implies not gpu_error.is_empty
		end

	find_beats (a_song: DRUMS_STEREO_AUDIO)
			-- Put the beats and downbeats of `a_song' (at Sample_rate) in `last_beats' and `last_downbeats'.
		require
			open: is_open
			rate: a_song.sample_rate = Sample_rate
			not_empty: a_song.frames > 0
		local
			l_clock: DRUMS_KERNELS
			l_started, l_run_started: REAL_64
			l_mono: DSP_SIGNAL
			l_features: DSP_MATRIX
			l_beat, l_downbeat, l_chunk, l_out_beat, l_out_downbeat: MANAGED_POINTER
			l_done: SPECIAL [BOOLEAN]
			l_input: ONNX_TENSOR
			l_inputs: ARRAYED_LIST [TUPLE [name: STRING; tensor: ONNX_TENSOR]]
			l_names: ARRAYED_LIST [STRING]
			l_result: ONNX_RESULT
			l_peaks: DRUMS_BEAT_PEAKS
			l_frames, l_windows, l_start, l_left_pad, l_from, l_to, l_slice, l_right_pad, l_take, i, j, p: INTEGER
		do
			create l_clock
			l_started := l_clock.now_seconds
			last_error.wipe_out
			create last_beats.make (0)
			create last_downbeats.make (0)
			model_seconds := 0.0
			create l_mono.make (a_song.frames, Sample_rate)
			c_channel_mean (a_song.left, a_song.right, a_song.frames, l_mono.data.item)
			l_features := mel.apply (stft.magnitude (l_mono))
			l_features.apply_log1p (1000.0)
			feature_seconds := l_clock.now_seconds - l_started
			l_frames := l_features.rows
			last_frames := l_frames
			create l_beat.make (l_frames.max (1) * 4)
			create l_downbeat.make (l_frames.max (1) * 4)
			create l_done.make_filled (False, l_frames.max (1))
			from i := 0 until i >= l_frames loop
				l_beat.put_real_32 (-1000.0, i * 4)
				l_downbeat.put_real_32 (-1000.0, i * 4)
				i := i + 1
			end
			create l_chunk.make (Window_frames * Row_bytes)
			create l_out_beat.make (Window_frames * 4)
			create l_out_downbeat.make (Window_frames * 4)
			create l_input.make_float32 (onnx.create_shape (<<1, Window_frames, Mel_bands>>))
			create l_inputs.make (1)
			l_inputs.extend (["spect", l_input])
			create l_names.make (2)
			l_names.extend ("beat")
			l_names.extend ("downbeat")
			l_windows := (l_frames + Stride - 1) // Stride
			if attached session as al_session then
				from i := 0 until i >= l_windows or has_error loop
					l_start := i * Stride - Border_frames
					if i = l_windows - 1 and l_frames > Stride then
						l_start := l_frames - (Window_frames - Border_frames)
					end
					l_left_pad := (- l_start).max (0)
					l_from := l_start.max (0)
					l_to := (l_start + Window_frames).min (l_frames)
					l_slice := (l_to - l_from).max (0)
					l_right_pad := (l_start + Window_frames - l_frames).min (Border_frames).max (0)
					l_chunk.item.memory_set (0, l_chunk.count)
					if l_slice > 0 then
						(l_chunk.item + l_left_pad * Row_bytes).memory_copy (l_features.data.item + l_from * Row_bytes, l_slice * Row_bytes)
					end
					l_input.set_data_from_pointer (l_chunk.item)
					l_run_started := l_clock.now_seconds
					l_result := al_session.execute_all (l_inputs, l_names)
					model_seconds := model_seconds + (l_clock.now_seconds - l_run_started)
					if l_result.is_success and then l_result.output_tensors.count = 2
						and then l_result.output_tensors [1].element_count = Window_frames
						and then l_result.output_tensors [2].element_count = Window_frames
					then
						l_result.output_tensors [1].copy_data_to (l_out_beat.item)
						l_result.output_tensors [2].copy_data_to (l_out_downbeat.item)
						l_take := l_left_pad + l_slice + l_right_pad - 2 * Border_frames
						from j := 0 until j >= l_take loop
							p := l_start + Border_frames + j
							if p >= 0 and p < l_frames and then not l_done [p] then
								l_beat.put_real_32 (l_out_beat.read_real_32 ((Border_frames + j) * 4), p * 4)
								l_downbeat.put_real_32 (l_out_downbeat.read_real_32 ((Border_frames + j) * 4), p * 4)
								l_done [p] := True
							end
							j := j + 1
						end
					elseif l_result.is_success then
						last_error := {STRING_32} "The beat model gave an answer of the wrong size for window " + (i + 1).out
					else
						last_error := {STRING_32} "The beat model failed on window " + (i + 1).out + {STRING_32} ": " + l_result.error_message.to_string_32
					end
					i := i + 1
				end
			end
			last_windows := i
			if not has_error then
				create l_peaks
				last_beats := l_peaks.to_seconds (l_peaks.peak_frames (l_beat, l_frames))
				last_downbeats := l_peaks.snapped_downbeats (last_beats, l_peaks.to_seconds (l_peaks.peak_frames (l_downbeat, l_frames)))
			end
			last_seconds := l_clock.now_seconds - l_started
		ensure
			found_or_explained: has_error implies last_beats.is_empty
			downbeats_not_more: last_downbeats.count <= last_beats.count or last_beats.is_empty
		end

	close
			-- Release the session and let go of the plug-in (the last model on this processor to let go
			-- unregisters it).
		do
			if attached session as al_session and then al_session.is_loaded then
				al_session.unload
			end
			session := Void
			let_go_of_gpu (Gpu_provider)
		ensure
			closed: not is_open
			let_go: not holds_gpu
		end

feature -- Constants

	Sample_rate: INTEGER = 22_050
			-- The rate the model was trained at.

	Fft_size: INTEGER = 1024
			-- The STFT's length.

	Hop: INTEGER = 441
			-- Samples from one frame to the next (50 frames a second).

	Mel_bands: INTEGER = 128
			-- Bands a frame.

	Window_frames: INTEGER = 1500
			-- Frames the model takes at a time (29.8 seconds).

	Border_frames: INTEGER = 6
			-- Frames at each edge of a window whose answers are not kept.

	Stride: INTEGER = 1488
			-- From one window's start to the next's.

	Row_bytes: INTEGER = 512
			-- Bytes of one frame of features (128 REAL_32).

	Gpu_provider: STRING_8 = "NvTensorRTRTXExecutionProvider"
			-- NVIDIA's TensorRT for RTX execution provider.

	Gpu_library: STRING_8
			-- The plug-in's provider library in its folder.
		once
			Result := {DRUMS_GPU_PLUGIN}.Provider_file
		end

feature {NONE} -- Implementation

	session: detachable ONNX_SESSION
			-- The model's session.

	stft: DSP_STFT
			-- The front end's transform.

	mel: DSP_FILTERBANK
			-- The front end's bands.

	new_session (a_model_name: STRING_8): ONNX_SESSION
			-- A session for the model, not yet loaded, its window pinned to 1500 frames.
		do
			create Result.make (create {ONNX_MODEL}.make (a_model_name), onnx.environment)
			Result.set_free_dimension ("windows", 1)
			Result.set_free_dimension ("frames", Window_frames)
		end

	text_of (a_text: detachable READABLE_STRING_GENERAL): STRING_32
			-- `a_text', or a placeholder when there is none.
		do
			if attached a_text as al_text and then not al_text.is_empty then
				Result := al_text.to_string_32
			else
				Result := {STRING_32} "no reason given"
			end
		end

	c_channel_mean (a_left, a_right: POINTER; a_frames: INTEGER; a_target: POINTER)
			-- The mean of the two channels, sample by sample, into `a_target'.
		external
			"C inline"
		alias
			"[
				{
					const float *l_left = (const float *) $a_left;
					const float *l_right = (const float *) $a_right;
					float *l_target = (float *) $a_target;
					EIF_INTEGER i;
					for (i = 0; i < $a_frames; i++) {
						l_target [i] = (float) (((double) l_left [i] + (double) l_right [i]) * 0.5);
					}
				}
			]"
		end

invariant
	errors_attached: last_error /= Void and gpu_error /= Void
	stride_consistent: Stride = Window_frames - 2 * Border_frames
	row_consistent: Row_bytes = Mel_bands * 4

end
