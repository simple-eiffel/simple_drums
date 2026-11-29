note
	description: "[
		Spike S8: render songs at several speeds with simple_stretch (pitch kept), for
		the transcription-at-speed test. Usage:
		  s8_speed <list_file> <out_dir> <speed> [<speed> ...]
		Each line of <list_file> is a WAV or MP3 path. Each song is loaded as the app
		loads it (DRUMS_SONG: decoded and analyzed once), then written once per speed to
		<out_dir>/<name>__s<speed x 100>.wav as 32-bit float.
	]"
	author: "Larry Rix"

class
	S8_APP

create
	make

feature {NONE} -- Initialization

	make
			-- Read the arguments and render every listed song at every speed.
		local
			l_args: ARGUMENTS_32
			l_list: PLAIN_TEXT_FILE
			l_line: STRING_32
			i: INTEGER
		do
			create l_args
			create speeds.make (5)
			create out_dir.make_empty
			if l_args.argument_count < 3 then
				io.put_string ("usage: s8_speed <list_file> <out_dir> <speed> [<speed> ...]%N")
			else
				out_dir := l_args.argument (2)
				from i := 3 until i > l_args.argument_count loop
					speeds.extend (l_args.argument (i).to_real_64)
					i := i + 1
				end
				create l_list.make_with_name (l_args.argument (1))
				l_list.open_read
				from
				until
					l_list.end_of_file
				loop
					l_list.read_line
					create l_line.make_from_string (l_list.last_string)
					l_line.adjust
					if not l_line.is_empty then
						render_song (l_line)
					end
				end
				l_list.close
				io.put_string ("done: " + rendered.out + " files, " + failed.out + " failed%N")
			end
		end

feature -- Access

	speeds: ARRAYED_LIST [REAL_64]
			-- Speeds to render, as given.

	out_dir: STRING_32
			-- Folder the WAV files go to.

	rendered: INTEGER
			-- Files written.

	failed: INTEGER
			-- Songs or files that failed.

feature {NONE} -- Implementation

	render_song (a_path: STRING_32)
			-- Load `a_path' and write it at each of `speeds'.
		require
			path_given: not a_path.is_empty
		local
			l_song: DRUMS_SONG
			l_offline: STRETCH_OFFLINE
			l_wav: S8_WAV
			l_result: STRETCH_SOURCE
			l_name: STRING_32
		do
			create l_song.make
			l_song.load (a_path)
			if l_song.is_loaded then
				create l_offline
				create l_wav
				across speeds as ic_speed loop
					l_result := l_offline.stretch (l_song.source, ic_speed.item)
					l_name := out_dir + "/" + stem_of (a_path) + "__s" + speed_tag (ic_speed.item) + ".wav"
					l_wav.write (l_result, l_name)
					if l_wav.last_ok then
						rendered := rendered + 1
						io.put_string ("wrote " + l_name.to_string_8 + " frames " + l_result.frames.out
							+ " (source " + l_song.source.frames.out + ")%N")
					else
						failed := failed + 1
						io.put_string ("FAILED to write " + l_name.to_string_8 + "%N")
					end
				end
			else
				failed := failed + 1
				io.put_string ("FAILED to load " + a_path.to_string_8 + ": " + l_song.last_error.to_string_8 + "%N")
			end
		end

	stem_of (a_path: STRING_32): STRING_32
			-- File name of `a_path' without folder or extension.
		local
			l_start, l_dot: INTEGER
		do
			l_start := (a_path.last_index_of ('/', a_path.count)).max (a_path.last_index_of ('\', a_path.count)) + 1
			Result := a_path.substring (l_start, a_path.count)
			l_dot := Result.last_index_of ('.', Result.count)
			if l_dot > 1 then
				Result := Result.substring (1, l_dot - 1)
			end
		end

	speed_tag (a_speed: REAL_64): STRING
			-- `a_speed' times 100, three digits: 0.5 gives "050".
		do
			Result := (a_speed * 100.0).rounded.out
			from until Result.count >= 3 loop
				Result.prepend_character ('0')
			end
		ensure
			three_or_more: Result.count >= 3
		end

end
