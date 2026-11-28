note
	description: "[
		Spike S5: the spike-local inline C (s5_video.h): a high-resolution clock, window placement,
		a nearest-neighbor blit into a Cairo surface and the barcode read-back from that surface.
		simple_gui has no window position call and simple_audio no video, so these are the gaps.
	]"

class
	S5_NATIVE

feature -- Clock

	now_seconds: REAL_64
			-- Seconds from the performance counter (the origin is arbitrary).
		do
			Result := c_now
		end

	begin_fine_timer
			-- Ask Windows for 1 millisecond timer resolution.
		do
			c_begin_period
		end

	end_fine_timer
			-- Give the timer resolution back.
		do
			c_end_period
		end

feature -- Window

	place_window (a_x, a_y: INTEGER)
			-- Move this process's top-level window to (`a_x', `a_y') without sizing, restacking or
			-- activating it. `window_found' says whether there was one; `window_rect' where it is now.
		local
			l_rect: SPECIAL [INTEGER]
			l_fg: INTEGER
			l_found: INTEGER
		do
			create l_rect.make_filled (0, 4)
			l_found := c_place (a_x, a_y, l_rect.base_address, $l_fg)
			window_found := l_found = 1
			window_left := l_rect.item (0)
			window_top := l_rect.item (1)
			window_right := l_rect.item (2)
			window_bottom := l_rect.item (3)
			window_is_foreground := l_fg = 1
		end

	window_found, window_is_foreground: BOOLEAN
			-- After `place_window'.

	window_left, window_top, window_right, window_bottom: INTEGER
			-- After `place_window', in screen pixels.

feature -- Pixels

	blit (a_pixels: POINTER; a_width, a_height: INTEGER; a_surface: CAIRO_SURFACE)
			-- Copy the top-down BGRA frame at `a_pixels' onto `a_surface', scaled by nearest neighbor.
		require
			frame_given: a_pixels /= default_pointer
			sized: a_width > 0 and a_height > 0
			surface_ok: a_surface.is_valid
		do
			c_blit (a_pixels, a_width, a_height, a_surface.data, a_surface.width, a_surface.height, a_surface.stride)
		end

	surface_barcode (a_surface: CAIRO_SURFACE; a_source_width, a_source_height: INTEGER): INTEGER
			-- The frame number read from the top row of `a_surface' (-1 when unreadable).
		require
			surface_ok: a_surface.is_valid
			sized: a_source_width > 0 and a_source_height > 0
		do
			Result := c_barcode (a_surface.data, a_surface.stride, a_surface.width, a_surface.height, a_source_width, a_source_height)
		end

feature {NONE} -- C externals

	c_now: REAL_64
		external "C inline use %"s5_video.h%""
		alias "return s5v_now();"
		end

	c_begin_period
		external "C inline use %"s5_video.h%""
		alias "timeBeginPeriod(1);"
		end

	c_end_period
		external "C inline use %"s5_video.h%""
		alias "timeEndPeriod(1);"
		end

	c_place (a_x, a_y: INTEGER; a_rect, a_fg: POINTER): INTEGER
		external "C inline use %"s5_video.h%""
		alias "return s5v_place($a_x, $a_y, (int*)$a_rect, (int*)$a_fg);"
		end

	c_blit (a_src: POINTER; a_sw, a_sh: INTEGER; a_dst: POINTER; a_dw, a_dh, a_stride: INTEGER)
		external "C inline use %"s5_video.h%""
		alias "s5v_blit((const unsigned char*)$a_src, $a_sw, $a_sh, (unsigned char*)$a_dst, $a_dw, $a_dh, $a_stride);"
		end

	c_barcode (a_data: POINTER; a_stride, a_dw, a_dh, a_sw, a_sh: INTEGER): INTEGER
		external "C inline use %"s5_video.h%""
		alias "return s5v_barcode((const unsigned char*)$a_data, $a_stride, $a_dw, $a_dh, $a_sw, $a_sh);"
		end

end
