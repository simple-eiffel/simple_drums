note
	description: "[
		Planar 32-bit float stereo audio at 44,100 Hz, held in C memory (channel 0
		first, then channel 1): the layout the separation model takes. Filled
		from a file through AUDIO_DECODER; written out through AUDIO_BUFFER.
	]"

class
	S2_PCM

create
	make,
	make_from_file

feature {NONE} -- Initialization

	make (a_frames: INTEGER)
			-- Silence of `a_frames' frames.
		require
			non_negative: a_frames >= 0
		do
			frames := a_frames
			create data.make ((2 * a_frames * 4).max (4))
			create last_error.make_empty
			is_loaded := True
		ensure
			frames_set: frames = a_frames
			loaded: is_loaded
		end

	make_from_file (a_path: READABLE_STRING_GENERAL)
			-- Decode `a_path' to 44,100 Hz stereo float. Mono is copied to both channels.
		require
			path_given: not a_path.is_empty
		local
			l_decoder: AUDIO_DECODER
			l_chunks: ARRAYED_LIST [AUDIO_BUFFER]
			l_chunk: detachable AUDIO_BUFFER
			l_total, l_done: INTEGER
			l_more: BOOLEAN
		do
			create last_error.make_empty
			create l_decoder.make
			create l_chunks.make (64)
			if not l_decoder.open (a_path) then
				last_error := "cannot open"
			elseif l_decoder.sample_rate /= 44100 or l_decoder.channels < 1 or l_decoder.channels > 2 then
				last_error := "need 44100 Hz mono or stereo, got " + l_decoder.sample_rate.out + " Hz, " + l_decoder.channels.out + " channels"
			else
				from
					l_more := True
				until
					not l_more
				loop
					l_chunk := l_decoder.read_chunk (65536)
					if attached l_chunk as al_chunk then
						l_chunks.extend (al_chunk)
						l_total := l_total + al_chunk.frame_count
					else
						l_more := False
					end
				end
				if l_decoder.last_error.is_empty then
					is_loaded := True
				else
					last_error := "decoding failed"
				end
			end
			frames := l_total
			create data.make ((2 * l_total * 4).max (4))
			if is_loaded then
				across
					l_chunks as ic
				loop
					c_put_pcm16 (data.item, l_total, l_done, ic.data.item, ic.frame_count, ic.channels)
					l_done := l_done + ic.frame_count
				end
			end
			l_decoder.close
		ensure
			frames_known: frames >= 0
		end

feature -- Access

	frames: INTEGER
			-- Samples per channel.

	data: MANAGED_POINTER
			-- 2 * `frames' floats: channel 0, then channel 1.

	is_loaded: BOOLEAN
			-- Did the file decode?

	last_error: STRING_8
			-- Why `is_loaded' is False.

	clipped_samples: INTEGER
			-- Samples outside -1 to 1 that the last `to_audio_buffer' clamped.

	peak: REAL_64
			-- Largest absolute sample.
		do
			Result := c_peak (data.item, 2 * frames)
		ensure
			non_negative: Result >= 0.0
		end

feature -- Conversion

	to_audio_buffer: AUDIO_BUFFER
			-- 32-bit integer PCM copy (AUDIO_BUFFER holds integers only), clamped to -1 to 1.
		require
			not_empty: frames > 0
		do
			create Result.make (frames, 2, 32)
			Result.set_sample_rate (44100)
			clipped_samples := c_to_int32 (Result.data.item, data.item, frames)
		ensure
			same_length: Result.frame_count = frames
		end

feature {NONE} -- C

	c_put_pcm16 (a_dst: POINTER; a_total, a_at: INTEGER; a_src: POINTER; a_frames, a_channels: INTEGER)
			-- Convert interleaved 16-bit samples to planar floats (divide by 32768, as soundfile does).
		external
			"C inline"
		alias
			"[
				float* dst = (float*)$a_dst;
				const short* src = (const short*)$a_src;
				int i, total = (int)$a_total, at = (int)$a_at, n = (int)$a_frames, ch = (int)$a_channels;
				for (i = 0; i < n; i++) {
					float l = (float)src[i * ch] / 32768.0f;
					float r = ch > 1 ? (float)src[i * ch + 1] / 32768.0f : l;
					dst[at + i] = l;
					dst[total + at + i] = r;
				}
			]"
		end

	c_peak (a_data: POINTER; a_count: INTEGER): REAL_64
			-- Largest absolute value among `a_count' floats.
		external
			"C inline use <math.h>"
		alias
			"[
				const float* p = (const float*)$a_data;
				double m = 0.0;
				int i, n = (int)$a_count;
				for (i = 0; i < n; i++) { double v = fabs((double)p[i]); if (v > m) m = v; }
				return m;
			]"
		end

	c_to_int32 (a_dst, a_src: POINTER; a_frames: INTEGER): INTEGER
			-- Planar floats to interleaved clamped 32-bit integers; count of clamped samples.
		external
			"C inline"
		alias
			"[
				int* dst = (int*)$a_dst;
				const float* src = (const float*)$a_src;
				int i, c, clipped = 0, n = (int)$a_frames;
				for (i = 0; i < n; i++) {
					for (c = 0; c < 2; c++) {
						double v = (double)src[c * n + i];
						if (v > 1.0) { v = 1.0; clipped++; } else if (v < -1.0) { v = -1.0; clipped++; }
						dst[i * 2 + c] = (int)(v * 2147483647.0);
					}
				}
				return clipped;
			]"
		end

invariant
	data_sized: data.count >= 2 * frames * 4

end
