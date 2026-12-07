note
	description: "[
		One command from the window to the audio worker, copied out of the control object so
		the worker holds its own object (no reference into another processor's region survives).
	]"
	author: "Larry Rix"

class
	DRUMS_COMMAND

create
	make

feature {NONE} -- Initialization

	make (a_kind: INTEGER; a_text: READABLE_STRING_GENERAL; a_first, a_second: REAL_64; a_number: INTEGER; a_flag: BOOLEAN)
			-- A command of `a_kind' (a DRUMS_PLAYER_CONTROL constant) with its payload.
		require
			kind_valid: a_kind >= {DRUMS_PLAYER_CONTROL}.Command_load and a_kind <= {DRUMS_PLAYER_CONTROL}.Command_set_drums_mode
		do
			kind := a_kind
			create text.make_from_string (a_text.to_string_32)
			first := a_first
			second := a_second
			number := a_number
			flag := a_flag
		ensure
			kind_set: kind = a_kind
		end

feature -- Access

	kind: INTEGER
			-- Which command.

	text: STRING_32
			-- The path of a load.

	first, second: REAL_64
			-- Seconds (seek, loop start and end) or the tempo of a count-in.

	number: INTEGER
			-- Percent (set_speed), beats (set_count_in) or buckets (set_peak_buckets).

	flag: BOOLEAN
			-- Count in before each pass (set_count_in).

end
