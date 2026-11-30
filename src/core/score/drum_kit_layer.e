note
	description: "One velocity layer of a kit voice: the velocity it was recorded at and its round robins"
	author: "Larry Rix"

class
	DRUM_KIT_LAYER

create
	make

feature {NONE} -- Initialization

	make (a_velocity: INTEGER)
			-- An empty layer recorded at `a_velocity'.
		require
			velocity_range: a_velocity >= 1 and a_velocity <= 127
		do
			velocity := a_velocity
			create samples.make (4)
		ensure
			velocity_set: velocity = a_velocity
			empty: samples.is_empty
		end

feature -- Access

	velocity: INTEGER
			-- The velocity it was recorded at.

	samples: ARRAYED_LIST [AUDIO_BUFFER]
			-- Its round robins: 16-bit stereo recordings of the same hit.

feature -- Element change

	extend (a_sample: AUDIO_BUFFER)
			-- Add a round robin.
		require
			stereo_16_bit: a_sample.channels = 2 and a_sample.bits_per_sample = 16
		do
			samples.extend (a_sample)
		ensure
			one_more: samples.count = old samples.count + 1
		end

invariant
	velocity_range: velocity >= 1 and velocity <= 127

end
