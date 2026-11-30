note
	description: "[
		A recorded drum kit for playing scores (step 2e): for each voice, layers of 16-bit stereo
		samples recorded at rising velocities, each layer with its round robins (the same hit
		recorded again). Read from a folder holding kit.txt and the WAV files it names, as
		tools/kit_builder/build_kit.py writes them:

			simple_drums kit 1
			name <kit name>
			credit <author, URL, license>
			rate <samples a second>
			voice <DRUM_VOICE name>
			layer <velocity> <file> <file> ...      (quietest first)
			alias <DRUM_VOICE name>|<DRUM_VOICE name>   (the first plays the second's samples)
	]"
	author: "Larry Rix"

class
	DRUM_KIT

inherit
	DRUM_VOICE

create
	make_from_folder

feature {NONE} -- Initialization

	make_from_folder (a_folder: READABLE_STRING_GENERAL)
			-- Read the kit in `a_folder'; `has_error' tells whether it worked.
		require
			folder_given: not a_folder.is_empty
		local
			l_file: PLAIN_TEXT_FILE
			l_path: PATH
			l_line: STRING_8
			l_number, l_voice, l_bar, l_target: INTEGER
			l_words: LIST [STRING_8]
			l_aliases: ARRAYED_LIST [TUPLE [from_voice, to_voice: INTEGER]]
		do
			name := ""
			credit := ""
			last_error := ""
			create layers.make_filled (Void, 1, Count)
			create l_aliases.make (4)
			create l_path.make_from_string (a_folder)
			folder := l_path
			create l_file.make_with_path (l_path.extended ("kit.txt"))
			if not l_file.exists or else not l_file.is_readable then
				fail ({STRING_32} "No kit.txt in " + l_path.name)
			else
				l_file.open_read
				from until l_file.end_of_file or has_error loop
					l_file.read_line
					l_line := l_file.last_string.twin
					l_line.adjust
					l_number := l_number + 1
					if l_number = 1 then
						if not l_line.same_string ("simple_drums kit 1") then
							fail ({STRING_32} "Not a simple_drums kit (the first line is not %"simple_drums kit 1%"): " + l_path.name)
						end
					elseif l_line.is_empty or else l_line [1] = '#' then
							-- Nothing.
					elseif l_line.starts_with ("name ") then
						name := l_line.substring (6, l_line.count).to_string_32
					elseif l_line.starts_with ("credit ") then
						credit := l_line.substring (8, l_line.count).to_string_32
					elseif l_line.starts_with ("rate ") then
						if l_line.substring (6, l_line.count).is_integer then
							sample_rate := l_line.substring (6, l_line.count).to_integer
						end
						if sample_rate < 8000 or sample_rate > 192000 then
							fail ("kit.txt line " + l_number.out + ": the rate is not 8000 to 192000")
						end
					elseif l_line.starts_with ("voice ") then
						l_voice := voice_named (l_line.substring (7, l_line.count))
						if l_voice = 0 then
							fail ("kit.txt line " + l_number.out + ": no voice called " + l_line.substring (7, l_line.count))
						else
							layers [l_voice] := create {ARRAYED_LIST [DRUM_KIT_LAYER]}.make (6)
						end
					elseif l_line.starts_with ("layer ") then
						l_words := l_line.split (' ')
						if l_voice = 0 or sample_rate = 0 then
							fail ("kit.txt line " + l_number.out + ": a layer before its voice or the rate")
						elseif l_words.count < 3 or else not l_words [2].is_integer then
							fail ("kit.txt line " + l_number.out + ": a layer needs a velocity and at least one file")
						else
							read_layer (l_voice, l_words, l_number)
						end
					elseif l_line.starts_with ("alias ") then
						l_bar := l_line.index_of ('|', 7)
						if l_bar > 7 then
							l_voice := voice_named (l_line.substring (7, l_bar - 1))
							l_target := voice_named (l_line.substring (l_bar + 1, l_line.count))
						end
						if l_bar <= 7 or l_voice = 0 or l_target = 0 then
							fail ("kit.txt line " + l_number.out + ": an alias needs two voice names joined by |")
						else
							l_aliases.extend ([l_voice, l_target])
						end
						l_voice := 0
					else
						fail ("kit.txt line " + l_number.out + ": not understood: " + l_line)
					end
				end
				l_file.close
				if not has_error and sample_rate = 0 then
					fail ("kit.txt has no rate")
				end
				across l_aliases as ic loop
					if layers [ic.from_voice] = Void then
						layers [ic.from_voice] := layers [ic.to_voice]
					end
				end
					-- Voices still missing play their nearest voice the kit has
				across 1 |..| Count as ic loop
					if layers [ic] = Void and then fallback (ic) > 0 then
						layers [ic] := layers [fallback (ic)]
					end
				end
			end
		ensure
			rate_when_read: not has_error implies sample_rate > 0
		end

feature -- Access

	name: STRING_32
			-- What the kit is called.

	credit: STRING_32
			-- Who recorded it, where it comes from, its license.

	sample_rate: INTEGER
			-- Samples a second of every sample.

	folder: PATH
			-- Where it was read from.

	last_error: STRING_32
			-- Why reading failed, empty when it worked.

	layer_count (a_voice: INTEGER): INTEGER
			-- How many velocity layers `a_voice' has.
		require
			valid: is_valid (a_voice)
		do
			if attached layers [a_voice] as al_layers then
				Result := al_layers.count
			end
		end

	layer (a_voice, i: INTEGER): DRUM_KIT_LAYER
			-- The `i'-th layer of `a_voice', quietest first.
		require
			valid: is_valid (a_voice)
			valid_index: i >= 1 and i <= layer_count (a_voice)
		do
			check attached layers [a_voice] as al_layers then
				Result := al_layers [i]
			end
		end

	layer_for (a_voice, a_velocity: INTEGER): INTEGER
			-- The layer to play `a_voice' at `a_velocity': the quietest recorded at or above it,
			-- or the loudest.
		require
			has_it: has_voice (a_voice)
			velocity_range: a_velocity >= 1 and a_velocity <= 127
		do
			from Result := 1 until Result = layer_count (a_voice) or else layer (a_voice, Result).velocity >= a_velocity loop
				Result := Result + 1
			end
		ensure
			valid: Result >= 1 and Result <= layer_count (a_voice)
		end

	frame_total: INTEGER_64
			-- Frames in all the samples (each layer counted once, even when aliased).
		local
			l_seen: ARRAYED_LIST [ARRAYED_LIST [DRUM_KIT_LAYER]]
		do
			create l_seen.make (Count)
			across layers as ic loop
				if attached ic as al_layers and then not l_seen.has (al_layers) then
					l_seen.extend (al_layers)
					across al_layers as ic_layer loop
						across ic_layer.samples as ic_sample loop
							Result := Result + ic_sample.frame_count
						end
					end
				end
			end
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did reading fail?
		do
			Result := not last_error.is_empty
		end

	has_voice (a_voice: INTEGER): BOOLEAN
			-- Can the kit play `a_voice' (itself or through an alias)?
		do
			Result := is_valid (a_voice) and then layer_count (a_voice) > 0
		end

feature {NONE} -- Implementation

	layers: ARRAY [detachable ARRAYED_LIST [DRUM_KIT_LAYER]]
			-- Each voice's layers, quietest first.

	read_layer (a_voice: INTEGER; a_words: LIST [STRING_8]; a_line: INTEGER)
			-- Read the files of a layer line into `a_voice'.
		require
			voice_started: attached layers [a_voice]
			rate_known: sample_rate > 0
		local
			l_layer: DRUM_KIT_LAYER
			l_sample: AUDIO_BUFFER
			i: INTEGER
		do
			create l_layer.make (a_words [2].to_integer.max (1).min (127))
			from i := 3 until i > a_words.count or has_error loop
				if not a_words [i].is_empty then
					create l_sample.make_from_wav (folder.extended (a_words [i]).name)
					if not l_sample.is_valid then
						fail ({STRING_32} "kit.txt line " + a_line.out + {STRING_32} ": cannot read " + a_words [i].to_string_32)
					elseif l_sample.channels /= 2 or l_sample.bits_per_sample /= 16 or l_sample.sample_rate /= sample_rate then
						fail ({STRING_32} "kit.txt line " + a_line.out + {STRING_32} ": " + a_words [i].to_string_32 + {STRING_32} " is not 16-bit stereo at " + sample_rate.out)
					elseif l_sample.frame_count > 0 then
						l_layer.extend (l_sample)
					end
				end
				i := i + 1
			end
			if not has_error and attached layers [a_voice] as al_layers then
				if l_layer.samples.is_empty then
					fail ("kit.txt line " + a_line.out + ": a layer with no samples")
				elseif not al_layers.is_empty and then al_layers.last.velocity >= l_layer.velocity then
					fail ("kit.txt line " + a_line.out + ": layers must go from quiet to loud")
				else
					al_layers.extend (l_layer)
				end
			end
		end

	fail (a_why: READABLE_STRING_GENERAL)
			-- Record `a_why' (the first reason is kept).
		do
			if last_error.is_empty then
				last_error := a_why.to_string_32
			end
		ensure
			failed: has_error
		end

invariant
	one_slot_per_voice: layers.lower = 1 and layers.upper = Count

end
