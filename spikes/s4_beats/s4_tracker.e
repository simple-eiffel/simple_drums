note
	description: "[
		Beat This! on the GPU. One session is built once (NvTensorRTRTXExecutionProvider,
		processor fallback disabled, `windows' pinned to 1 and `frames' to 1500). `frame_logits'
		copies the official split_piece and aggregate_prediction (chunk 1500, border 6, keep_first,
		the last chunk shifted to end at the end of the piece). A chunk shorter than 1500 frames
		is padded with zero frames (log1p of silence is exactly 0) because the engine takes 1500.
	]"

class
	S4_TRACKER

create
	make

feature {NONE} -- Initialization

	make
		do
			create slots.make (8 * 8)
			create error_buffer.make (2048)
			create timings.make (8 * 8)
			slots.item.memory_set (0, slots.count)
			timings.item.memory_set (0, timings.count)
			error_buffer.item.memory_set (0, error_buffer.count)
		ensure
			closed: not is_open
		end

feature -- Access

	chunk_frames: INTEGER = 1500

	border_frames: INTEGER = 6

	is_open: BOOLEAN
			-- Is a session built?

	last_error: STRING_8
			-- Text of the last failure.
		do
			Result := (create {C_STRING}.make_by_pointer (error_buffer.item)).string
		end

	load_seconds: REAL_64
			-- Provider registration plus session build (the engine build on first load).
		do
			Result := timings.read_real_64 (32)
		end

	last_seconds: REAL_64
			-- Whole `frame_logits'.
		do
			Result := timings.read_real_64 (0)
		end

	last_run_seconds: REAL_64
			-- Time inside the model runs of the last `frame_logits'.
		do
			Result := timings.read_real_64 (8)
		end

	first_run_seconds: REAL_64
			-- The first model run of the last `frame_logits'.
		do
			Result := timings.read_real_64 (16)
		end

	last_windows: INTEGER
			-- Windows run by the last `frame_logits'.
		do
			Result := timings.read_real_64 (24).truncated_to_integer
		end

feature -- Operations

	open (a_plugin_dir, a_model, a_cache_dir: STRING_8)
			-- Register the plug-in and build the GPU session. `a_cache_dir' empty means no runtime cache.
		require
			closed: not is_open
			plugin_given: not a_plugin_dir.is_empty
			model_given: not a_model.is_empty
		local
			l_plugin, l_model, l_cache: C_STRING
			l_code: INTEGER
		do
			create l_plugin.make (a_plugin_dir)
			create l_model.make (a_model)
			create l_cache.make (a_cache_dir)
			l_code := c_open (slots.item, l_plugin.item, l_model.item, l_cache.item, error_buffer.item, timings.item)
			is_open := (l_code = 0)
		end

	frame_logits (a_mel: MANAGED_POINTER; a_frames: INTEGER; a_beat, a_down: MANAGED_POINTER)
			-- Fill `a_beat' and `a_down' with `a_frames' logits each.
		require
			open: is_open
			frames_positive: a_frames > 0
			mel_fits: a_mel.count >= a_frames * 128 * 4
			beat_fits: a_beat.count >= a_frames * 4
			down_fits: a_down.count >= a_frames * 4
		local
			l_code: INTEGER
		do
			l_code := c_frame_logits (slots.item, a_mel.item, a_frames, a_beat.item, a_down.item, error_buffer.item, timings.item)
			if l_code /= 0 then
				is_open := False
			end
		end

	close
			-- Release the session and unregister the plug-in.
		do
			c_close (slots.item)
			is_open := False
		ensure
			closed: not is_open
		end

feature {NONE} -- Implementation

	slots: MANAGED_POINTER
			-- 0 environment, 1 session, 2 memory info, 3 GPU device.

	error_buffer: MANAGED_POINTER

	timings: MANAGED_POINTER
			-- Doubles: 0 total, 1 runs, 2 first run, 3 windows, 4 load.

	c_open (a_slots, a_plugin_dir, a_model, a_cache, a_err, a_tim: POINTER): INTEGER
			-- Build the strict GPU session. MARKED `blocking': the engine build takes many seconds.
		external
			"C blocking inline use %"onnx_path.h%", <stdio.h>, <string.h>"
		alias
			"[
				const OrtApiBase* base = OrtGetApiBase();
				const OrtApi* api = base->GetApi(ORT_API_VERSION);
				void** c = (void**)$a_slots;
				char* err = (char*)$a_err;
				double* tim = (double*)$a_tim;
				OrtEnv* env = NULL;
				OrtStatus* st = NULL;
				const OrtEpDevice* const* devs = NULL;
				const OrtEpDevice* gpu = NULL;
				OrtSessionOptions* so = NULL;
				OrtSession* sess = NULL;
				OrtMemoryInfo* mi = NULL;
				size_t ndev = 0, i;
				wchar_t wdir[1024];
				wchar_t wdll[1200];
				LARGE_INTEGER freq, t0, t1;
				const char* keys[1];
				const char* vals[1];
				const char* cache = (const char*)$a_cache;

				err[0] = 0;
				if (api == NULL) { snprintf(err, 2000, "GetApi(%d) returned NULL: wrong onnxruntime.dll loaded", ORT_API_VERSION); return 1; }
				QueryPerformanceFrequency(&freq);
				QueryPerformanceCounter(&t0);
				st = api->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "s4_beats", &env);
				if (st) { snprintf(err, 2000, "CreateEnv: %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); return 2; }
				MultiByteToWideChar(CP_UTF8, 0, (const char*)$a_plugin_dir, -1, wdir, 1024);
				SetDllDirectoryW(wdir);
				_snwprintf(wdll, 1200, L"%ls\\onnxruntime_providers_nv_tensorrt_rtx.dll", wdir);
				st = api->RegisterExecutionProviderLibrary(env, "NvTensorRTRTXExecutionProvider", wdll);
				if (st) { snprintf(err, 2000, "RegisterExecutionProviderLibrary: %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); api->ReleaseEnv(env); return 3; }
				st = api->GetEpDevices(env, &devs, &ndev);
				if (st) { snprintf(err, 2000, "GetEpDevices: %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); ndev = 0; }
				for (i = 0; i < ndev; i++) {
					if (gpu == NULL && strcmp(api->EpDevice_EpName(devs[i]), "NvTensorRTRTXExecutionProvider") == 0) gpu = devs[i];
				}
				if (gpu == NULL) { snprintf(err, 2000, "no NvTensorRTRTXExecutionProvider device"); api->UnregisterExecutionProviderLibrary(env, "NvTensorRTRTXExecutionProvider"); api->ReleaseEnv(env); return 4; }
				api->CreateSessionOptions(&so);
				api->SetSessionGraphOptimizationLevel(so, ORT_ENABLE_ALL);
				api->AddFreeDimensionOverrideByName(so, "windows", 1);
				api->AddFreeDimensionOverrideByName(so, "frames", 1500);
				api->AddSessionConfigEntry(so, "session.disable_cpu_ep_fallback", "1");
				if (cache[0] != 0) {
					CreateDirectoryA(cache, NULL);
					keys[0] = "nv_runtime_cache_path";
					vals[0] = cache;
					st = api->SessionOptionsAppendExecutionProvider_V2(so, env, &gpu, 1, keys, vals, 1);
				} else {
					st = api->SessionOptionsAppendExecutionProvider_V2(so, env, &gpu, 1, NULL, NULL, 0);
				}
				if (st) { snprintf(err, 2000, "append provider: %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); api->ReleaseSessionOptions(so); api->ReleaseEnv(env); return 5; }
				st = onnx_create_session(api, env, (const char*)$a_model, so, &sess);
				api->ReleaseSessionOptions(so);
				if (st) { snprintf(err, 2000, "GPU session (processor fallback disabled): %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); api->UnregisterExecutionProviderLibrary(env, "NvTensorRTRTXExecutionProvider"); api->ReleaseEnv(env); return 6; }
				api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &mi);
				QueryPerformanceCounter(&t1);
				tim[4] = (double)(t1.QuadPart - t0.QuadPart) / (double)freq.QuadPart;
				c[0] = env; c[1] = sess; c[2] = mi; c[3] = (void*)gpu;
				return 0;
			]"
		end

	c_frame_logits (a_slots, a_mel: POINTER; a_frames: INTEGER; a_beat, a_down, a_err, a_tim: POINTER): INTEGER
			-- Split, run and aggregate as the official split_piece and aggregate_prediction do. MARKED `blocking'.
		external
			"C blocking inline use %"onnx_path.h%", <stdio.h>, <string.h>, <stdlib.h>"
		alias
			"[
				const OrtApi* api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
				void** c = (void**)$a_slots;
				OrtSession* sess = (OrtSession*)c[1];
				OrtMemoryInfo* mi = (OrtMemoryInfo*)c[2];
				char* err = (char*)$a_err;
				double* tim = (double*)$a_tim;
				const float* mel = (const float*)$a_mel;
				float* pbeat = (float*)$a_beat;
				float* pdown = (float*)$a_down;
				const long F = (long)$a_frames;
				const long CH = 1500, BO = 6, STRIDE = 1500 - 2 * 6;
				long n_starts = (F + STRIDE - 1) / STRIDE, i, j, start;
				unsigned char* done = (unsigned char*)calloc((size_t)F, 1);
				float* chunk = (float*)malloc((size_t)CH * 128 * sizeof(float));
				int64_t dims[3];
				const char* in_names[1];
				const char* out_names[2];
				LARGE_INTEGER freq, tr0, tr1, tall0, tall1;
				double run_sum = 0.0, first = 0.0;
				int rc = 0;

				dims[0] = 1; dims[1] = CH; dims[2] = 128;
				in_names[0] = "spect"; out_names[0] = "beat"; out_names[1] = "downbeat";
				err[0] = 0;
				if (done == NULL || chunk == NULL) { snprintf(err, 2000, "out of memory"); free(done); free(chunk); return 1; }
				QueryPerformanceFrequency(&freq);
				QueryPerformanceCounter(&tall0);
				for (j = 0; j < F; j++) { pbeat[j] = -1000.0f; pdown[j] = -1000.0f; }
				for (i = 0; i < n_starts && rc == 0; i++) {
					long lp, rp, s0, s1, slice, clen, take;
					OrtValue* val = NULL;
					OrtValue* res[2] = { NULL, NULL };
					OrtStatus* st;
					const float* ob = NULL;
					const float* od = NULL;
					start = -BO + i * STRIDE;
					if (i == n_starts - 1 && F > STRIDE) start = F - (CH - BO);
					lp = start < 0 ? -start : 0;
					s0 = start > 0 ? start : 0;
					s1 = (start + CH < F) ? start + CH : F;
					slice = s1 > s0 ? s1 - s0 : 0;
					rp = start + CH - F;
					if (rp > BO) rp = BO;
					if (rp < 0) rp = 0;
					clen = lp + slice + rp;
					memset(chunk, 0, (size_t)CH * 128 * sizeof(float));
					memcpy(chunk + lp * 128, mel + s0 * 128, (size_t)slice * 128 * sizeof(float));
					st = api->CreateTensorWithDataAsOrtValue(mi, chunk, (size_t)CH * 128 * sizeof(float), dims, 3, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &val);
					if (st) { snprintf(err, 2000, "input tensor: %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); rc = 2; break; }
					QueryPerformanceCounter(&tr0);
					st = api->Run(sess, NULL, in_names, (const OrtValue* const*)&val, 1, out_names, 2, res);
					QueryPerformanceCounter(&tr1);
					api->ReleaseValue(val);
					if (st) { snprintf(err, 2000, "run %ld: %s", i, api->GetErrorMessage(st)); api->ReleaseStatus(st); rc = 3; break; }
					run_sum += (double)(tr1.QuadPart - tr0.QuadPart) / (double)freq.QuadPart;
					if (i == 0) first = (double)(tr1.QuadPart - tr0.QuadPart) / (double)freq.QuadPart;
					api->GetTensorMutableData(res[0], (void**)&ob);
					api->GetTensorMutableData(res[1], (void**)&od);
					take = clen - 2 * BO;
					for (j = 0; j < take; j++) {
						long p = start + BO + j;
						if (p >= 0 && p < F && !done[p]) { pbeat[p] = ob[BO + j]; pdown[p] = od[BO + j]; done[p] = 1; }
					}
					api->ReleaseValue(res[0]);
					api->ReleaseValue(res[1]);
				}
				QueryPerformanceCounter(&tall1);
				tim[0] = (double)(tall1.QuadPart - tall0.QuadPart) / (double)freq.QuadPart;
				tim[1] = run_sum; tim[2] = first; tim[3] = (double)n_starts;
				free(done); free(chunk);
				return rc;
			]"
		end

	c_close (a_slots: POINTER)
			-- Release the session, memory info and environment.
		external
			"C blocking inline use %"onnx_path.h%""
		alias
			"[
				const OrtApi* api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
				void** c = (void**)$a_slots;
				if (c[1]) api->ReleaseSession((OrtSession*)c[1]);
				if (c[2]) api->ReleaseMemoryInfo((OrtMemoryInfo*)c[2]);
				if (c[0]) {
					api->UnregisterExecutionProviderLibrary((OrtEnv*)c[0], "NvTensorRTRTXExecutionProvider");
					api->ReleaseEnv((OrtEnv*)c[0]);
				}
				c[0] = NULL; c[1] = NULL; c[2] = NULL; c[3] = NULL;
			]"
		end

invariant
	slots_present: slots.count >= 64

end
