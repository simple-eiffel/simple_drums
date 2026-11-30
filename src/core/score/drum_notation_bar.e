note
	description: "One bar of drum notation: the score's bar and its beats"
	author: "Larry Rix"

class
	DRUM_NOTATION_BAR

create
	make

feature {NONE} -- Initialization

	make (a_bar: DRUM_BAR)
			-- An empty written-out `a_bar'.
		do
			bar := a_bar
			create beats.make (4)
		ensure
			bar_set: bar = a_bar
		end

feature -- Access

	bar: DRUM_BAR
			-- The score's bar.

	beats: ARRAYED_LIST [DRUM_NOTATION_BEAT]
			-- Its beats in order.

	length_in_sixteenths: INTEGER
			-- How long it is.
		do
			across beats as ic loop
				Result := Result + ic.length_in_sixteenths
			end
		end

end
