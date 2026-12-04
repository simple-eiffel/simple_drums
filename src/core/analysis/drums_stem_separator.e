note
	description: "[
		The drums out of a song (step 3b): the HT-Demucs drums model (DRUM_MODELS.Separator) through
		simple_onnx, on the graphics card when NVIDIA's TensorRT for RTX plug-in is given and loads (spike
		S6), on the processor otherwise. `extract_drums' cuts the song into segments of 7.8 seconds with a
		quarter overlap, runs each, and joins them with a trapezoid window and weight division, exactly as
		infer.py does (spike S2: the same stem to 50 decibels or better on 23 songs).

		On the card the session is strict (no node falls back to the processor), so a session that loads
		runs wholly on the card; one that does not load leaves the reason in `gpu_error' and the processor
		is used. The engine build on the card takes many seconds the first time; a runtime cache folder
		makes later loads quicker.
	]"
	author: "Larry Rix"

class
	DRUMS_STEM_SEPARATOR

inherit
	DRUMS_STEM_KERNELS

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to `open'.
		do
			create onnx.make
			create last_error.make_empty
			create gpu_error.make_empty
		ensure
			closed: not is_open
		end

feature -- Access

	last_error: STRING_32
			-- Why the last `open' or `extract_drums' failed; empty when it worked.

	gpu_error: STRING_32
			-- Why the last `open' did not use the graphics card; empty when it did or was not asked to.

	last_stem: detachable DRUMS_STEREO_AUDIO
			-- The drums of the song the last `extract_drums' was given.

	load_seconds: REAL_64
			-- How long the last `open' took (the engine build on the card included).

	last_seconds: REAL_64
			-- How long the last `extract_drums' took.

	last_segments: INTEGER
			-- Segments the last `extract_drums' ran.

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
			-- Did the last `open' or `extract_drums' fail?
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
				last_error := {STRING_32} "The drum separation model is not at " + a_model.name
			elseif not onnx.environment.is_ready then
				last_error := {STRING_32} "ONNX Runtime is not ready: an older onnxruntime library was loaded"
			else
				if attached a_plugin as al_plugin then
					if not {PLATFORM}.is_windows then
						gpu_error := {STRING_32} "the graphics card plug-in is used on Windows only so far"
					elseif not (create {RAW_FILE}.make_with_path (al_plugin.extended (Gpu_library))).exists then
						gpu_error := {STRING_32} "the plug-in is not in " + al_plugin.name
					else
						if not onnx.environment.is_registered (Gpu_provider) then
							onnx.environment.register_provider_library (Gpu_provider, al_plugin.extended (Gpu_library).name)
						end
						if not onnx.environment.is_registered (Gpu_provider) then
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
							last_error := {STRING_32} "The drum separation model could not be loaded: " + text_of (al_session.last_error)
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

	extract_drums (a_song: DRUMS_STEREO_AUDIO; a_progress: detachable PROCEDURE [INTEGER, INTEGER])
			-- Put the drums of `a_song' (at Sample_rate) in `last_stem', telling `a_progress' the segments
			-- done and the segments in all after each one.
		require
			open: is_open
			rate: a_song.sample_rate = Sample_rate
			not_empty: a_song.frames > 0
		local
			l_clock: DRUMS_KERNELS
			l_started: REAL_64
			l_stem: DRUMS_STEREO_AUDIO
			l_window, l_weight, l_segment: MANAGED_POINTER
			l_output: detachable MANAGED_POINTER
			l_input: ONNX_TENSOR
			l_result: ONNX_RESULT
			l_total, l_start, l_count: INTEGER_64
			l_segments, i: INTEGER
		do
			create l_clock
			l_started := l_clock.now_seconds
			last_error.wipe_out
			last_stem := Void
			l_total := a_song.frames
			l_segments := ((l_total + Stride - 1) // Stride).to_integer_32.max (1)
			create l_stem.make (a_song.frames, Sample_rate)
			create l_window.make (Segment_frames * 4)
			create l_weight.make (a_song.frames * 4)
			l_weight.item.memory_set (0, l_weight.count)
			create l_segment.make (Segment_frames * 2 * 4)
			stem_window (l_window.item, Segment_frames, Overlap_frames)
			create l_input.make_float32 (onnx.create_shape (<<1, 2, Segment_frames>>))
			if attached session as al_session then
				from i := 0 until i >= l_segments or has_error loop
					l_start := i.to_integer_64 * Stride
					l_count := (l_total - l_start).min (Segment_frames)
					stem_cut (l_segment.item, a_song.samples.item, l_total, l_start, l_count, Segment_frames)
					l_input.set_data_from_pointer (l_segment.item)
					l_result := al_session.execute (l_input)
					if l_result.is_success and then attached l_result.output_tensor as al_out then
						if al_out.element_count < 2 * Segment_frames then
							last_error := {STRING_32} "The drum separation model gave " + al_out.element_count.out + {STRING_32} " values for a segment"
						else
							if l_output = Void or else l_output.count < al_out.element_count * 4 then
								create l_output.make (al_out.element_count * 4)
							end
							al_out.copy_data_to (l_output.item)
								-- The drums are the first of the four stems: values 0 to 2 * Segment_frames - 1.
							stem_add (l_stem.samples.item, l_weight.item, l_total, l_start, l_count, l_output.item, Segment_frames, l_window.item)
							if attached a_progress as al_progress then
								al_progress (i + 1, l_segments)
							end
						end
					else
						last_error := {STRING_32} "The drum separation model failed on segment " + (i + 1).out + {STRING_32} ": " + l_result.error_message.to_string_32
					end
					i := i + 1
				end
			end
			if not has_error then
				stem_divide (l_stem.samples.item, l_weight.item, l_total)
				last_stem := l_stem
			end
			last_segments := i
			last_seconds := l_clock.now_seconds - l_started
		ensure
			stem_or_explained: attached last_stem xor has_error
			same_length: attached last_stem as al_stem implies al_stem.frames = a_song.frames
		end

	close
			-- Release the session, and unregister the plug-in (ONNX Runtime allows one registration of a name
			-- in a process, so a later `open' registers it again).
		do
			if attached session as al_session and then al_session.is_loaded then
				al_session.unload
			end
			session := Void
			if onnx.environment.is_ready and then onnx.environment.is_registered (Gpu_provider) then
				onnx.environment.unregister_provider_library (Gpu_provider)
			end
		ensure
			closed: not is_open
		end

feature -- Constants

	Sample_rate: INTEGER = 44_100
			-- The rate the model was trained at.

	Segment_frames: INTEGER = 343_980
			-- Frames a segment (7.8 seconds).

	Overlap_frames: INTEGER = 85_995
			-- A quarter of a segment, shared with the next.

	Stride: INTEGER = 257_985
			-- From one segment's start to the next's.

	Gpu_provider: STRING_8 = "NvTensorRTRTXExecutionProvider"
			-- NVIDIA's TensorRT for RTX execution provider.

	Gpu_library: STRING_8
			-- The plug-in's provider library in its folder.
		once
			Result := {DRUMS_GPU_PLUGIN}.Provider_file
		end

feature {NONE} -- Implementation

	onnx: SIMPLE_ONNX
			-- The runtime.

	session: detachable ONNX_SESSION
			-- The model's session.

	new_session (a_model_name: STRING_8): ONNX_SESSION
			-- A session for the model, not yet loaded.
		do
			create Result.make (create {ONNX_MODEL}.make (a_model_name), onnx.environment)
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

invariant
	errors_attached: last_error /= Void and gpu_error /= Void
	stride_consistent: Stride = Segment_frames - Overlap_frames

end
