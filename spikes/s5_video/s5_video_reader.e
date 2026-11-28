note
	description: "[
		Spike S5: video frames from Media Foundation's source reader as RGB32 (video processing
		on, so the H.264 decoder's output is color converted), through the spike-local header.
	]"

class
	S5_VIDEO_READER

create
	make

feature {NONE} -- Initialization

	make
		do
			create last_error.make_empty
			create native
		end

feature -- Access

	is_open: BOOLEAN
		do
			Result := handle /= default_pointer
		end

	width, height: INTEGER

	duration_seconds: REAL_64

	frames_read: INTEGER

	first_timestamp: REAL_64
			-- Media Foundation's time for the first frame, in seconds. The MP4 writer shifts a
			-- stream with B-frames by its delay (2 frames here) and records an edit list that undoes
			-- it; the source reader ignores the edit list, so the first frame arrives at 0.0667 s
			-- (smoke run 1: frame 0 had time 0.0667). Frame times are taken relative to it.

	was_bottom_up: BOOLEAN
			-- Did the sample buffer run bottom to top (the reader flipped the rows)?

	is_at_end: BOOLEAN

	last_error: STRING_8

feature -- Operations

	open (a_path: READABLE_STRING_GENERAL): BOOLEAN
		require
			closed: not is_open
			path_given: not a_path.is_empty
		local
			l_path: NATIVE_STRING
			l_w, l_h: INTEGER
			l_duration: INTEGER_64
		do
			create l_path.make (a_path)
			handle := c_open (l_path.item, $l_w, $l_h, $l_duration)
			if handle /= default_pointer then
				width := l_w
				height := l_h
				duration_seconds := l_duration / 1.0e7
				Result := True
			else
				last_error := "cannot open video"
			end
		ensure
			open_when_true: Result = is_open
		end

	read_frame (a_frame: S5_FRAME): BOOLEAN
			-- Decode the next frame into `a_frame'; False at the end of the file or on an error.
		require
			open: is_open
			fits: a_frame.width = width and a_frame.height = height
		local
			l_ts: INTEGER_64
			l_flip, l_status: INTEGER
			l_t0, l_ms, l_seconds: REAL_64
		do
			l_t0 := native.now_seconds
			l_status := c_read (handle, a_frame.pixels.item, $l_ts, $l_flip)
			l_ms := (native.now_seconds - l_t0) * 1000.0
			if l_status = 1 then
				l_seconds := l_ts / 1.0e7
				if frames_read = 0 then
					first_timestamp := l_seconds
				end
				a_frame.set_stamp (((l_seconds - first_timestamp) * 30.0).rounded, l_seconds - first_timestamp, l_ms)
				frames_read := frames_read + 1
				was_bottom_up := l_flip = 1
				Result := True
			elseif l_status = 0 then
				is_at_end := True
			else
				is_at_end := True
				last_error := "video decode failed"
			end
		end

	close
		do
			if handle /= default_pointer then
				c_close (handle)
				handle := default_pointer
			end
		ensure
			closed: not is_open
		end

feature {NONE} -- Implementation

	handle: POINTER

	native: S5_NATIVE

	c_open (a_path, a_w, a_h, a_duration: POINTER): POINTER
		external "C inline use %"s5_video.h%""
		alias "return s5v_open((const wchar_t*)$a_path, (int*)$a_w, (int*)$a_h, (LONGLONG*)$a_duration);"
		end

	c_read (a_handle, a_out, a_ts, a_flip: POINTER): INTEGER
		external "C inline use %"s5_video.h%""
		alias "return s5v_read($a_handle, (unsigned char*)$a_out, (LONGLONG*)$a_ts, (int*)$a_flip);"
		end

	c_close (a_handle: POINTER)
		external "C inline use %"s5_video.h%""
		alias "s5v_close($a_handle);"
		end

end

