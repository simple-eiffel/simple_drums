note
	description: "[
		Which drum each MIDI key plays. General MIDI's six toms fold onto four (50 and 48 rack
		tom 1, 47 and 45 rack tom 2, 43 floor tom 1, 41 floor tom 2). Two maps come built in:
		General MIDI (keys 35 to 81)
		and Roland V-Drums (as recorded in the Groove MIDI Dataset with a TD-11: the hi-hat
		edges on 22 and 26, the floor tom's rim on 58, the crash edges on 55 and 52). A key
		outside the map plays `{DRUM_VOICE}.Other'. Any key can be changed with `set'.
		A third is Alesis Nitro Max, Larry's kit.
	]"
	author: "Larry Rix"

class
	DRUM_KEY_MAP

inherit
	DRUM_VOICE

create
	make_general_midi, make_roland_td, make_alesis_nitro_max

feature {NONE} -- Initialization

	make_general_midi
			-- The General MIDI Level 1 percussion map.
		do
			name := "General MIDI"
			create voices.make_filled (Other, 0, 127)
			put_keys (<<35, 36>>, Kick)
			put_keys (<<37>>, Side_stick)
			put_keys (<<38, 40>>, Snare)
			put_keys (<<39>>, Clap)
			put_keys (<<41>>, Floor_tom_2)
			put_keys (<<43>>, Floor_tom_1)
			put_keys (<<42>>, Hi_hat_closed)
			put_keys (<<44>>, Hi_hat_pedal)
			put_keys (<<45, 47>>, Rack_tom_2)
			put_keys (<<46>>, Hi_hat_open)
			put_keys (<<48, 50>>, Rack_tom_1)
			put_keys (<<49>>, Crash)
			put_keys (<<57>>, Crash_2)
			put_keys (<<51, 59>>, Ride)
			put_keys (<<52>>, China)
			put_keys (<<53>>, Ride_bell)
			put_keys (<<54>>, Tambourine)
			put_keys (<<55>>, Splash)
			put_keys (<<56>>, Cowbell)
		ensure
			named: name.same_string ("General MIDI")
		end

	make_roland_td
			-- Roland V-Drums: General MIDI, except the keys the TD modules use for edges
			-- and rims (magenta.tensorflow.org/datasets/groove, read 2026-11-29).
		do
			make_general_midi
			name := "Roland V-Drums"
			put_keys (<<22>>, Hi_hat_closed)
			put_keys (<<26>>, Hi_hat_open)
			put_keys (<<58>>, Floor_tom_1)
			put_keys (<<55>>, Crash)
			put_keys (<<52>>, Crash_2)
		ensure
			named: name.same_string ("Roland V-Drums")
		end

	make_alesis_nitro_max
			-- Alesis Nitro Max (Larry's kit): General MIDI, except the tom 3 rim on 58, the tom 4 rim
			-- on 39, the half-open hi-hat on 23 and the foot splash on 21 (Nitro Max Drum Module User
			-- Guide, 5.2 Pad MIDI Note Numbers, read 2026-11-29).
		do
			make_general_midi
			name := "Alesis Nitro Max"
			put_keys (<<58>>, Floor_tom_1)
			put_keys (<<39>>, Floor_tom_2)
			put_keys (<<23>>, Hi_hat_open)
			put_keys (<<21>>, Hi_hat_pedal)
		ensure
			named: name.same_string ("Alesis Nitro Max")
		end

feature -- Access

	name: STRING_8
			-- Which map this is.

	voice (a_key: INTEGER): INTEGER
			-- The voice key `a_key' plays.
		require
			key_range: a_key >= 0 and a_key <= 127
		do
			Result := voices [a_key]
		ensure
			valid: is_valid (Result)
		end

feature -- Element change

	set (a_key, a_voice: INTEGER)
			-- Make `a_key' play `a_voice'.
		require
			key_range: a_key >= 0 and a_key <= 127
			valid_voice: is_valid (a_voice)
		do
			voices [a_key] := a_voice
		ensure
			set: voice (a_key) = a_voice
		end

feature {NONE} -- Implementation

	voices: ARRAY [INTEGER]
			-- The voice of each key, 0 to 127.

	put_keys (a_keys: ARRAY [INTEGER]; a_voice: INTEGER)
			-- Make every key of `a_keys' play `a_voice'.
		do
			across a_keys as ic loop
				voices [ic] := a_voice
			end
		end

invariant
	all_keys: voices.lower = 0 and voices.upper = 127

end
