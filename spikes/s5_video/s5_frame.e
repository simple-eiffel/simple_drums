note
	description: "Spike S5: one decoded video frame, top-down BGRA with alpha 255."

class
	S5_FRAME

create
	make

feature {NONE} -- Initialization

	make (a_width, a_height: INTEGER)
		require
			sized: a_width > 0 and a_height > 0
		do
			width := a_width
			height := a_height
			create pixels.make (a_width * a_height * 4)
		ensure
			sized: width = a_width and height = a_height
		end

feature -- Access

	pixels: MANAGED_POINTER
			-- width * height * 4 bytes.

	width, height: INTEGER

	index: INTEGER
			-- Source frame number, from the sample time at 30 frames per second.

	timestamp: REAL_64
			-- Sample time in seconds.

	decode_ms: REAL_64
			-- Milliseconds the source reader took to hand this frame over.

feature -- Element change

	set_stamp (a_index: INTEGER; a_timestamp, a_decode_ms: REAL_64)
		do
			index := a_index
			timestamp := a_timestamp
			decode_ms := a_decode_ms
		ensure
			set: index = a_index and timestamp = a_timestamp and decode_ms = a_decode_ms
		end

invariant
	pixels_sized: pixels.count = width * height * 4

end
