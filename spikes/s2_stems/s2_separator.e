note
	description: "[
		HT-Demucs drums separation of a whole song on the GPU. One session is built
		once (NvTensorRTRTXExecutionProvider, processor fallback disabled); `extract_drums'
		then cuts the song into 7.8 second segments with a quarter overlap, runs each,
		and joins them with a trapezoid window and weight division. This copies
		infer.py (`extract_drums') step for step: segment 343,980 samples, stride 257,985,
		linear fade of 85,995 samples, zero-padded last segment, float32 accumulation,
		weight floored at 1e-8.
	]"

class
	S2_SEPARATOR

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

	segment_samples: INTEGER = 343980
			-- Samples per model segment (7.8 s at 44,100 Hz).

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
			-- Whole `extract_drums': first segment cut to last division.
		do
			Result := timings.read_real_64 (0)
		end

	last_run_seconds: REAL_64
			-- Time spent inside the model runs of the last `extract_drums'.
		do
			Result := timings.read_real_64 (8)
		end

	first_segment_seconds: REAL_64
			-- The first model run of the last `extract_drums'.
		do
			Result := timings.read_real_64 (16)
		end

	last_segments: INTEGER
			-- Segment count of the last `extract_drums'.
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

	extract_drums (a_in, a_out: S2_PCM)
			-- Fill `a_out' with the drums stem of `a_in'.
		require
			open: is_open
			input_loaded: a_in.is_loaded and a_in.frames > 0
			same_length: a_out.frames = a_in.frames
		local
			l_code: INTEGER
		do
			l_code := c_separate (slots.item, a_in.data.item, a_out.data.item, a_in.frames, error_buffer.item, timings.item)
			if l_code /= 0 then
				is_open := False
			end
		ensure
			sample_count_kept: a_out.frames = a_in.frames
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
			-- Doubles: 0 total, 1 runs, 2 first run, 3 segments, 4 load.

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
				st = api->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "s2_stems", &env);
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

	c_separate (a_slots, a_in, a_out: POINTER; a_frames: INTEGER; a_err, a_tim: POINTER): INTEGER
			-- Segment, run and overlap-add, as infer.py does. MARKED `blocking'.
		external
			"C blocking inline use %"onnx_path.h%", <stdio.h>, <string.h>, <math.h>"
		alias
			"[
				const OrtApi* api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
				void** c = (void**)$a_slots;
				OrtSession* sess = (OrtSession*)c[1];
				OrtMemoryInfo* mi = (OrtMemoryInfo*)c[2];
				char* err = (char*)$a_err;
				double* tim = (double*)$a_tim;
				const float* src = (const float*)$a_in;
				float* out = (float*)$a_out;
				const long N = 343980L;
				const long T = N / 4;
				const long stride = N - T;
				long total = (long)$a_frames;
				long n_chunks = (total + stride - 1) / stride, i, j, k;
				float* win = (float*)malloc((size_t)N * sizeof(float));
				float* chunk = (float*)malloc((size_t)(2 * N) * sizeof(float));
				float* weight = (float*)calloc((size_t)total, sizeof(float));
				int64_t dims[3];
				const char* in_names[1];
				const char* out_names[1];
				LARGE_INTEGER freq, t1, tr0, tr1, tall0;
				double run_sum = 0.0, first = 0.0;
				int rc = 0, ch;
				double step = 1.0 / (double)(T - 1);

				dims[0] = 1; dims[1] = 2; dims[2] = N;
				in_names[0] = "mix"; out_names[0] = "stems";
				err[0] = 0;
				if (n_chunks < 1) n_chunks = 1;
				if (win == NULL || chunk == NULL || weight == NULL) { snprintf(err, 2000, "out of memory"); free(win); free(chunk); free(weight); return 1; }
				QueryPerformanceFrequency(&freq);
				QueryPerformanceCounter(&tall0);
				for (j = 0; j < N; j++) win[j] = 1.0f;
				for (k = 0; k < T; k++) {
					float f = (k == T - 1) ? 1.0f : (float)((double)k * step);
					win[k] = f;
					win[N - 1 - k] = f;
				}
				memset(out, 0, (size_t)(2 * total) * sizeof(float));
				for (i = 0; i < n_chunks && rc == 0; i++) {
					long start = i * stride;
					long end = start + N < total ? start + N : total;
					long clen = end - start;
					OrtValue* val = NULL;
					OrtValue* res = NULL;
					OrtStatus* st;
					float* stems = NULL;
					for (ch = 0; ch < 2; ch++) {
						memcpy(chunk + ch * N, src + ch * total + start, (size_t)clen * sizeof(float));
						if (clen < N) memset(chunk + ch * N + clen, 0, (size_t)(N - clen) * sizeof(float));
					}
					st = api->CreateTensorWithDataAsOrtValue(mi, chunk, (size_t)(2 * N) * sizeof(float), dims, 3, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &val);
					if (st) { snprintf(err, 2000, "input tensor: %s", api->GetErrorMessage(st)); api->ReleaseStatus(st); rc = 2; break; }
					QueryPerformanceCounter(&tr0);
					st = api->Run(sess, NULL, in_names, (const OrtValue* const*)&val, 1, out_names, 1, &res);
					QueryPerformanceCounter(&tr1);
					api->ReleaseValue(val);
					if (st) { snprintf(err, 2000, "run %ld: %s", i, api->GetErrorMessage(st)); api->ReleaseStatus(st); rc = 3; break; }
					run_sum += (double)(tr1.QuadPart - tr0.QuadPart) / (double)freq.QuadPart;
					if (i == 0) first = (double)(tr1.QuadPart - tr0.QuadPart) / (double)freq.QuadPart;
					api->GetTensorMutableData(res, (void**)&stems);
					/* drums is the first stem: floats 0 .. 2N-1 of the (1,4,2,N) output */
					for (ch = 0; ch < 2; ch++) {
						float* o = out + ch * total + start;
						const float* s = stems + ch * N;
						for (j = 0; j < clen; j++) o[j] += s[j] * win[j];
					}
					for (j = 0; j < clen; j++) weight[start + j] += win[j];
					api->ReleaseValue(res);
				}
				if (rc == 0) {
					for (j = 0; j < total; j++) { if (weight[j] < 1e-8f) weight[j] = 1e-8f; }
					for (ch = 0; ch < 2; ch++) {
						float* o = out + ch * total;
						for (j = 0; j < total; j++) o[j] /= weight[j];
					}
				}
				QueryPerformanceCounter(&t1);
				tim[0] = (double)(t1.QuadPart - tall0.QuadPart) / (double)freq.QuadPart;
				tim[1] = run_sum; tim[2] = first; tim[3] = (double)n_chunks;
				free(win); free(chunk); free(weight);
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
