note
	description: "[
		Spike S5 (simple_drums PLAN.md, 2026-11-28): video frames held to a slowed audio clock.

		  s5_video <video.mp4> <speed> <seconds> <log_prefix>

		Decodes the video's frames as RGB32 with Media Foundation, decodes and stretches its audio
		(speed 0.5 or 1.0, pitch kept), opens ONE window at (40, 60) without activating it, and
		paints the frame the audio clock calls for on a simple_gui canvas through a Cairo ARGB32
		surface, as fast as the loop turns. Every paint is logged with the frame number read back
		from the surface. The window closes itself when the audio has finished.
		Writes <log_prefix>_paint.csv, <log_prefix>_clock.csv and <log_prefix>_decode.csv.
	]"

class
	S5_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
		local
			l_ok: BOOLEAN
		do
			create native
			create memory
			create reader.make
			create audio.make
			create paint_log.make (400000)
			create clock_log.make (400000)
			create decode_log.make (200000)
			create queue.make (16)
			create pool.make (16)
			create log_prefix.make_empty
			last_painted := -1
			if argument_count /= 4 then
				print ("usage: s5_video <video.mp4> <speed> <seconds> <log_prefix>%N")
			else
				media_path := argument (1).to_string_8
				if argument (2).to_string_8.is_real then
					speed := argument (2).to_string_8.to_real_64
				end
				if argument (3).to_string_8.is_real then
					seconds := argument (3).to_string_8.to_real_64
				end
				log_prefix := argument (4).to_string_8
				if speed >= 0.25 and speed <= 1.0 and seconds > 0.0 then
					l_ok := True
				else
					print ("S5: speed must be 0.25 to 1.0 and seconds positive%N")
				end
				if l_ok then
					run
				end
			end
		end

feature -- Run

	run
			-- The whole spike: prepare, open the window, play, close the window, write the logs.
		local
			l_app: GUI_APPLICATION
			l_window: GUI_WINDOW
			l_canvas: GUI_CANVAS
			l_surface: CAIRO_SURFACE
			l_frame: S5_FRAME
			i: INTEGER
		do
			native.begin_fine_timer
			create l_app.make ("S5 video", "org.simple-eiffel.drums-s5")
			if not l_app.is_available then
				print ("S5: simple_gui has no display%N")
			elseif not reader.open (media_path) then
				print ("S5: " + reader.last_error + "%N")
			elseif not audio.load (media_path, seconds) then
				print ("S5: audio load failed: " + audio.last_error + "%N")
			else
				print ("S5: video " + reader.width.out + "x" + reader.height.out + ", " + reader.duration_seconds.out + " s; audio " + audio.source_frames.out + " frames at " + audio.sample_rate.out + " Hz decoded in " + audio.decode_seconds.out + " s%N")
				audio.build (speed)
				print ("S5: audio built at speed " + speed.out + ": " + audio.block_count.out + " blocks, " + audio.output_frames.out + " output frames, " + audio.stretch_seconds.out + " s%N")
				if not audio.open_sink then
					print ("S5: " + audio.last_error + "%N")
				elseif audio.device_rate /= audio.sample_rate then
					print ("S5: the device opened at " + audio.device_rate.out + " Hz but the file is " + audio.sample_rate.out + " Hz: no resampler, stopping%N")
					audio.close
				else
					print ("S5: sink buffer " + audio.sink_buffer_frames.out + " frames, device rate " + audio.device_rate.out + " Hz, source rate " + audio.sample_rate.out + " Hz%N")
					from
						i := 1
					until
						i > Pool_size
					loop
						create l_frame.make (reader.width, reader.height)
						pool.extend (l_frame)
						i := i + 1
					end
					create l_window.make ("S5 video", reader.width + 16, reader.height + 40)
					create l_canvas.make (reader.width, reader.height)
					l_window.set_content (l_canvas)
					l_window.show
					native.place_window (Window_x, Window_y)
					l_app.process_events (5)
					native.place_window (Window_x, Window_y)
					l_app.process_events (5)
					print ("S5: window found " + native.window_found.out + ", rect " + native.window_left.out + "," + native.window_top.out + " to " + native.window_right.out + "," + native.window_bottom.out + ", foreground " + native.window_is_foreground.out + "%N")
					print ("S5: canvas " + l_canvas.width.out + "x" + l_canvas.height.out + " logical, scale " + l_canvas.scale.out + ", pixels " + l_canvas.pixel_width.out + "x" + l_canvas.pixel_height.out + "%N")
					create l_surface.make_with_format (0, l_canvas.pixel_width, l_canvas.pixel_height)
					play (l_app, l_canvas, l_surface)
					native.place_window (Window_x, Window_y)
					print ("S5: window at end " + native.window_left.out + "," + native.window_top.out + " to " + native.window_right.out + "," + native.window_bottom.out + ", foreground " + native.window_is_foreground.out + "%N")
					l_window.close
					print ("S5: window closed " + l_window.is_closed.out + "%N")
					audio.close
				end
			end
			reader.close
			native.end_fine_timer
			write_logs
		end

	play (a_app: GUI_APPLICATION; a_canvas: GUI_CANVAS; a_surface: CAIRO_SURFACE)
			-- Hold the frames to the audio clock until the audio has been heard.
		local
			l_start, l_wall, l_src, l_limit, l_last_clock, l_last_report: REAL_64
			l_expected, l_burst: INTEGER
			l_done: BOOLEAN
		do
			audio.start
			l_start := native.now_seconds
			l_limit := seconds / speed + 20.0
			from
				l_last_clock := -1.0
			until
				l_done
			loop
				audio.pump
				l_burst := 0
				from
				until
					l_burst >= 2 or queue.count >= Ahead or reader.is_at_end or next_source_frame >= (seconds * 30.0).floor
				loop
					decode_one
					l_burst := l_burst + 1
				end
				l_wall := native.now_seconds - l_start
				l_src := audio.source_seconds
				l_expected := (l_src * 30.0).floor
				if l_wall - l_last_clock >= 0.01 then
					clock_log.append (l_wall.out + "," + l_src.out + "," + audio.heard_frames.out + "," + memory.gc_statistics (memory.Full_collector).cycle_count.out + "," + memory.gc_statistics (memory.Incremental_collector).cycle_count.out + "%N")
					l_last_clock := l_wall
				end
				paint_if_due (l_expected, l_wall, l_src, a_canvas, a_surface)
				if l_wall - l_last_report >= 20.0 then
					l_last_report := l_wall
					print ("S5: wall " + l_wall.out + " s, clock " + l_src.out + " s, frame " + l_expected.out + ", painted " + paint_count.out + "%N")
				end
				a_app.process_events (1)
				l_done := audio.is_finished or l_wall > l_limit
			end
			print ("S5: playback ended at wall " + (native.now_seconds - l_start).out + " s, " + paint_count.out + " paints, finished " + audio.is_finished.out + "%N")
		end

feature {NONE} -- Frames

	decode_one
			-- Read the next frame from the file into the queue.
		local
			l_frame: S5_FRAME
		do
			if pool.is_empty then
				create l_frame.make (reader.width, reader.height)
			else
				l_frame := pool.last
				pool.finish
				pool.remove
			end
			if reader.read_frame (l_frame) then
				queue.extend (l_frame)
				next_source_frame := l_frame.index + 1
				decode_log.append (l_frame.index.out + "," + l_frame.decode_ms.out + "%N")
			else
				pool.extend (l_frame)
			end
		end

	paint_if_due (a_expected: INTEGER; a_wall, a_src: REAL_64; a_canvas: GUI_CANVAS; a_surface: CAIRO_SURFACE)
			-- Take every queued frame the clock has reached; paint the latest of them if it is new.
		local
			l_chosen, l_frame: detachable S5_FRAME
			l_t0, l_t1: REAL_64
			l_code: INTEGER
		do
			from
			until
				queue.is_empty or else queue.first.index > a_expected
			loop
				l_frame := queue.first
				queue.start
				queue.remove
				if attached l_chosen as al_old then
					pool.extend (al_old)
				end
				l_chosen := l_frame
			end
			if attached l_chosen as al_c then
				if al_c.index > last_painted then
					l_t0 := native.now_seconds
					native.blit (al_c.pixels.item, al_c.width, al_c.height, a_surface)
					a_surface.mark_dirty.do_nothing
					a_canvas.present (a_surface)
					l_t1 := native.now_seconds
					a_surface.flush.do_nothing
					l_code := native.surface_barcode (a_surface, al_c.width, al_c.height)
					paint_log.append (a_wall.out + "," + a_src.out + "," + a_expected.out + "," + al_c.index.out + "," + l_code.out + "," + ((l_t1 - l_t0) * 1000.0).out + "," + al_c.decode_ms.out + "," + queue.count.out + "%N")
					last_painted := al_c.index
					paint_count := paint_count + 1
				end
				pool.extend (al_c)
			end
		end

feature {NONE} -- Logs

	write_logs
			-- Save the three CSV files.
		do
			save (log_prefix + "_paint.csv", "wall_s,clock_src_s,expected,decoded_index,barcode,paint_ms,decode_ms,queue%N" + paint_log)
			save (log_prefix + "_clock.csv", "wall_s,clock_src_s,heard_frames,gc_full_cycles,gc_incremental_cycles%N" + clock_log)
			save (log_prefix + "_decode.csv", "index,decode_ms%N" + decode_log)
		end

	save (a_path, a_text: STRING_8)
		local
			l_file: PLAIN_TEXT_FILE
		do
			create l_file.make_create_read_write (a_path)
			l_file.put_string (a_text)
			l_file.close
		end

feature {NONE} -- State

	Window_x: INTEGER = 40
	Window_y: INTEGER = 60
	Pool_size: INTEGER = 12
	Ahead: INTEGER = 8
			-- Frames decoded ahead of the clock.

	media_path: STRING_8
		attribute
			create Result.make_empty
		end

	log_prefix: STRING_8

	speed: REAL_64
	seconds: REAL_64

	native: S5_NATIVE
	memory: MEMORY
	reader: S5_VIDEO_READER
	audio: S5_AUDIO

	queue: ARRAYED_LIST [S5_FRAME]
	pool: ARRAYED_LIST [S5_FRAME]

	paint_log, clock_log, decode_log: STRING_8

	last_painted: INTEGER
			-- Index of the last frame painted (starts at 0, and frame 0 is painted as a new one).

	paint_count: INTEGER

	next_source_frame: INTEGER

end
