note
	description: "[
		Plays a score through a recorded kit into a stereo float buffer (step 2e). Each hit takes
		the quietest layer recorded at or above its velocity, scaled down to its velocity, and the
		next round robin of its voice, so repeated hits do not sound machine-made. An open hi-hat
		rings until the next hi-hat hit and is then cut with a 40-millisecond fade, as a closing
		pedal cuts it. Voices the kit cannot play are counted in `skipped'. The result is scaled
		down if it would clip.
	]"
	author: "Larry Rix"

class
	DRUM_SCORE_RENDER

inherit
	DRUM_VOICE

	DRUMS_KERNELS

create
	make

feature {NONE} -- Initialization

	make (a_kit: DRUM_KIT)
			-- A renderer playing through `a_kit'.
		require
			kit_read: not a_kit.has_error
		do
			kit := a_kit
		ensure
			kit_set: kit = a_kit
		end

feature -- Access

	kit: DRUM_KIT
			-- The kit.

	played: INTEGER
			-- Hits the last render played.

	skipped: INTEGER
			-- Hits it skipped because the kit has no such voice.

	gain_applied: REAL_64
			-- What the last render was scaled by to stay under full scale (1.0: not at all).

	render (a_score: DRUM_SCORE): AUDIO_FLOAT_BUFFER
			-- `a_score' played through `kit', from second 0 to its end plus `Tail_seconds'.
		local
			l_frames, l_at, l_count, l_fade, l_choke, l_fade_frames: INTEGER_64
			l_rate, i, l_voice, l_layer_index, l_turn: INTEGER
			l_turns: ARRAY [INTEGER]
			l_hit: DRUM_HIT
			l_layer: DRUM_KIT_LAYER
			l_sample: AUDIO_BUFFER
			l_peak: REAL_32
		do
			l_rate := kit.sample_rate
			l_fade_frames := (Choke_seconds * l_rate).rounded.to_integer_64
			l_frames := ((a_score.duration + Tail_seconds) * l_rate).ceiling.to_integer_64.max (1)
			create Result.make (l_frames.to_integer_32, 2, l_rate)
			create l_turns.make_filled (0, 1, Count)
			played := 0
			skipped := 0
			from i := 1 until i > a_score.hit_count loop
				l_hit := a_score.hit (i)
				l_voice := l_hit.voice
				if kit.has_voice (l_voice) then
					l_layer_index := kit.layer_for (l_voice, l_hit.velocity)
					l_layer := kit.layer (l_voice, l_layer_index)
					l_turns [l_voice] := l_turns [l_voice] + 1
					l_turn := (l_turns [l_voice] - 1) \\ l_layer.samples.count + 1
					l_sample := l_layer.samples [l_turn]
					l_at := (l_hit.seconds * l_rate).rounded.to_integer_64
					l_count := l_sample.frame_count
					l_fade := 0
					if l_voice = Hi_hat_open then
						l_choke := next_hi_hat_frame (a_score, i, l_rate)
						if l_choke > l_at and then l_choke + l_fade_frames - l_at < l_count then
							l_count := l_choke + l_fade_frames - l_at
							l_fade := l_fade_frames.min (l_count)
						end
					end
					mix_pcm16 (Result.data.item, l_frames, l_at, l_sample.data.item, l_count,
						(l_hit.velocity / l_layer.velocity).min (1.0), l_fade)
					played := played + 1
				else
					skipped := skipped + 1
				end
				i := i + 1
			end
			l_peak := peak_abs (Result.data.item, l_frames * 2)
			gain_applied := 1.0
			if l_peak > Ceiling then
				gain_applied := Ceiling / l_peak
				scale_samples (Result.data.item, l_frames * 2, gain_applied)
			end
		ensure
			stereo: Result.channels = 2
			at_kit_rate: Result.sample_rate = kit.sample_rate
			every_hit_counted: played + skipped = a_score.hit_count
			long_enough: Result.frame_count >= (a_score.duration * kit.sample_rate).floor
		end

feature -- Constants

	Tail_seconds: REAL_64 = 3.0
			-- Room after the last bar for cymbals to ring out.

	Choke_seconds: REAL_64 = 0.04
			-- How fast a closing hi-hat silences an open one.

	Ceiling: REAL_32 = 0.98
			-- The loudest a rendered sample may be.

feature {NONE} -- Implementation

	next_hi_hat_frame (a_score: DRUM_SCORE; a_index, a_rate: INTEGER): INTEGER_64
			-- The frame of the first hi-hat hit after hit `a_index', or -1 when there is none.
		local
			i: INTEGER
		do
			Result := -1
			from i := a_index + 1 until i > a_score.hit_count or Result >= 0 loop
				if a_score.hit (i).seconds > a_score.hit (a_index).seconds and then
					(a_score.hit (i).voice = Hi_hat_closed or a_score.hit (i).voice = Hi_hat_pedal or a_score.hit (i).voice = Hi_hat_open)
				then
					Result := (a_score.hit (i).seconds * a_rate).rounded.to_integer_64
				end
				i := i + 1
			end
		end

end
