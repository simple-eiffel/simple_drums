note
	description: "[
		Spike S5: the audio side. The file's audio is decoded with AUDIO_DECODER, stretched in
		blocks of about `Block_seconds' with the S1 WSOLA stretcher (pitch kept) before playback
		starts, and played through AUDIO_STREAM_SINK. The simple_audio sink reports no playback
		position, so the clock is derived: frames submitted minus frames still queued
		(`buffered_frames' = buffer size minus available), mapped back to source time through the
		block map (linear inside a block).
	]"

class
	S5_AUDIO

create
	make

feature {NONE} -- Initialization

	make
		do
			create last_error.make_empty
			create analyzer
			create stretcher.make
			create src_starts.make (64)
			create src_lengths.make (64)
			create out_starts.make (64)
			create out_lengths.make (64)
			create native
			create left.make_filled (0.0, 1)
			create right.make_filled (0.0, 1)
			create output.make (1, 2, 16)
		end

feature -- Access

	last_error: STRING_8

	sample_rate: INTEGER

	source_frames: INTEGER

	output_frames: INTEGER

	speed: REAL_64

	stretch_seconds: REAL_64
			-- Wall seconds the stretching took.

	decode_seconds: REAL_64
			-- Wall seconds the audio decode took.

	sink_buffer_frames: INTEGER
			-- The device buffer, in frames.

	frames_sent: INTEGER
			-- Frames queued into the sink so far.

	block_count: INTEGER
		do
			Result := src_starts.count
		end

feature -- Preparation

	load (a_path: READABLE_STRING_GENERAL; a_seconds: REAL_64): BOOLEAN
			-- Decode up to `a_seconds' of the file's audio into memory.
		require
			path_given: not a_path.is_empty
			positive: a_seconds > 0.0
		local
			l_decoder: AUDIO_DECODER
			l_chunk: detachable AUDIO_BUFFER
			l_cap, i, l_n: INTEGER
			l_t0: REAL_64
			l_failed: BOOLEAN
		do
			l_t0 := native.now_seconds
			create l_decoder.make
			if l_decoder.open (a_path) then
				sample_rate := l_decoder.sample_rate
				l_cap := (a_seconds * sample_rate).rounded
				create left.make_filled (0.0, l_cap)
				create right.make_filled (0.0, l_cap)
				from
				until
					source_frames >= l_cap or l_decoder.is_at_end or l_failed
				loop
					l_chunk := l_decoder.read_chunk (16384)
					if attached l_chunk as al_c then
						l_n := al_c.frame_count.min (l_cap - source_frames)
						from
							i := 0
						until
							i >= l_n
						loop
							left.put (al_c.sample_at (i, 0), source_frames + i)
							if al_c.channels > 1 then
								right.put (al_c.sample_at (i, 1), source_frames + i)
							else
								right.put (left.item (source_frames + i), source_frames + i)
							end
							i := i + 1
						end
						source_frames := source_frames + l_n
					else
						l_failed := True
						last_error := "audio decode stopped"
					end
				end
				if l_decoder.is_open then
					l_decoder.close
				end
				Result := source_frames > 0
			else
				last_error := "cannot open audio"
			end
			decode_seconds := native.now_seconds - l_t0
		end

	build (a_speed: REAL_64)
			-- The playable audio at `a_speed' (1.0 is a copy; below 1.0 is stretched, pitch kept).
		require
			loaded: source_frames > 0
			speed_valid: a_speed >= 0.25 and a_speed <= 1.0
		local
			l_block, l_b0, l_b1, l_len, i, l_out_total, l_k: INTEGER
			l_sub_left, l_sub_right, l_mono: SPECIAL [REAL_64]
			l_onsets, l_sub_onsets: ARRAYED_LIST [INTEGER]
			l_t0: REAL_64
		do
			speed := a_speed
			l_t0 := native.now_seconds
			src_starts.wipe_out
			src_lengths.wipe_out
			out_starts.wipe_out
			out_lengths.wipe_out
			if a_speed >= 1.0 then
				src_starts.extend (0)
				src_lengths.extend (source_frames)
				out_starts.extend (0)
				out_lengths.extend (source_frames)
				l_out_total := source_frames
			else
				l_block := (Block_seconds * sample_rate).rounded
					-- Plan the blocks first: the output length is the sum of the block lengths.
				from
					l_b0 := 0
				until
					l_b0 >= source_frames
				loop
					l_b1 := l_b0 + l_block
					if source_frames - l_b1 < l_block // 2 then
						l_b1 := source_frames
					end
					src_starts.extend (l_b0)
					src_lengths.extend (l_b1 - l_b0)
					out_starts.extend (l_out_total)
					out_lengths.extend (((l_b1 - l_b0) / a_speed).rounded)
					l_out_total := l_out_total + out_lengths.last
					l_b0 := l_b1
				end
			end
			output_frames := l_out_total
			create output.make (l_out_total, 2, 16)
			output.set_sample_rate (sample_rate)
			if a_speed >= 1.0 then
				from
					i := 0
				until
					i >= source_frames
				loop
					output.set_sample (i, 0, left.item (i).max (-1.0).min (1.0))
					output.set_sample (i, 1, right.item (i).max (-1.0).min (1.0))
					i := i + 1
				end
			else
				from
					l_k := 1
				until
					l_k > src_starts.count
				loop
					l_b0 := src_starts.i_th (l_k)
					l_len := src_lengths.i_th (l_k)
					create l_sub_left.make_filled (0.0, l_len)
					create l_sub_right.make_filled (0.0, l_len)
					create l_mono.make_filled (0.0, l_len)
					l_sub_left.copy_data (left, l_b0, 0, l_len)
					l_sub_right.copy_data (right, l_b0, 0, l_len)
					from
						i := 0
					until
						i >= l_len
					loop
						l_mono.put (0.5 * (l_sub_left.item (i) + l_sub_right.item (i)), i)
						i := i + 1
					end
					l_onsets := analyzer.onsets (l_mono, l_len)
					l_sub_onsets := l_onsets
					stretcher.stretch (l_sub_left, l_sub_right, l_len, a_speed, l_sub_onsets)
					check
						length_matches: stretcher.out_count = out_lengths.i_th (l_k)
					end
					from
						i := 0
					until
						i >= stretcher.out_count
					loop
						output.set_sample (out_starts.i_th (l_k) + i, 0, stretcher.out_left.item (i).max (-1.0).min (1.0))
						output.set_sample (out_starts.i_th (l_k) + i, 1, stretcher.out_right.item (i).max (-1.0).min (1.0))
						i := i + 1
					end
					l_k := l_k + 1
				end
			end
			stretch_seconds := native.now_seconds - l_t0
		ensure
			built: output_frames > 0 and output.frame_count = output_frames
		end

feature -- Playback

	open_sink: BOOLEAN
			-- Open the default output device at the source format. WASAPI shared mode, as
			-- simple_audio opens it (no automatic conversion), takes only the device's own mix
			-- format, so the common rates are tried and `device_rate' says which one opened.
		local
			l_audio: SIMPLE_AUDIO
			l_stream: detachable AUDIO_STREAM
			l_rates: ARRAY [INTEGER]
			i: INTEGER
		do
			create l_audio.make
			audio := l_audio
			l_rates := <<sample_rate, 48000, 44100, 96000, 192000, 32000>>
			if attached l_audio.default_output as al_device then
				from
					i := 1
				until
					i > l_rates.count or Result
				loop
					l_stream := l_audio.create_output_stream (al_device, l_rates.item (i), 2, 16)
					if attached l_stream as al_s then
						sink_buffer_frames := al_s.buffer_size
						device_rate := l_rates.item (i)
						create sink.make (al_s)
						Result := True
					end
					i := i + 1
				end
				if not Result then
					last_error := "the output device took none of the rates tried"
				end
			else
				last_error := "no default output device"
			end
		end

	device_rate: INTEGER
			-- The rate the device opened at.

	is_sink_open: BOOLEAN
		do
			Result := attached sink
		end

	start
			-- Fill the sink, then start it.
		require
			sink_open: is_sink_open
		do
			pump
			if attached sink as al_sink then
				al_sink.start
			end
			pump
		end

	pump
			-- Top the sink up from `output'.
		local
			l_room, l_taken: INTEGER
		do
			if attached sink as al_sink and then frames_sent < output_frames then
				l_room := al_sink.available_frames
				if l_room > 0 then
					l_taken := al_sink.write_frames (output, frames_sent, l_room.min (output_frames - frames_sent))
					frames_sent := frames_sent + l_taken
				end
			end
		end

	heard_frames: INTEGER
			-- Output frames the device has taken: submitted minus still queued.
		do
			if attached sink as al_sink then
				Result := (frames_sent - al_sink.buffered_frames).max (0).min (output_frames)
			end
		end

	source_seconds: REAL_64
			-- The audio clock in source time.
		local
			l_h: INTEGER
		do
			l_h := heard_frames
			from
			until
				cursor >= out_starts.count or else l_h < out_starts.i_th (cursor + 1) + out_lengths.i_th (cursor + 1)
			loop
				cursor := cursor + 1
			end
			if cursor >= out_starts.count then
				Result := source_frames / sample_rate
			else
				Result := (src_starts.i_th (cursor + 1) + (l_h - out_starts.i_th (cursor + 1)).to_double * src_lengths.i_th (cursor + 1) / out_lengths.i_th (cursor + 1)) / sample_rate
			end
		end

	is_finished: BOOLEAN
			-- Has everything been heard?
		do
			Result := heard_frames >= output_frames
		end

	close
		do
			if attached sink as al_sink and then al_sink.is_ready then
				if al_sink.is_started then
					al_sink.stop
				end
				al_sink.close
			end
		end

feature -- Constants

	Block_seconds: REAL_64 = 5.0
			-- Source seconds per stretch block.

feature {NONE} -- Implementation

	left, right: SPECIAL [REAL_64]

	output: AUDIO_BUFFER

	sink: detachable AUDIO_STREAM_SINK

	audio: detachable SIMPLE_AUDIO

	analyzer: S1_ANALYZER

	stretcher: S1_STRETCHER

	src_starts, src_lengths, out_starts, out_lengths: ARRAYED_LIST [INTEGER]

	cursor: INTEGER
			-- Blocks already heard to the end.

	native: S5_NATIVE

end
