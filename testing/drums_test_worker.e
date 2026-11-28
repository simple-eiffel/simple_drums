note
	description: "[
		The audio worker with its output factory redefined: `new_sink' gives a DRUMS_MEMORY_SINK
		that records into a probe instead of opening the device. Everything else is the real worker.
	]"
	author: "Larry Rix"

class
	DRUMS_TEST_WORKER

inherit
	DRUMS_AUDIO_WORKER
		redefine
			new_sink, wall_clock
		end

create
	make

feature -- Setup

	attach_probe (a_probe: separate DRUMS_MEMORY_PROBE)
			-- Record into `a_probe'.
		do
			probe := a_probe
		ensure
			attached_probe: probe /= Void
		end

feature {NONE} -- Output

	probe: detachable separate DRUMS_MEMORY_PROBE
			-- Where the sink records.

	new_sink (a_rate, a_channels: INTEGER): detachable AUDIO_SINK
			-- A memory sink in the song's format.
		do
			if attached probe as al_probe then
				create {DRUMS_MEMORY_SINK} Result.make (al_probe, a_rate, a_channels)
			end
		end

	wall_clock: REAL_64
			-- The probe's fake wall clock when the test runs one, else the real one.
		do
			Result := now_seconds
			if attached probe as al_probe then
				Result := fake_or (al_probe, Result)
			end
		end

	fake_or (a_probe: separate DRUMS_MEMORY_PROBE; a_real: REAL_64): REAL_64
			-- The fake wall clock of the probe when it is set, else `a_real'.
		do
			Result := a_real
			if a_probe.is_wall_fake then
				Result := a_probe.wall
			end
		end

end
