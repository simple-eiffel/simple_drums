note
	description: "Spike S1 measurements: energy-flux onset detector, rise time, zero-crossing pitch."

class
	S1_ANALYZER

inherit
	DOUBLE_MATH

feature -- Constants

	block_size: INTEGER = 256
			-- Energy block length in samples.

	history_blocks: INTEGER = 8
			-- Blocks averaged to form the energy baseline.

	flux_ratio: REAL_64 = 3.0
			-- A block fires when its energy exceeds this times the baseline.

	energy_floor: REAL_64 = 0.0001
			-- Mean-square floor (root mean square 0.01) below which nothing fires.

	refractory_blocks: INTEGER = 8
			-- Blocks skipped after a detection.

feature -- Onsets

	onsets (a_mono: SPECIAL [REAL_64]; a_count: INTEGER): ARRAYED_LIST [INTEGER]
			-- Sample positions of detected attacks.
		require
			count_fits: a_count >= 0 and a_count <= a_mono.count
		local
			l_blocks, b, j, l_from, l_next: INTEGER
			l_energy: SPECIAL [REAL_64]
			l_sum, l_base: REAL_64
		do
			create Result.make (64)
			l_blocks := a_count // block_size
			create l_energy.make_filled (0.0, l_blocks.max (1))
			from b := 0 until b >= l_blocks loop
				l_sum := 0.0
				from j := 0 until j >= block_size loop
					l_sum := l_sum + a_mono.item (b * block_size + j) * a_mono.item (b * block_size + j)
					j := j + 1
				end
				l_energy.put (l_sum / block_size, b)
				b := b + 1
			end
			from b := 0 until b >= l_blocks loop
				if b >= l_next then
					l_from := (b - history_blocks).max (0)
					l_base := 0.0
					from j := l_from until j >= b loop
						l_base := l_base + l_energy.item (j)
						j := j + 1
					end
					if b > l_from then
						l_base := l_base / (b - l_from)
					end
					if l_energy.item (b) > flux_ratio * l_base and l_energy.item (b) > energy_floor then
						Result.extend (refine (a_mono, a_count, b))
						l_next := b + refractory_blocks
					end
				end
				b := b + 1
			end
		ensure
			fits: Result.count <= a_count // block_size + 1
		end

	refine (a_mono: SPECIAL [REAL_64]; a_count, a_block: INTEGER): INTEGER
			-- Sample of the steepest 32-sample energy rise near block `a_block'.
		require
			count_fits: a_count <= a_mono.count
			block_valid: a_block >= 0
		local
			l_lo, l_hi, w: INTEGER
			l_prev, l_cur, l_best, l_diff: REAL_64
		do
			l_lo := ((a_block - 2) * block_size).max (0)
			l_hi := ((a_block + 1) * block_size).min (a_count - 32)
			l_best := -1.0
			Result := l_lo
			l_prev := window_energy (a_mono, l_lo)
			from w := l_lo + 16 until w > l_hi loop
				l_cur := window_energy (a_mono, w)
				l_diff := l_cur - l_prev
				if l_diff > l_best then
					l_best := l_diff
					Result := (w - 16).max (0)
				end
				l_prev := l_cur
				w := w + 16
			end
		ensure
			non_negative: Result >= 0
		end

	window_energy (a_mono: SPECIAL [REAL_64]; a_start: INTEGER): REAL_64
			-- Sum of squares over 32 samples from `a_start'.
		require
			in_range: a_start >= 0 and a_start + 32 <= a_mono.count
		local
			i: INTEGER
		do
			from i := 0 until i >= 32 loop
				Result := Result + a_mono.item (a_start + i) * a_mono.item (a_start + i)
				i := i + 1
			end
		ensure
			non_negative: Result >= 0.0
		end

feature -- Rise time

	mean_rise_ms (a_mono: SPECIAL [REAL_64]; a_count, a_rate: INTEGER; a_onsets: ARRAYED_LIST [INTEGER]): REAL_64
			-- Mean 10-to-90-percent rise time of the attacks in milliseconds.
		require
			count_fits: a_count <= a_mono.count
			rate_positive: a_rate > 0
		local
			l_env: SPECIAL [REAL_64]
			l_n, k, l_lo, l_hi, l_peak_k, l_t90, l_t10: INTEGER
			l_peak: REAL_64
			l_total: REAL_64
		do
			l_n := (a_count - 32) // 16
			create l_env.make_filled (0.0, l_n.max (1))
			from k := 0 until k >= l_n loop
				l_env.put (sqrt (window_energy (a_mono, k * 16) / 32.0), k)
				k := k + 1
			end
			across a_onsets as o loop
				l_lo := ((o.item - 256) // 16).max (0)
				l_hi := ((o.item + 1500) // 16).min (l_n - 1)
				l_peak := 0.0
				l_peak_k := l_lo
				from k := l_lo until k > l_hi loop
					if l_env.item (k) > l_peak then
						l_peak := l_env.item (k)
						l_peak_k := k
					end
					k := k + 1
				end
				l_t90 := l_lo
				from until l_t90 >= l_peak_k or else l_env.item (l_t90) >= 0.9 * l_peak loop
					l_t90 := l_t90 + 1
				end
				l_t10 := l_t90
				from until l_t10 <= l_lo or else l_env.item (l_t10) < 0.1 * l_peak loop
					l_t10 := l_t10 - 1
				end
				l_total := l_total + ((l_t90 - l_t10) * 16).to_double * 1000.0 / a_rate
			end
			if not a_onsets.is_empty then
				Result := l_total / a_onsets.count
			end
		ensure
			non_negative: Result >= 0.0
		end

feature -- Pitch

	zero_crossing_hz (a_mono: SPECIAL [REAL_64]; a_from, a_to, a_rate: INTEGER): REAL_64
			-- Frequency from interpolated positive-going zero crossings in the range; 0 if too few.
		require
			range_valid: a_from >= 1 and a_from < a_to and a_to <= a_mono.count
			rate_positive: a_rate > 0
		local
			i, l_n: INTEGER
			l_t, l_first, l_last: REAL_64
		do
			from i := a_from until i >= a_to loop
				if a_mono.item (i - 1) < 0.0 and a_mono.item (i) >= 0.0 then
					l_t := (i - 1).to_double + (- a_mono.item (i - 1)) / (a_mono.item (i) - a_mono.item (i - 1))
					if l_n = 0 then
						l_first := l_t
					end
					l_last := l_t
					l_n := l_n + 1
				end
				i := i + 1
			end
			if l_n >= 3 then
				Result := (l_n - 1).to_double * a_rate / (l_last - l_first)
			end
		ensure
			non_negative: Result >= 0.0
		end

end
