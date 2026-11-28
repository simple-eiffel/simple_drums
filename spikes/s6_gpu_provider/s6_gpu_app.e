note
	description: "[
		Spike S6 (simple_drums PLAN.md, 2026-11-27): does NVIDIA's TensorRT for RTX
		plug-in execution provider (TensorRT-RTX-EP-ABI v0.5.0, cu13) load under the
		fleet's onnxruntime 1.32.0, run Beat This! and HT-Demucs drums on the RTX 5070 Ti
		with processor fallback disabled, match the processor's output, and run faster?

		Fails if: the plug-in does not register, no NvTensorRTRTXExecutionProvider device
		appears, a session cannot be built without processor fallback, the largest output
		difference exceeds 1 percent of the processor output's peak, or the GPU's steady
		run is not faster than the processor's.

		Usage: s6_gpu <plugin_dir> <models_dir>
	]"

class
	S6_GPU_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
			-- Run both cases.
		local
			l_plugin, l_models: STRING_8
			l_code: INTEGER
		do
			if argument_count /= 2 then
				print ("usage: s6_gpu <plugin_dir> <models_dir>%N")
			else
				l_plugin := argument (1).to_string_8
				l_models := argument (2).to_string_8
				l_code := run_case (l_plugin, l_models + "\beat_this.onnx", "spect", "beat",
					{ARRAY [INTEGER_64]} <<1, 1500, 128>>, 2.0, 1)
				io.put_string ("S6 beat_this exit code: " + l_code.out + "%N")
				l_code := run_case (l_plugin, l_models + "\htdemucs_ft_drums.onnx", "mix", "stems",
					{ARRAY [INTEGER_64]} <<1, 2, 343980>>, 0.0, 8)
				io.put_string ("S6 htdemucs exit code: " + l_code.out + "%N")
			end
		end

feature -- Spike

	run_case (a_plugin_dir, a_model, a_input, a_output: STRING_8; a_dims: ARRAY [INTEGER_64]; a_offset: REAL_64; a_blocks: INTEGER): INTEGER
			-- Run `a_model' on the processor and on the GPU; 0 when the GPU matches and is faster.
		require
			plugin_dir_given: not a_plugin_dir.is_empty
			model_given: not a_model.is_empty
			dims_given: a_dims.count >= 1
			dims_positive: across a_dims as d all d > 0 end
			blocks_positive: a_blocks >= 1
		local
			l_plugin, l_model, l_in, l_out: C_STRING
			l_dims: MANAGED_POINTER
			i: INTEGER
		do
			create l_plugin.make (a_plugin_dir)
			create l_model.make (a_model)
			create l_in.make (a_input)
			create l_out.make (a_output)
			create l_dims.make (a_dims.count * 8)
			from
				i := a_dims.lower
			until
				i > a_dims.upper
			loop
				l_dims.put_integer_64 (a_dims [i], (i - a_dims.lower) * 8)
				i := i + 1
			end
			io.put_string ("%N=== S6 case: " + a_model + "%N")
			Result := c_run_case (l_plugin.item, l_model.item, l_in.item, l_out.item, l_dims.item, a_dims.count, a_offset, a_blocks)
		end

feature {NONE} -- C

	c_run_case (a_plugin_dir, a_model, a_input, a_output, a_dims: POINTER; a_rank: INTEGER; a_offset: REAL_64; a_blocks: INTEGER): INTEGER
			-- Processor pass, then GPU pass; print timings and parity. MARKED `blocking':
			-- model loads and runs take seconds. Every argument is C memory.
		external
			"C blocking inline use %"onnx_path.h%", <stdio.h>, <math.h>, <string.h>"
		alias
			"[
				const OrtApiBase* base = OrtGetApiBase();
				const OrtApi* api = base->GetApi(ORT_API_VERSION);
				OrtEnv* env = NULL;
				OrtStatus* st = NULL;
				const OrtEpDevice* const* devs = NULL;
				size_t ndev = 0, i = 0, n = 1, count[2] = {0, 0};
				const OrtEpDevice* gpu = NULL;
				wchar_t wdir[1024];
				wchar_t wdll[1200];
				int64_t* dims = (int64_t*)$a_dims;
				int rank = (int)$a_rank;
				float* in = NULL;
				float* res[2] = {NULL, NULL};
				unsigned int seed = 12345u;
				OrtMemoryInfo* mi = NULL;
				OrtValue* val = NULL;
				LARGE_INTEGER freq, t0, t1;
				double load_s[2] = {0, 0}, first_s[2] = {0, 0}, steady_s[2] = {0, 0};
				int pass, run, rc = 0, strict = 1;
				const char* in_names[1];
				const char* out_names[1];

				if (api == NULL) { printf("S6: GetApi(%d) returned NULL: wrong onnxruntime.dll loaded\n", ORT_API_VERSION); fflush(stdout); return 1; }
				printf("S6: onnxruntime %s, API %d\n", base->GetVersionString(), ORT_API_VERSION);
				in_names[0] = (const char*)$a_input;
				out_names[0] = (const char*)$a_output;
				QueryPerformanceFrequency(&freq);

				st = api->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "s6_gpu", &env);
				if (st) { printf("S6: CreateEnv failed: %s\n", api->GetErrorMessage(st)); api->ReleaseStatus(st); fflush(stdout); return 2; }

				MultiByteToWideChar(CP_UTF8, 0, (const char*)$a_plugin_dir, -1, wdir, 1024);
				SetDllDirectoryW(wdir);
				_snwprintf(wdll, 1200, L"%ls\\onnxruntime_providers_nv_tensorrt_rtx.dll", wdir);
				st = api->RegisterExecutionProviderLibrary(env, "NvTensorRTRTXExecutionProvider", wdll);
				if (st) { printf("S6: RegisterExecutionProviderLibrary failed: %s\n", api->GetErrorMessage(st)); api->ReleaseStatus(st); api->ReleaseEnv(env); fflush(stdout); return 3; }
				printf("S6: plug-in registered\n");

				st = api->GetEpDevices(env, &devs, &ndev);
				if (st) { printf("S6: GetEpDevices failed: %s\n", api->GetErrorMessage(st)); api->ReleaseStatus(st); ndev = 0; }
				for (i = 0; i < ndev; i++) {
					const OrtHardwareDevice* hw = api->EpDevice_Device(devs[i]);
					const char* nm = api->EpDevice_EpName(devs[i]);
					printf("S6: device %zu: ep=%s ep_vendor=%s hw_type=%d (0 cpu, 1 gpu, 2 npu) hw_vendor=%s\n",
						i, nm, api->EpDevice_EpVendor(devs[i]), (int)api->HardwareDevice_Type(hw), api->HardwareDevice_Vendor(hw));
					if (gpu == NULL && strcmp(nm, "NvTensorRTRTXExecutionProvider") == 0) gpu = devs[i];
				}
				if (gpu == NULL) { printf("S6: no NvTensorRTRTXExecutionProvider device\n"); api->UnregisterExecutionProviderLibrary(env, "NvTensorRTRTXExecutionProvider"); api->ReleaseEnv(env); fflush(stdout); return 4; }

				for (i = 0; i < (size_t)rank; i++) n *= (size_t)dims[i];
				in = (float*)malloc(n * sizeof(float));
				for (i = 0; i < n; i++) {
					float noise;
					seed = seed * 1664525u + 1013904223u;
					noise = (float)((seed >> 8) & 0xFFFF) / 65535.0f - 0.5f;
					in[i] = (float)(0.5 * sin((double)i * 0.001)) + 0.2f * noise + (float)$a_offset;
				}
				api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &mi);
				st = api->CreateTensorWithDataAsOrtValue(mi, in, n * sizeof(float), dims, (size_t)rank, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &val);
				if (st) { printf("S6: input tensor failed: %s\n", api->GetErrorMessage(st)); api->ReleaseStatus(st); rc = 5; goto done; }
				printf("S6: input %zu floats\n", n);

				for (pass = 0; pass < 2; pass++) {
					OrtSessionOptions* so = NULL;
					OrtSession* sess = NULL;
					api->CreateSessionOptions(&so);
					api->SetSessionGraphOptimizationLevel(so, ORT_ENABLE_ALL);
					api->AddFreeDimensionOverrideByName(so, "windows", 1);
					api->AddFreeDimensionOverrideByName(so, "frames", 1500);
					if (pass == 1) {
						if (strict) api->AddSessionConfigEntry(so, "session.disable_cpu_ep_fallback", "1");
						st = api->SessionOptionsAppendExecutionProvider_V2(so, env, &gpu, 1, NULL, NULL, 0);
						if (st) { printf("S6: append GPU provider failed: %s\n", api->GetErrorMessage(st)); api->ReleaseStatus(st); api->ReleaseSessionOptions(so); rc = 6; goto done; }
					}
					QueryPerformanceCounter(&t0);
					st = onnx_create_session(api, env, (const char*)$a_model, so, &sess);
					QueryPerformanceCounter(&t1);
					api->ReleaseSessionOptions(so);
					if (st) {
						printf("S6: %s session failed%s: %s\n", pass ? "GPU" : "processor", (pass && strict) ? " (processor fallback disabled)" : "", api->GetErrorMessage(st));
						api->ReleaseStatus(st);
						if (pass == 1 && strict) { strict = 0; pass = 0; printf("S6: retrying GPU with processor fallback allowed\n"); continue; }
						rc = 7; goto done;
					}
					load_s[pass] = (double)(t1.QuadPart - t0.QuadPart) / (double)freq.QuadPart;
					for (run = 0; run < 4; run++) {
						OrtValue* out = NULL;
						QueryPerformanceCounter(&t0);
						st = api->Run(sess, NULL, in_names, (const OrtValue* const*)&val, 1, out_names, 1, &out);
						QueryPerformanceCounter(&t1);
						if (st) { printf("S6: %s run failed: %s\n", pass ? "GPU" : "processor", api->GetErrorMessage(st)); api->ReleaseStatus(st); api->ReleaseSession(sess); rc = 8; goto done; }
						if (run == 0) first_s[pass] = (double)(t1.QuadPart - t0.QuadPart) / (double)freq.QuadPart;
						else steady_s[pass] += (double)(t1.QuadPart - t0.QuadPart) / (double)freq.QuadPart / 3.0;
						if (run == 3) {
							OrtTensorTypeAndShapeInfo* info = NULL;
							float* data = NULL;
							api->GetTensorTypeAndShape(out, &info);
							api->GetTensorShapeElementCount(info, &count[pass]);
							api->ReleaseTensorTypeAndShapeInfo(info);
							api->GetTensorMutableData(out, (void**)&data);
							res[pass] = (float*)malloc(count[pass] * sizeof(float));
							memcpy(res[pass], data, count[pass] * sizeof(float));
						}
						api->ReleaseValue(out);
					}
					api->ReleaseSession(sess);
					printf("S6: %-9s load %.2f s, first run %.3f s, steady run %.3f s (mean of 3)%s\n",
						pass ? "GPU" : "processor", load_s[pass], first_s[pass], steady_s[pass],
						(pass && !strict) ? " [processor fallback ALLOWED]" : (pass ? " [processor fallback disabled]" : ""));
				}

				if (count[0] != count[1] || count[0] == 0) { printf("S6: output sizes differ: %zu vs %zu\n", count[0], count[1]); rc = 9; }
				else {
					double maxdiff = 0, peak = 0, rel;
					for (i = 0; i < count[0]; i++) {
						double d = fabs((double)res[0][i] - (double)res[1][i]);
						double p = fabs((double)res[0][i]);
						if (d > maxdiff) maxdiff = d;
						if (p > peak) peak = p;
					}
					rel = peak > 0 ? maxdiff / peak : maxdiff;
					printf("S6: output %zu floats; max |processor - GPU| = %.6g; processor peak = %.6g; relative = %.4f%%\n", count[0], maxdiff, peak, rel * 100.0);
					{
						size_t blk = count[0] / (size_t)$a_blocks, b, j;
						for (b = 0; b < (size_t)$a_blocks; b++) {
							double md = 0, pc = 0, pg = 0, sd = 0, sc = 0;
							for (j = b * blk; j < (b + 1) * blk; j++) {
								double d = fabs((double)res[0][j] - (double)res[1][j]);
								if (d > md) md = d;
								if (fabs(res[0][j]) > pc) pc = fabs(res[0][j]);
								if (fabs(res[1][j]) > pg) pg = fabs(res[1][j]);
								sd += d; sc += fabs(res[0][j]);
							}
							printf("S6:   block %zu: max diff %.6g, processor peak %.6g, GPU peak %.6g, mean diff %.6g, processor mean %.6g\n",
								b, md, pc, pg, sd / (double)blk, sc / (double)blk);
						}
					}
					printf("S6: speed-up (steady) = %.1fx\n", steady_s[1] > 0 ? steady_s[0] / steady_s[1] : 0.0);
					if (rel > 0.01) { printf("S6: PARITY FAIL (over 1 percent)\n"); rc = 10; }
					else if (steady_s[1] >= steady_s[0]) { printf("S6: SPEED FAIL (GPU not faster)\n"); rc = 11; }
					else if (!strict) { printf("S6: PASS WITH NOTE: needed processor fallback for some nodes\n"); rc = 12; }
					else printf("S6: PASS\n");
				}
			done:
				if (val) api->ReleaseValue(val);
				if (mi) api->ReleaseMemoryInfo(mi);
				free(in); free(res[0]); free(res[1]);
				api->UnregisterExecutionProviderLibrary(env, "NvTensorRTRTXExecutionProvider");
				api->ReleaseEnv(env);
				fflush(stdout);
				return rc;
			]"
		end

end
