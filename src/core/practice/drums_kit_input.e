note
	description: "[
		Hits from the kit (step 4c): the note-on messages a MIDI_INPUT took, each made a played
		hit with its drum (through a DRUM_KEY_MAP, for Larry's kit the Nitro Max map) and its song time
		(through a DRUMS_PLAY_CLOCK). Note offs, controllers (the hi-hat pedal's position),
		keys the map does not know, and hits before the clock is ready are left out.
	]"
	author: "Larry Rix"

class
	DRUMS_KIT_INPUT

create
	make

feature {NONE} -- Initialization

	make (a_map: DRUM_KEY_MAP)
			-- Read keys through `a_map'.
		do
			map := a_map
			create last_hits.make (0)
		ensure
			map_set: map = a_map
		end

feature -- Access

	map: DRUM_KEY_MAP
			-- Keys to drums.

	last_hits: DRUMS_HIT_LIST
			-- The hits the last `take' found, in time order.

	skipped_count: INTEGER
			-- Note ons left out by the last `take' (a key the map does not know, the clock not ready, a time before 0).

feature -- Basic operations

	take (a_messages: LIST [MIDI_INPUT_MESSAGE]; a_clock: DRUMS_PLAY_CLOCK)
			-- The hits in `a_messages', placed by `a_clock'.
		local
			l_seconds: REAL_64
			l_voice: INTEGER
		do
			create last_hits.make (a_messages.count)
			skipped_count := 0
			across a_messages as ic loop
				if ic.is_note_on then
					l_voice := map.voice (ic.key)
					if l_voice /= {DRUM_VOICE}.Other and a_clock.is_ready then
						l_seconds := a_clock.song_seconds (ic.time)
						if last_hits.is_valid_hit (l_seconds, l_voice, ic.velocity) then
							last_hits.extend (l_seconds, l_voice, ic.velocity)
						else
							skipped_count := skipped_count + 1
						end
					else
						skipped_count := skipped_count + 1
					end
				end
			end
		ensure
			not_more_than_given: last_hits.count + skipped_count <= a_messages.count
		end

	set_map (a_map: DRUM_KEY_MAP)
			-- Read keys through `a_map' from now on.
		do
			map := a_map
		ensure
			set: map = a_map
		end

end
