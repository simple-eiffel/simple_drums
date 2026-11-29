note
	description: "One hit of a drum part: when (tick and seconds), which drum, how hard, and the key it came from"
	author: "Larry Rix"

class
	DRUM_HIT

create
	make

feature {NONE} -- Initialization

	make (a_tick: INTEGER_64; a_seconds: REAL_64; a_voice, a_velocity, a_key: INTEGER)
			-- A hit on `a_voice' at `a_tick' (`a_seconds'), `a_velocity' hard, from MIDI key
			-- `a_key' (0 when it did not come from MIDI).
		require
			tick_not_negative: a_tick >= 0
			seconds_not_negative: a_seconds >= 0.0
			valid_voice: (create {DRUM_VOICE}).is_valid (a_voice)
			velocity_range: a_velocity >= 1 and a_velocity <= 127
			key_range: a_key >= 0 and a_key <= 127
		do
			tick := a_tick
			seconds := a_seconds
			voice := a_voice
			velocity := a_velocity
			key := a_key
		ensure
			tick_set: tick = a_tick
			seconds_set: seconds = a_seconds
			voice_set: voice = a_voice
			velocity_set: velocity = a_velocity
			key_set: key = a_key
		end

feature -- Access

	tick: INTEGER_64
			-- Where, in score ticks.

	seconds: REAL_64
			-- When, in seconds from the start.

	voice: INTEGER
			-- Which drum ({DRUM_VOICE}).

	velocity: INTEGER
			-- How hard, 1 to 127.

	key: INTEGER
			-- The MIDI key it came from (0 when none).

invariant
	velocity_range: velocity >= 1 and velocity <= 127
	tick_not_negative: tick >= 0

end
