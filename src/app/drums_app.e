note
	description: "[
		simple_drums, the practice player: the program's root. Opens the window and runs the
		event loop until it closes.

		  simple_drums [<song>]                       open <song> at the start
		  simple_drums --snapshot <png> <song> [<seconds> [<loop_seconds> [<speed_percent> [<frames_folder>]]]]
		      open <song>, loop from a quarter of the way in (<loop_seconds> long, default 15 percent
		      of the song) at <speed_percent> (default 100) with the count-in, play for <seconds>
		      (default 3), save the waveform view as <png> and the player's numbers beside it, quit;
		      with <frames_folder>, every drawn view too, as PNGs and an ffmpeg concat list
	]"
	author: "Larry Rix"

class
	DRUMS_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
			-- Read the arguments, open the window, run.
		local
			l_app: GUI_APPLICATION
			l_window: DRUMS_WINDOW
			l_seconds, l_loop: REAL_64
			l_speed: INTEGER
		do
			create l_app.make ("simple_drums", "org.simple-eiffel.drums")
			if not l_app.is_available then
				io.error.put_string ("simple_drums: no display is available%N")
			else
				create l_window.make (l_app)
				if argument_count >= 3 and then argument (1).same_string ("--snapshot") then
					l_seconds := 3.0
					if argument_count >= 4 and then argument (4).is_real_64 then
						l_seconds := argument (4).to_real_64
					end
					if argument_count >= 5 and then argument (5).is_real_64 then
						l_loop := argument (5).to_real_64
					end
					l_speed := 100
					if argument_count >= 6 and then argument (6).is_integer then
						l_speed := argument (6).to_integer
					end
					if l_seconds > 0.0 and l_loop >= 0.0 and l_window.state.is_valid_speed (l_speed) then
						l_window.start_snapshot (argument (2), l_seconds, l_loop, l_speed)
					else
						l_window.start_snapshot (argument (2), 3.0, 0.0, 100)
					end
					if argument_count >= 7 then
						l_window.record_frames (argument (7))
					end
					l_window.open_song (argument (3))
				elseif argument_count >= 1 then
					l_window.open_song (argument (1))
				end
				l_window.show
				l_app.run
			end
		end

end
