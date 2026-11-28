note
	description: "Spike S1: WSOLA time stretch (pitch kept) with onset segmentation."
	rule: "[
		The input is cut into segments that start `pre_roll' samples before each detected attack.
		Inside a segment, frames are placed by waveform similarity (WSOLA). Each segment starts
		at its exact input position with no search, so an attack is copied once and never
		stretched or doubled; consecutive segments cross-fade over `fade_length' samples.
		Input past the next attack is masked, so no attack leaks into the previous segment.
	]"

class
	S1_STRETCHER

inherit
	DOUBLE_MATH

create
	make

feature {NONE} -- Initialization

	make
			-- Set the fixed parameters and the Hann window.
		local
			i: INTEGER
		do
			frame_size := 1024
			synth_hop := 512
			search_radius := 256
			correlation_stride := 2
			fade_length := 64
			pre_roll := 128
			create window.make_filled (0.0, frame_size)
			from i := 0 until i >= frame_size loop
				window.put (0.5 - 0.5 * cosine (2.0 * Pi * i / frame_size), i)
				i := i + 1
			end
			create out_left.make_filled (0.0, 1)
			create out_right.make_filled (0.0, 1)
			create mono.make_filled (0.0, 1)
			create ref_samples.make_filled (0.0, 1)
		ensure
			frame_ok: frame_size = 1024
		end

feature -- Parameters

	frame_size: INTEGER
			-- Samples per frame (Hann windowed).

	synth_hop: INTEGER
			-- Output distance between frames; frame_size / 2 gives unity gain.

	search_radius: INTEGER
			-- Frame position is searched within plus or minus this many samples.

	correlation_stride: INTEGER
			-- Every n-th sample is used in the similarity sum.

	fade_length: INTEGER
			-- Cross-fade length between segments, in samples.

	pre_roll: INTEGER
			-- Segment starts this many samples before the detected attack.

feature -- Result

	out_left, out_right: SPECIAL [REAL_64]
			-- Stretched channels (capacity may exceed `out_count').

	out_count: INTEGER
			-- Frames in the result.

feature -- Stretch

	stretch (a_left, a_right: SPECIAL [REAL_64]; a_count: INTEGER; a_speed: REAL_64; a_onsets: ARRAYED_LIST [INTEGER])
			-- Stretch to a_count / a_speed frames, pitch unchanged.
		require
			count_positive: a_count > 0 and a_count <= a_left.count and a_count <= a_right.count
			speed_valid: a_speed >= 0.25 and a_speed <= 4.0
		local
			l_starts, l_marks: ARRAYED_LIST [INTEGER]
			i, k, q, l_pos, l_prev, l_nominal, l_mask, l_out_start, l_out_end, l_out_stop: INTEGER
			l_last: BOOLEAN
		do
			out_count := (a_count / a_speed).rounded
			create out_left.make_filled (0.0, out_count + frame_size)
			create out_right.make_filled (0.0, out_count + frame_size)
			create mono.make_filled (0.0, a_count)
			from i := 0 until i >= a_count loop
				mono.put (0.5 * (a_left.item (i) + a_right.item (i)), i)
				i := i + 1
			end
			create ref_samples.make_filled (0.0, frame_size // correlation_stride + 1)
			create l_starts.make (a_onsets.count + 1)
			create l_marks.make (a_onsets.count + 1)
			l_starts.extend (0)
			l_marks.extend (0)
			across a_onsets as o loop
				if o.item - pre_roll > l_starts.last + 2 * pre_roll then
					l_starts.extend (o.item - pre_roll)
					l_marks.extend (o.item)
				end
			end
			from i := 1 until i > l_starts.count loop
				l_last := i = l_starts.count
				l_out_start := (l_starts.i_th (i) / a_speed).rounded
				if l_last then
					l_mask := a_count
					l_out_end := out_count
					l_out_stop := out_count
				else
					l_mask := l_marks.i_th (i + 1) - 8
					l_out_end := (l_starts.i_th (i + 1) / a_speed).rounded
					l_out_stop := (l_out_end + fade_length).min (out_count)
				end
				l_prev := l_starts.i_th (i)
				from k := 0; q := l_out_start until q >= l_out_stop loop
					if k = 0 then
						l_pos := l_starts.i_th (i)
					else
						l_nominal := l_starts.i_th (i) + (k * synth_hop * a_speed).rounded
						l_pos := best_position (l_nominal, l_prev + synth_hop, l_mask)
					end
					add_frame (a_left, a_right, l_pos, q, k = 0, i > 1, l_mask, l_out_end, l_last)
					l_prev := l_pos
					k := k + 1
					q := l_out_start + k * synth_hop
				end
				i := i + 1
			end
		ensure
			length_exact: out_count = (a_count / a_speed).rounded
		end

feature {NONE} -- Implementation

	window: SPECIAL [REAL_64]
			-- Periodic Hann window.

	mono: SPECIAL [REAL_64]
			-- Mono mix of the current input, used for the similarity search.

	ref_samples: SPECIAL [REAL_64]
			-- Decimated natural continuation of the previous frame.

	sample (a_pos, a_mask: INTEGER): REAL_64
			-- Mono input at `a_pos', zero outside 0 .. a_mask - 1.
		do
			if a_pos >= 0 and a_pos < a_mask then
				Result := mono.item (a_pos)
			end
		end

	best_position (a_nominal, a_ref_start, a_mask: INTEGER): INTEGER
			-- Frame start within the search radius whose waveform best continues the ref_samples.
		require
			nominal_valid: a_nominal >= 0
		local
			i, m, d, l_cand, l_n: INTEGER
			l_dot, l_energy, l_score, l_best, l_x: REAL_64
			l_fast: BOOLEAN
		do
			l_n := frame_size // correlation_stride
			from i := 0 until i >= l_n loop
				ref_samples.put (sample (a_ref_start + i * correlation_stride, a_mask), i)
				i := i + 1
			end
			Result := a_nominal
			l_best := -1.0e300
			from m := 0 until m > 2 * search_radius loop
				d := (m + 1) // 2
				if (m - (m // 2) * 2) = 0 then
					d := - d
				end
				l_cand := a_nominal + d
				if l_cand >= 0 then
					l_dot := 0.0
					l_energy := 0.0
					l_fast := l_cand + frame_size <= a_mask
					from i := 0 until i >= l_n loop
						if l_fast then
							l_x := mono.item (l_cand + i * correlation_stride)
						else
							l_x := sample (l_cand + i * correlation_stride, a_mask)
						end
						l_dot := l_dot + ref_samples.item (i) * l_x
						l_energy := l_energy + l_x * l_x
						i := i + 1
					end
					l_score := l_dot / sqrt (l_energy + 1.0e-9)
					if l_score > l_best + 1.0e-12 then
						l_best := l_score
						Result := l_cand
					end
				end
				m := m + 1
			end
		ensure
			non_negative: Result >= 0
			within_radius: (Result - a_nominal).abs <= search_radius
		end

	add_frame (a_left, a_right: SPECIAL [REAL_64]; a_pos, a_q: INTEGER; a_first, a_ramp: BOOLEAN; a_mask, a_out_end: INTEGER; a_last_segment: BOOLEAN)
			-- Overlap-add one windowed frame of input at `a_pos' into the output at `a_q'.
		require
			position_valid: a_pos >= 0 and a_q >= 0
		local
			j, l_o, l_i: INTEGER
			w: REAL_64
		do
			from j := 0 until j >= frame_size loop
				l_o := a_q + j
				l_i := a_pos + j
				if l_o < out_count and l_i >= 0 and l_i < a_mask then
					w := window.item (j)
					if a_first and j < frame_size // 2 then
						if a_ramp and j < fade_length then
							w := j / fade_length
						else
							w := 1.0
						end
					end
					if not a_last_segment and l_o >= a_out_end then
						w := w * (1.0 - (l_o - a_out_end) / fade_length).max (0.0)
					end
					out_left.put (out_left.item (l_o) + w * a_left.item (l_i), l_o)
					out_right.put (out_right.item (l_o) + w * a_right.item (l_i), l_o)
				end
				j := j + 1
			end
		end

invariant
	hop_is_half_frame: synth_hop * 2 = frame_size
	fade_within_pre_roll: fade_length <= pre_roll

end
