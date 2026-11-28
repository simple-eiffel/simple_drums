note
	description: "[
		The count-in click, synthesized: a short (20 millisecond) decaying burst, a higher and
		louder one for the accent on beat 1 and a lower one for the other beats. The two clicks are
		rendered once, as mono templates, for one sample rate. `mix_into' adds a click to a block of
		interleaved float32 frames at a frame offset (in C), so a click that straddles two blocks is
		mixed in two calls.
	]"
	author: "Larry Rix"

class
	DRUMS_CLICK

inherit
	DRUMS_KERNELS

create
	make

feature {NONE} -- Initialization

	make (a_rate, a_channels: INTEGER)
			-- Clicks for `a_rate' frames per second, mixed into `a_channels' channels.
		require
			rate_valid: a_rate >= 8000 and a_rate <= 192000
			channels_valid: a_channels >= 1 and a_channels <= 2
		do
			sample_rate := a_rate
			channels := a_channels
			click_frames := a_rate // 50
			create accent_template.make (click_frames * 4)
			create normal_template.make (click_frames * 4)
			render_click (accent_template.item, click_frames, a_rate, Accent_frequency, Accent_amplitude)
			render_click (normal_template.item, click_frames, a_rate, Normal_frequency, Normal_amplitude)
		ensure
			rate_set: sample_rate = a_rate
			channels_set: channels = a_channels
			twenty_milliseconds: click_frames * 50 = a_rate or click_frames = a_rate // 50
		end

feature -- Access

	sample_rate: INTEGER
			-- Frames per second.

	channels: INTEGER
			-- Channels of the blocks the click is mixed into.

	click_frames: INTEGER
			-- Frames in one click: 20 milliseconds.

	beat_interval (a_bpm, a_speed: REAL_64): INTEGER
			-- Frames between two beats of `a_bpm' beats per minute played at `a_speed' times the song's speed
			-- (60 / bpm / speed seconds, rounded to a whole frame).
		require
			bpm_valid: a_bpm >= 20.0 and a_bpm <= 400.0
			speed_valid: a_speed >= 0.25 and a_speed <= 2.0
		do
			Result := (60.0 / a_bpm / a_speed * sample_rate + 0.5).floor
		ensure
			longer_than_a_click: Result >= click_frames
		end

	click_sample (a_frame: INTEGER; a_accent: BOOLEAN): REAL_32
			-- Sample `a_frame' (0 based) of the accent or the normal click, for tests and for drawing.
		require
			frame_valid: a_frame >= 0 and a_frame < click_frames
		do
			if a_accent then
				Result := accent_template.read_real_32 (a_frame * 4)
			else
				Result := normal_template.read_real_32 (a_frame * 4)
			end
		end

feature -- Basic operations

	mix_into (a_target: POINTER; a_target_frames, a_offset: INTEGER; a_accent: BOOLEAN)
			-- Add a click to the `a_target_frames' interleaved frames at `a_target', its first sample on target frame
			-- `a_offset' (negative when it began in an earlier block). A click that does not touch the block adds nothing.
		require
			target_given: a_target /= default_pointer
			frames_positive: a_target_frames > 0
		do
			if a_offset < a_target_frames and a_offset + click_frames > 0 then
				if a_accent then
					mix_click (a_target, a_target_frames, channels, a_offset, accent_template.item, click_frames)
				else
					mix_click (a_target, a_target_frames, channels, a_offset, normal_template.item, click_frames)
				end
			end
		end

feature -- Constants

	Accent_frequency: REAL_64 = 1500.0
	Normal_frequency: REAL_64 = 1000.0
	Accent_amplitude: REAL_64 = 0.8
	Normal_amplitude: REAL_64 = 0.5

feature {NONE} -- Implementation

	accent_template, normal_template: MANAGED_POINTER
			-- The mono clicks, float32.

invariant
	templates_sized: accent_template.count = click_frames * 4 and normal_template.count = click_frames * 4
	click_not_empty: click_frames >= 1

end
