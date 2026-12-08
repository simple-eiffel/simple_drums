note
	description: "[
		The peak picking of ADTOF (step 3e), as its PyTorch port does it (post_processing.py,
		NotePeakPickingProcessor, after madmom) and as spikes S3 and S7 ran it. For one drum's
		activations, 100 frames a second: take away the mean of the 10 frames before, the frame and the
		1 after (the ends repeated), nothing below 0; a frame is a peak when it is the largest of the 2
		before, itself and the 1 after, and reaches the drum's threshold; peaks at most 2 frames from the
		one before form a group, and the highest of a group (the first, when equal) is the hit.
	]"
	author: "Larry Rix"

class
	DRUMS_HIT_PEAKS

feature -- Basic operations

	onset_frames (a_activations: MANAGED_POINTER; a_frames, a_class: INTEGER): ARRAYED_LIST [INTEGER]
			-- The frames (from 0) where drum `a_class' is hit, from the model's answer `a_activations':
			-- `a_frames' rows of Class_count REAL_32 values.
		require
			frames_not_negative: a_frames >= 0
			class_valid: is_class (a_class)
			activations_fit: a_activations.count >= a_frames * Class_count * 4
		local
			l_level: SPECIAL [REAL_32]
			l_sum, l_value, l_highest, l_threshold, l_share: REAL_32
			i, k, l_last, l_best: INTEGER
		do
			create Result.make (64)
			create l_level.make_filled ({REAL_32} 0.0, a_frames.max (1))
			l_share := ({REAL_32} 1.0) / (Before_mean + 1 + After_mean).to_real
			from i := 0 until i >= a_frames loop
				l_sum := {REAL_32} 0.0
				from k := i - Before_mean until k > i + After_mean loop
					l_sum := l_sum + a_activations.read_real_32 ((k.max (0).min (a_frames - 1) * Class_count + a_class) * 4) * l_share
					k := k + 1
				end
				l_value := a_activations.read_real_32 ((i * Class_count + a_class) * 4) - l_sum
				if l_value > {REAL_32} 0.0 then
					l_level [i] := l_value
				end
				i := i + 1
			end
			l_threshold := threshold (a_class)
			l_last := -1
			l_best := -1
			from i := 0 until i >= a_frames loop
				l_value := l_level [i]
				if l_value >= l_threshold then
					l_highest := l_value
					from k := i - Before_peak until k > i + After_peak loop
						l_highest := l_highest.max (l_level [k.max (0).min (a_frames - 1)])
						k := k + 1
					end
					if l_value >= l_highest then
						if l_last >= 0 and then i - l_last > Group_frames then
							Result.extend (l_best)
							l_best := i
						elseif l_best < 0 or else l_value > l_level [l_best] then
							l_best := i
						end
						l_last := i
					end
				end
				i := i + 1
			end
			if l_best >= 0 then
				Result.extend (l_best)
			end
		ensure
			rising: across 2 |..| Result.count as ic all Result [ic] > Result [ic - 1] end
			inside: across Result as ic all ic >= 0 and ic < a_frames end
		end

	threshold (a_class: INTEGER): REAL_32
			-- The level a peak of drum `a_class' must reach (the published ones, FRAME_RNN_THRESHOLDS).
		require
			class_valid: is_class (a_class)
		do
			inspect a_class
			when Kick then Result := {REAL_32} 0.22
			when Snare then Result := {REAL_32} 0.24
			when Toms then Result := {REAL_32} 0.32
			when Hi_hat then Result := {REAL_32} 0.22
			else Result := {REAL_32} 0.30
			end
		ensure
			positive: Result > {REAL_32} 0.0
		end

feature -- Status report

	is_class (a_class: INTEGER): BOOLEAN
			-- Is `a_class' one of the model's drums?
		do
			Result := a_class >= Kick and a_class <= Cymbals
		end

feature -- Constants

	Kick: INTEGER = 0
	Snare: INTEGER = 1
	Toms: INTEGER = 2
	Hi_hat: INTEGER = 3
	Cymbals: INTEGER = 4
			-- The model's drums, in the order of its answer (MIDI keys 35, 38, 47, 42, 49).

	Class_count: INTEGER = 5
			-- How many drums the model tells apart.

	Frames_per_second: INTEGER = 100
			-- The model's frame rate (44,100 hertz, hop 441).

	Before_mean: INTEGER = 10
	After_mean: INTEGER = 1
			-- Frames before and after a frame in the mean taken away from it.

	Before_peak: INTEGER = 2
	After_peak: INTEGER = 1
			-- Frames before and after a peak that it must not be lower than.

	Group_frames: INTEGER = 2
			-- Peaks this close to the one before are one hit.

end
