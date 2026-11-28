note
	description: "[
		A whole audio file decoded to one channel of 32-bit floats: the mean of the
		channels, each sample the 16-bit integer divided by 32768 (what torchaudio
		and soundfile give the official code). Held in C memory.
	]"

class
	S4_AUDIO_IN

create
	make_from_file

feature {NONE} -- Initialization

	make_from_file (a_path: READABLE_STRING_GENERAL)
			-- Decode `a_path'. Only 44,100 Hz mono or stereo is accepted (a spike limit: simple_audio has no resampler).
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
			samples := l_total
			create data.make ((l_total * 4).max (4))
			if is_loaded then
				across
					l_chunks as ic
				loop
					c_put_mono (data.item, l_done, ic.data.item, ic.frame_count, ic.channels)
					l_done := l_done + ic.frame_count
				end
			end
			l_decoder.close
		ensure
			samples_known: samples >= 0
		end

feature -- Access

	samples: INTEGER
			-- Samples in the mono signal.

	data: MANAGED_POINTER
			-- `samples' floats.

	is_loaded: BOOLEAN
			-- Did the file decode?

	last_error: STRING_8
			-- Why `is_loaded' is False.

feature {NONE} -- C

	c_put_mono (a_dst: POINTER; a_at: INTEGER; a_src: POINTER; a_frames, a_channels: INTEGER)
			-- Convert interleaved 16-bit samples to mono floats (mean of the channels, divided by 32768).
		external
			"C inline"
		alias
			"[
				float* dst = (float*)$a_dst;
				const short* src = (const short*)$a_src;
				int i, at = (int)$a_at, n = (int)$a_frames, ch = (int)$a_channels;
				for (i = 0; i < n; i++) {
					float l = (float)src[i * ch] / 32768.0f;
					float r = ch > 1 ? (float)src[i * ch + 1] / 32768.0f : l;
					dst[at + i] = (l + r) * 0.5f;
				}
			]"
		end

invariant
	data_sized: data.count >= samples * 4

end
