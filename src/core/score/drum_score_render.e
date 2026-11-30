note
	description: "[
		Plays a score through a recorded kit into a stereo float buffer (step 2e), at its own speed:
		a DRUM_SAMPLER (layers by velocity, round robins, the open hi-hat's choke) rendering the
		whole song in one block. Voices the kit cannot play are counted in `skipped'. The result is
		scaled down if it would clip; the audio worker plays the same performance live at the
		practice speed with the same gain.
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
		do
			Result := render_performance (create {DRUM_PERFORMANCE}.make_from_score (a_score, kit.folder.name))
		ensure
			stereo: Result.channels = 2
			at_kit_rate: Result.sample_rate = kit.sample_rate
			every_hit_counted: played + skipped = a_score.hit_count
			long_enough: Result.frame_count >= (a_score.duration * kit.sample_rate).floor
		end

	render_performance (a_performance: DRUM_PERFORMANCE): AUDIO_FLOAT_BUFFER
			-- `a_performance' played through `kit' at its own speed by a DRUM_SAMPLER, in one block.
		require
			performance_read: not a_performance.has_error
		local
			l_sampler: DRUM_SAMPLER
			l_frames: INTEGER_64
			l_peak: REAL_32
		do
			create l_sampler.make (kit, a_performance, Tail_seconds)
			l_frames := l_sampler.frame_total
			create Result.make (l_frames.to_integer_32, 2, kit.sample_rate)
			l_sampler.render (Result.data.item, l_frames.to_integer_32)
			played := l_sampler.played
			skipped := l_sampler.skipped
			l_peak := peak_abs (Result.data.item, l_frames * 2)
			gain_applied := 1.0
			if l_peak > Ceiling then
				gain_applied := Ceiling / l_peak
				scale_samples (Result.data.item, l_frames * 2, gain_applied)
			end
		ensure
			stereo: Result.channels = 2
			at_kit_rate: Result.sample_rate = kit.sample_rate
			every_hit_counted: played + skipped = a_performance.hit_count
			long_enough: Result.frame_count >= (a_performance.duration * kit.sample_rate).floor
			gain_valid: gain_applied > 0.0 and gain_applied <= 1.0
		end

feature -- Constants

	Tail_seconds: REAL_64 = 3.0
			-- Room after the last bar for cymbals to ring out.

	Ceiling: REAL_32 = 0.98
			-- The loudest a rendered sample may be.

end
