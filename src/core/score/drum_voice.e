note
	description: "[
		The pieces of a drum kit a hit can land on, as numbers 1 to `Count', with their names.
		The order is the lane order from top to bottom: cymbals, hi-hat, toms, snare, kick.
		Four toms and two crashes, as on Larry's kit (2026-11-29): two rack toms and two floor toms,
		high to low; crash 1 at his left, crash 2 at his right.
		Rimshots and edges play the voice of their drum; the source key is kept on the hit.
	]"
	author: "Larry Rix"

class
	DRUM_VOICE

feature -- Voices

	Crash: INTEGER = 1
	Crash_2: INTEGER = 2
	China: INTEGER = 3
	Splash: INTEGER = 4
	Ride: INTEGER = 5
	Ride_bell: INTEGER = 6
	Hi_hat_open: INTEGER = 7
	Hi_hat_closed: INTEGER = 8
	Hi_hat_pedal: INTEGER = 9
	Rack_tom_1: INTEGER = 10
	Rack_tom_2: INTEGER = 11
	Floor_tom_1: INTEGER = 12
	Floor_tom_2: INTEGER = 13
	Snare: INTEGER = 14
	Side_stick: INTEGER = 15
	Kick: INTEGER = 16
	Cowbell: INTEGER = 17
	Tambourine: INTEGER = 18
	Clap: INTEGER = 19
	Other: INTEGER = 20

	Count: INTEGER = 20
			-- How many voices.

feature -- Access

	voice_name (a_voice: INTEGER): STRING_8
			-- What `a_voice' is called.
		require
			valid: is_valid (a_voice)
		do
			Result := names [a_voice]
		ensure
			not_empty: not Result.is_empty
		end

	fallback (a_voice: INTEGER): INTEGER
			-- The voice to play instead when a kit has no `a_voice' (0 when there is none).
		require
			valid: is_valid (a_voice)
		do
			inspect a_voice
			when Crash_2, China, Splash then Result := Crash
			when Ride_bell, Cowbell then Result := Ride
			when Hi_hat_pedal, Tambourine then Result := Hi_hat_closed
			when Side_stick, Clap then Result := Snare
			when Floor_tom_2 then Result := Floor_tom_1
			when Rack_tom_2 then Result := Rack_tom_1
			else
				Result := 0
			end
		ensure
			found_or_zero: Result = 0 or is_valid (Result)
			not_itself: Result /= a_voice
		end

	voice_named (a_name: READABLE_STRING_GENERAL): INTEGER
			-- The voice called `a_name' (any case), 0 when none is.
		local
			i: INTEGER
		do
			from i := 1 until i > Count or Result > 0 loop
				if names [i].is_case_insensitive_equal (a_name.to_string_8) then
					Result := i
				end
				i := i + 1
			end
		ensure
			found_or_zero: Result = 0 or is_valid (Result)
		end

	staff_step (a_voice: INTEGER): INTEGER
			-- Where `a_voice' sits on the five-line percussion staff: steps above the middle line
			-- (B4 = 0; lines at -4, -2, 0, 2, 4). Crashes G5 above the staff, hi-hat F5... kick F4,
			-- hi-hat pedal D4 below.
		do
			inspect a_voice
			when Crash, Crash_2, China, Splash then Result := 6
			when Hi_hat_open, Hi_hat_closed then Result := 5
			when Ride, Ride_bell then Result := 4
			when Rack_tom_1 then Result := 3
			when Rack_tom_2 then Result := 2
			when Snare, Side_stick, Clap then Result := 1
			when Floor_tom_1 then Result := -1
			when Floor_tom_2 then Result := -2
			when Kick then Result := -3
			when Hi_hat_pedal then Result := -5
			when Cowbell, Tambourine then Result := 7
			else Result := 1
			end
		end

	general_midi_key (a_voice: INTEGER): INTEGER
			-- The General MIDI percussion key for `a_voice' (the one the General MIDI map reads back
			-- as `a_voice').
		require
			valid: is_valid (a_voice)
		do
			inspect a_voice
			when Crash then Result := 49
			when Crash_2 then Result := 57
			when China then Result := 52
			when Splash then Result := 55
			when Ride then Result := 51
			when Ride_bell then Result := 53
			when Hi_hat_open then Result := 46
			when Hi_hat_closed then Result := 42
			when Hi_hat_pedal then Result := 44
			when Rack_tom_1 then Result := 48
			when Rack_tom_2 then Result := 45
			when Floor_tom_1 then Result := 43
			when Floor_tom_2 then Result := 41
			when Snare then Result := 38
			when Side_stick then Result := 37
			when Kick then Result := 36
			when Cowbell then Result := 56
			when Tambourine then Result := 54
			when Clap then Result := 39
			else Result := 75
			end
		ensure
			a_key: Result >= 0 and Result <= 127
		end

feature -- Status report

	is_valid (a_voice: INTEGER): BOOLEAN
			-- Is `a_voice' one of the voices?
		do
			Result := a_voice >= 1 and a_voice <= Count
		end

	is_foot (a_voice: INTEGER): BOOLEAN
			-- Is `a_voice' played with a foot?
		do
			Result := a_voice = Kick or a_voice = Hi_hat_pedal
		end

	is_cymbal (a_voice: INTEGER): BOOLEAN
			-- Is `a_voice' a cymbal (hi-hat included), drawn with an x notehead?
		do
			Result := a_voice >= Crash and a_voice <= Hi_hat_pedal
		end

	is_tom (a_voice: INTEGER): BOOLEAN
			-- Is `a_voice' a tom?
		do
			Result := a_voice >= Rack_tom_1 and a_voice <= Floor_tom_2
		end

feature {NONE} -- Implementation

	names: ARRAY [STRING_8]
			-- The names in voice order.
		once
			Result := <<"Crash", "Crash 2", "China", "Splash", "Ride", "Ride bell", "Hi-hat open", "Hi-hat closed",
				"Hi-hat pedal", "Rack tom 1", "Rack tom 2", "Floor tom 1", "Floor tom 2", "Snare", "Side stick", "Kick",
				"Cowbell", "Tambourine", "Clap", "Other">>
		ensure
			one_each: Result.count = Count
		end

end
