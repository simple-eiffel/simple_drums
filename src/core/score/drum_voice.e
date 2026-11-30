note
	description: "[
		The pieces of a drum kit a hit can land on, as numbers 1 to `Count', with their names.
		The order is the lane order from top to bottom: cymbals, hi-hat, toms, snare, kick.
		Four toms, as on Larry's kit (2026-11-29): two rack toms and two floor toms, high to low.
		Rimshots and edges play the voice of their drum; the source key is kept on the hit.
	]"
	author: "Larry Rix"

class
	DRUM_VOICE

feature -- Voices

	Crash: INTEGER = 1
	China: INTEGER = 2
	Splash: INTEGER = 3
	Ride: INTEGER = 4
	Ride_bell: INTEGER = 5
	Hi_hat_open: INTEGER = 6
	Hi_hat_closed: INTEGER = 7
	Hi_hat_pedal: INTEGER = 8
	Rack_tom_1: INTEGER = 9
	Rack_tom_2: INTEGER = 10
	Floor_tom_1: INTEGER = 11
	Floor_tom_2: INTEGER = 12
	Snare: INTEGER = 13
	Side_stick: INTEGER = 14
	Kick: INTEGER = 15
	Cowbell: INTEGER = 16
	Tambourine: INTEGER = 17
	Clap: INTEGER = 18
	Other: INTEGER = 19

	Count: INTEGER = 19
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
			Result := <<"Crash", "China", "Splash", "Ride", "Ride bell", "Hi-hat open", "Hi-hat closed",
				"Hi-hat pedal", "Rack tom 1", "Rack tom 2", "Floor tom 1", "Floor tom 2", "Snare", "Side stick", "Kick",
				"Cowbell", "Tambourine", "Clap", "Other">>
		ensure
			one_each: Result.count = Count
		end

end
