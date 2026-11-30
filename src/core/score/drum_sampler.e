note
	description: "[
		A drum part mixed live from a recorded kit at the practice speed (step 2e): exact at any
		speed. Slowing down spaces the hits further apart; each hit is still its own recorded sample
		at its own pitch and length, so nothing is stretched or smeared.

		Each hit takes the quietest layer recorded at or above its velocity, scaled down to its
		velocity, and the next round robin of its voice. An open hi-hat rings until the next hi-hat
		hit and is then cut with a 40-millisecond fade, as a closing pedal cuts it. Voices the kit
		cannot play are counted in `skipped'. Everything is multiplied by `gain'.

		How a block is made: the song position advances `speed' song frames per output frame. Every
		hit whose song frame falls inside the block starts its sample at the output frame where it
		falls (rounded), so at speed 1 a hit at t seconds starts on output frame round (t * rate),
		exactly as DRUM_SCORE_RENDER places it. A sample that runs past the block keeps sounding in
		the next ones. At a loop's end the position jumps back to its start and the samples already
		sounding ring on; a seek silences them.
	]"
	author: "Larry Rix"

class
	DRUM_SAMPLER

inherit
	DRUMS_BLOCK_PLAYER

	DRUM_VOICE

	DRUMS_KERNELS

create
	make

feature {NONE} -- Initialization

	make (a_kit: DRUM_KIT; a_performance: DRUM_PERFORMANCE; a_tail_seconds: REAL_64)
			-- Play `a_performance' through `a_kit', the song lasting its duration and `a_tail_seconds' more.
		require
			kit_read: not a_kit.has_error
			performance_read: not a_performance.has_error
			tail_not_negative: a_tail_seconds >= 0.0
		do
			kit := a_kit
			performance := a_performance
			rate := a_kit.sample_rate
			frame_total := ((a_performance.duration + a_tail_seconds) * rate).ceiling.max (1)
			fade_frames := (Choke_seconds * rate).rounded
			speed := 1.0
			gain := 1.0
			create turns.make_filled (0, 1, Count)
			create sounding.make (32)
			next_hit := 1
		ensure
			at_the_start: timeline_position = 0.0 and next_hit = 1
			at_original_speed: speed = 1.0
			unity_gain: gain = 1.0
		end

feature -- Access

	kit: DRUM_KIT
			-- The recorded kit.

	performance: DRUM_PERFORMANCE
			-- What it plays.

	rate: INTEGER
			-- Frames a second (the kit's).

	frame_total: INTEGER
			-- Song frames: the performance and its tail.

	speed: REAL_64
			-- The speed: 1 is original, 0.5 is half as fast.

	timeline_position: REAL_64
			-- The song frame of the next output frame.

	gain: REAL_64
			-- What every block is multiplied by.

	played: INTEGER
			-- Hits started since the sampler was made.

	skipped: INTEGER
			-- Hits passed over because the kit has no such voice.

	last_render_audio_frames: INTEGER
			-- Frames of the last `render' that are song.

	frames_to_speed_change: INTEGER
			-- A new speed takes effect at the next block.
		do
			Result := 0
		end

	is_at_end: BOOLEAN
			-- Has the end of the song been rendered, with no loop to wrap into?

	has_loop: BOOLEAN
			-- Is a loop set?

	loop_start, loop_end: INTEGER
			-- The loop, in song frames.

	sounding_count: INTEGER
			-- Samples sounding now.
		do
			Result := sounding.count
		end

	next_hit: INTEGER
			-- The performance's next hit to start.

feature -- Change

	set_speed (a_speed: REAL_64)
			-- Play at `a_speed' from the next block on.
		do
			speed := a_speed
		end

	set_gain (a_gain: REAL_64)
			-- Multiply every block by `a_gain'.
		require
			gain_valid: a_gain > 0.0 and a_gain <= 1.0
		do
			gain := a_gain
		ensure
			gain_set: gain = a_gain
		end

	seek (a_frame: INTEGER)
			-- Restart at song frame `a_frame', silencing what sounds.
		do
			timeline_position := a_frame
			sounding.wipe_out
			is_at_end := False
			next_hit := first_hit_from (a_frame)
		ensure then
			silent: sounding_count = 0
		end

	set_loop (a_start, a_end: INTEGER)
			-- Wrap from `a_end' back to `a_start'.
		do
			has_loop := True
			loop_start := a_start
			loop_end := a_end
		ensure then
			loop_kept: loop_start = a_start and loop_end = a_end
		end

	clear_loop
			-- Play on to the end.
		do
			has_loop := False
		end

	render (a_target: POINTER; a_frame_count: INTEGER)
			-- Write the next `a_frame_count' output frames, stereo float32, to `a_target'.
		local
			l_done, l_piece: INTEGER
			l_stop, l_until: REAL_64
			l_wraps: BOOLEAN
		do
			last_render_audio_frames := 0
			if a_frame_count > 0 then
				a_target.memory_set (0, a_frame_count * 8)
				from
					l_done := 0
				until
					l_done >= a_frame_count or is_at_end
				loop
					l_wraps := has_loop and then timeline_position < loop_end
					if l_wraps then
						l_stop := loop_end
					else
						l_stop := frame_total
					end
					l_piece := ((l_stop - timeline_position) / speed).ceiling.max (0).min (a_frame_count - l_done)
					l_until := timeline_position + l_piece * speed
					start_hits (l_done, l_until.min (l_stop))
					timeline_position := l_until
					l_done := l_done + l_piece
					if timeline_position >= l_stop then
						if l_wraps then
							timeline_position := loop_start + (timeline_position - loop_end)
							next_hit := first_hit_from (timeline_position)
						else
							timeline_position := frame_total
							is_at_end := True
						end
					end
					last_render_audio_frames := l_done
				end
				mix_sounding (a_target, a_frame_count)
				out_frame := out_frame + a_frame_count
				if gain /= 1.0 then
					scale_samples (a_target, a_frame_count.to_integer_64 * 2, gain)
				end
			end
		end

feature -- Constants

	Choke_seconds: REAL_64 = 0.04
			-- How fast a closing hi-hat silences an open one.

feature {NONE} -- Implementation

	turns: ARRAY [INTEGER]
			-- Hits started on each voice (for the round robins).

	sounding: ARRAYED_LIST [TUPLE [start: INTEGER_64; sample: AUDIO_BUFFER; length, fade: INTEGER_64; level: REAL_64; is_open_hat: BOOLEAN; seconds: REAL_64]]
			-- The samples sounding, oldest first: the output frame each starts on, its sample, the frames
			-- of it that sound and how many of those fade out at the end, its level, whether it is an
			-- open hi-hat, and its hit's time.

	out_frame: INTEGER_64
			-- Output frames rendered before this block.

	fade_frames: INTEGER
			-- `Choke_seconds' in frames.

	first_hit_from (a_frame: REAL_64): INTEGER
			-- The first hit at or after song frame `a_frame' (one past the last when none is).
		local
			l_low, l_high, l_middle: INTEGER
		do
			from
				l_low := 1
				l_high := performance.hit_count + 1
			until
				l_low >= l_high
			loop
				l_middle := (l_low + l_high) // 2
				if performance.seconds (l_middle) * rate < a_frame then
					l_low := l_middle + 1
				else
					l_high := l_middle
				end
			end
			Result := l_low
		ensure
			in_range: Result >= 1 and Result <= performance.hit_count + 1
		end

	start_hits (a_offset: INTEGER; a_until: REAL_64)
			-- Start the hits whose song frames are before `a_until', placing each relative to output
			-- frame `a_offset' of this block, where `timeline_position' is heard.
		local
			l_frame, l_start: REAL_64
			l_voice, l_turn: INTEGER
			l_layer: DRUM_KIT_LAYER
			l_sample: AUDIO_BUFFER
			l_at: INTEGER_64
		do
			l_start := timeline_position
			from
			until
				next_hit > performance.hit_count or else performance.seconds (next_hit) * rate >= a_until
			loop
				l_frame := performance.seconds (next_hit) * rate
				l_voice := performance.voice (next_hit)
				if kit.has_voice (l_voice) then
					l_layer := kit.layer (l_voice, kit.layer_for (l_voice, performance.velocity (next_hit)))
					turns [l_voice] := turns [l_voice] + 1
					l_turn := (turns [l_voice] - 1) \\ l_layer.samples.count + 1
					l_sample := l_layer.samples [l_turn]
					if speed = 1.0 then
						l_at := out_frame + a_offset + (l_frame.rounded - l_start.rounded)
					else
						l_at := out_frame + a_offset + ((l_frame - l_start) / speed).rounded
					end
					if is_hi_hat (l_voice) then
						choke_open_hats (l_at, performance.seconds (next_hit))
					end
					sounding.extend ([l_at, l_sample, l_sample.frame_count.to_integer_64, {INTEGER_64} 0,
						(performance.velocity (next_hit) / l_layer.velocity).min (1.0), l_voice = Hi_hat_open, performance.seconds (next_hit)])
					played := played + 1
				else
					skipped := skipped + 1
				end
				next_hit := next_hit + 1
			end
		end

	choke_open_hats (a_at: INTEGER_64; a_seconds: REAL_64)
			-- A hi-hat hit on output frame `a_at' cuts the open hi-hats struck before it, each only once.
		do
			across sounding as ic loop
				if ic.is_open_hat and then ic.seconds < a_seconds then
					if a_at > ic.start and then a_at + fade_frames - ic.start < ic.length then
						ic.length := a_at + fade_frames - ic.start
						ic.fade := fade_frames.to_integer_64.min (ic.length)
					end
					ic.is_open_hat := False
				end
			end
		end

	mix_sounding (a_target: POINTER; a_frame_count: INTEGER)
			-- Add what sounds into the block and let go of the samples that have finished.
		do
			from
				sounding.start
			until
				sounding.after
			loop
				mix_pcm16 (a_target, a_frame_count, sounding.item.start - out_frame, sounding.item.sample.data.item,
					sounding.item.length, sounding.item.level, sounding.item.fade)
				if sounding.item.start + sounding.item.length <= out_frame + a_frame_count then
					sounding.remove
				else
					sounding.forth
				end
			end
		end

	is_hi_hat (a_voice: INTEGER): BOOLEAN
			-- Is `a_voice' one of the hi-hat's?
		do
			Result := a_voice = Hi_hat_closed or a_voice = Hi_hat_pedal or a_voice = Hi_hat_open
		end

invariant
	position_in_song: timeline_position >= 0.0 and timeline_position <= frame_total
	next_hit_in_range: next_hit >= 1 and next_hit <= performance.hit_count + 1
	loop_valid: has_loop implies (loop_start >= 0 and loop_end <= frame_total and loop_end - loop_start >= Minimum_loop_frames)

end
