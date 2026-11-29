note
	description: "[
		The pieces of a drum kit a hit can land on, as numbers 1 to `Count', with their names.
		The order is the lane order from top to bottom: cymbals, hi-hat, toms, snare, kick.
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
	High_tom: INTEGER = 9
	Mid_tom: INTEGER = 10
	Floor_tom: INTEGER = 11
	Snare: INTEGER = 12
	Side_stick: INTEGER = 13
	Kick: INTEGER = 14
	Cowbell: INTEGER = 15
	Tambourine: INTEGER = 16
	Clap: INTEGER = 17
	Other: INTEGER = 18

	Count: INTEGER = 18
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
			Result := a_voice >= High_tom and a_voice <= Floor_tom
		end

feature {NONE} -- Implementation

	names: ARRAY [STRING_8]
			-- The names in voice order.
		once
			Result := <<"Crash", "China", "Splash", "Ride", "Ride bell", "Hi-hat open", "Hi-hat closed",
				"Hi-hat pedal", "High tom", "Mid tom", "Floor tom", "Snare", "Side stick", "Kick",
				"Cowbell", "Tambourine", "Clap", "Other">>
		ensure
			one_each: Result.count = Count
		end

end
