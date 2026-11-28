note
	description: "[
		The official "minimal" post-processing of Beat This! (beat_this/model/postprocessor.py,
		postp_minimal), for one piece: keep the logits that are positive and the maximum within
		plus or minus 3 frames; merge peaks at most 1 frame apart by their running mean; convert
		frames to seconds at 50 frames per second; move each downbeat to the nearest beat; drop
		repeated downbeats.
	]"

class
	S4_PEAKS

feature -- Constants

	frames_per_second: REAL_64 = 50.0

	kernel_radius: INTEGER = 3
			-- The max pool is 7 wide: plus or minus 3 frames.

feature -- Operations

	peak_frames (a_logits: MANAGED_POINTER; a_frames: INTEGER): ARRAYED_LIST [REAL_64]
			-- Frame positions of the merged peaks (fractions possible after merging).
		require
			frames_fit: a_logits.count >= a_frames * 4
			non_negative: a_frames >= 0
		local
			i, k, l_lo, l_hi, l_count: INTEGER
			l_value, l_other: REAL_32
			l_is_peak: BOOLEAN
			l_mean: REAL_64
			l_have: BOOLEAN
		do
			create Result.make (64)
			from
				i := 0
			until
				i >= a_frames
			loop
				l_value := a_logits.read_real_32 (i * 4)
				if l_value > 0.0 then
					l_lo := (i - kernel_radius).max (0)
					l_hi := (i + kernel_radius).min (a_frames - 1)
					l_is_peak := True
					from
						k := l_lo
					until
						k > l_hi or not l_is_peak
					loop
						l_other := a_logits.read_real_32 (k * 4)
						if l_other > l_value then
							l_is_peak := False
						end
						k := k + 1
					end
					if l_is_peak then
						if not l_have then
							l_mean := i.to_double
							l_count := 1
							l_have := True
						elseif i.to_double - l_mean <= 1.0 then
							l_count := l_count + 1
							l_mean := l_mean + (i.to_double - l_mean) / l_count
						else
							Result.extend (l_mean)
							l_mean := i.to_double
							l_count := 1
						end
					end
				end
				i := i + 1
			end
			if l_have then
				Result.extend (l_mean)
			end
		end

	to_seconds (a_frames: ARRAYED_LIST [REAL_64]): ARRAYED_LIST [REAL_64]
			-- `a_frames' divided by `frames_per_second'.
		do
			create Result.make (a_frames.count)
			across
				a_frames as ic
			loop
				Result.extend (ic / frames_per_second)
			end
		ensure
			same_count: Result.count = a_frames.count
		end

	snap_downbeats (a_beats, a_downs: ARRAYED_LIST [REAL_64]): ARRAYED_LIST [REAL_64]
			-- Each of `a_downs' moved to the nearest of `a_beats' (the first on a tie), repeats dropped.
		local
			l_best, l_diff, l_snapped: REAL_64
			l_have: BOOLEAN
		do
			create Result.make (a_downs.count)
			across
				a_downs as ic_d
			loop
				l_snapped := ic_d
				if not a_beats.is_empty then
					l_best := (a_beats.first - ic_d).abs
					l_snapped := a_beats.first
					across
						a_beats as ic_b
					loop
						l_diff := (ic_b - ic_d).abs
						if l_diff < l_best then
							l_best := l_diff
							l_snapped := ic_b
						end
					end
				end
				if not l_have or else Result.last /= l_snapped then
					Result.extend (l_snapped)
					l_have := True
				end
			end
		ensure
			not_longer: Result.count <= a_downs.count
		end

end
