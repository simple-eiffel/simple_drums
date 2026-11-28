note
	description: "[
		Variable-speed driver for the S1 WSOLA stretcher (S1_STRETCHER and S1_ANALYZER are used
		unchanged from the S1 spike folder). The input is cut into blocks of about `block_seconds';
		each block is stretched at one constant speed, speed = 1 + amplitude * sin (2 pi t / period)
		taken at the block middle, and the outputs are joined end to end. The map from input
		positions to output positions is written at every block edge; inside a block it is linear
		(S1 places each segment at its exact input position divided by the speed).
	]"

class
	S4_DRIFT

inherit
	DOUBLE_MATH

create
	make

feature {NONE} -- Initialization

	make
		do
			create stretcher.make
			create analyzer
			create last_error.make_empty
		end

feature -- Access

	last_error: STRING_8
			-- Why `drift' returned False.

	blocks: INTEGER
			-- Blocks of the last run.

	min_speed, max_speed: REAL_64
			-- Slowest and fastest block speed of the last run.

feature -- Operations

	drift (a_in_path, a_out_path, a_map_path: STRING_8; a_period, a_amplitude, a_block_seconds: REAL_64): BOOLEAN
			-- Write the drifting copy of `a_in_path' to `a_out_path' and the time map to `a_map_path'.
		require
			paths_given: not a_in_path.is_empty and not a_out_path.is_empty and not a_map_path.is_empty
			period_positive: a_period > 0.0
			amplitude_safe: a_amplitude >= 0.0 and a_amplitude < 0.5
			block_long_enough: a_block_seconds >= 0.5
		local
			l_buf, l_out_buf: AUDIO_BUFFER
			l_count, l_rate, l_block, l_b0, l_b1, l_len, i, l_out_total, l_capacity: INTEGER
			l_left, l_right, l_mono, l_sub_left, l_sub_right, l_out_left, l_out_right: SPECIAL [REAL_64]
			l_onsets, l_sub_onsets: ARRAYED_LIST [INTEGER]
			l_speed: REAL_64
			l_map: PLAIN_TEXT_FILE
		do
			create l_buf.make_from_wav (a_in_path)
			if not l_buf.is_valid or l_buf.frame_count = 0 then
				last_error := "cannot load " + a_in_path
			else
				l_count := l_buf.frame_count
				l_rate := l_buf.sample_rate
				create l_left.make_filled (0.0, l_count)
				create l_right.make_filled (0.0, l_count)
				create l_mono.make_filled (0.0, l_count)
				from
					i := 0
				until
					i >= l_count
				loop
					l_left.put (l_buf.sample_at (i, 0), i)
					if l_buf.channels > 1 then
						l_right.put (l_buf.sample_at (i, 1), i)
					else
						l_right.put (l_left.item (i), i)
					end
					l_mono.put (0.5 * (l_left.item (i) + l_right.item (i)), i)
					i := i + 1
				end
				l_onsets := analyzer.onsets (l_mono, l_count)
				l_block := (a_block_seconds * l_rate).rounded
				l_capacity := ((l_count / (1.0 - a_amplitude)).ceiling + 4 * l_block)
				create l_out_left.make_filled (0.0, l_capacity)
				create l_out_right.make_filled (0.0, l_capacity)
				create l_map.make_create_read_write (a_map_path)
				l_map.put_string ("rate " + l_rate.out + "%N")
				l_map.put_string ("0 0%N")
				min_speed := 100.0
				max_speed := 0.0
				blocks := 0
				from
					l_b0 := 0
				until
					l_b0 >= l_count
				loop
					l_b1 := l_b0 + l_block
					if l_count - l_b1 < l_block // 2 then
						l_b1 := l_count
					end
					l_len := l_b1 - l_b0
					l_speed := 1.0 + a_amplitude * sine (2.0 * Pi * ((l_b0 + l_b1) / 2.0 / l_rate) / a_period)
					min_speed := min_speed.min (l_speed)
					max_speed := max_speed.max (l_speed)
					create l_sub_left.make_filled (0.0, l_len)
					create l_sub_right.make_filled (0.0, l_len)
					l_sub_left.copy_data (l_left, l_b0, 0, l_len)
					l_sub_right.copy_data (l_right, l_b0, 0, l_len)
					create l_sub_onsets.make (16)
					across
						l_onsets as ic
					loop
						if ic.item >= l_b0 and ic.item < l_b1 then
							l_sub_onsets.extend (ic.item - l_b0)
						end
					end
					stretcher.stretch (l_sub_left, l_sub_right, l_len, l_speed, l_sub_onsets)
					check
						room: l_out_total + stretcher.out_count <= l_capacity
					end
					l_out_left.copy_data (stretcher.out_left, 0, l_out_total, stretcher.out_count)
					l_out_right.copy_data (stretcher.out_right, 0, l_out_total, stretcher.out_count)
					l_out_total := l_out_total + stretcher.out_count
					l_map.put_string (l_b1.out + " " + l_out_total.out + " " + l_speed.out + "%N")
					blocks := blocks + 1
					l_b0 := l_b1
				end
				l_map.close
				create l_out_buf.make (l_out_total, 2, 16)
				l_out_buf.set_sample_rate (l_rate)
				from
					i := 0
				until
					i >= l_out_total
				loop
					l_out_buf.set_sample (i, 0, l_out_left.item (i).max (-1.0).min (1.0))
					l_out_buf.set_sample (i, 1, l_out_right.item (i).max (-1.0).min (1.0))
					i := i + 1
				end
				Result := l_out_buf.save_to_wav (a_out_path)
				if not Result then
					last_error := "cannot write " + a_out_path
				end
			end
		end

feature {NONE} -- Implementation

	stretcher: S1_STRETCHER
			-- The S1 WSOLA stretcher.

	analyzer: S1_ANALYZER
			-- The S1 onset detector.

end
