note
	description: "[
		The minimal post-processing of Beat This! (beat_this/model/postprocessor.py, postp_minimal), as
		spike S4 ported it and matched it against the official package (step 3d). A frame is a peak when
		its logit is above 0 and no frame within 3 on either side is higher; peaks at most one frame
		apart merge into their running mean; there are 50 frames a second; each downbeat moves to the
		nearest beat, and a downbeat that lands on the beat of the one before is dropped.
	]"
	author: "Larry Rix"

class
	DRUMS_BEAT_PEAKS

feature -- Basic operations

	peak_frames (a_logits: MANAGED_POINTER; a_frames: INTEGER): ARRAYED_LIST [REAL_64]
			-- Where the peaks of the first `a_frames' logits (REAL_32) in `a_logits' are, in frames
			-- (a merged peak may fall between two frames).
		require
			frames_not_negative: a_frames >= 0
			logits_fit: a_logits.count >= a_frames * 4
		local
			i, k, l_low, l_high, l_count: INTEGER
			l_value: REAL_32
			l_is_peak, l_have: BOOLEAN
			l_mean: REAL_64
		do
			create Result.make (64)
			from i := 0 until i >= a_frames loop
				l_value := a_logits.read_real_32 (i * 4)
				if l_value > 0.0 then
					l_low := (i - Kernel_radius).max (0)
					l_high := (i + Kernel_radius).min (a_frames - 1)
					l_is_peak := True
					from k := l_low until k > l_high or not l_is_peak loop
						if a_logits.read_real_32 (k * 4) > l_value then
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
		ensure
			ascending: across 2 |..| Result.count as ic all Result [ic] > Result [ic - 1] end
			inside: across Result as ic all ic >= 0.0 and ic <= (a_frames - 1).to_double end
		end

	to_seconds (a_frames: ARRAYED_LIST [REAL_64]): ARRAYED_LIST [REAL_64]
			-- `a_frames' as seconds.
		do
			create Result.make (a_frames.count)
			across a_frames as ic loop
				Result.extend (ic / Frames_per_second)
			end
		ensure
			same_count: Result.count = a_frames.count
		end

	snapped_downbeats (a_beats, a_downbeats: ARRAYED_LIST [REAL_64]): ARRAYED_LIST [REAL_64]
			-- Each of `a_downbeats' moved to the nearest of `a_beats' (the earlier on a tie), repeats dropped.
		local
			l_best, l_distance, l_snapped: REAL_64
		do
			create Result.make (a_downbeats.count)
			across a_downbeats as ic_down loop
				l_snapped := ic_down
				if not a_beats.is_empty then
					l_snapped := a_beats.first
					l_best := (a_beats.first - ic_down).abs
					across a_beats as ic_beat loop
						l_distance := (ic_beat - ic_down).abs
						if l_distance < l_best then
							l_best := l_distance
							l_snapped := ic_beat
						end
					end
				end
				if Result.is_empty or else Result.last /= l_snapped then
					Result.extend (l_snapped)
				end
			end
		ensure
			not_longer: Result.count <= a_downbeats.count
		end

feature -- Constants

	Frames_per_second: REAL_64 = 50.0
			-- The model's frame rate (22,050 hertz, hop 441).

	Kernel_radius: INTEGER = 3
			-- A peak is the largest within this many frames on either side (the official 7-wide max pool).

end
