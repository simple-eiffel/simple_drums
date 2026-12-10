note
	description: "[
		One graded pass, as kept in the practice history (step 4a): when (seconds since 1970, UTC),
		the stretch of the song, the speed, the score and its counts.
	]"
	author: "Larry Rix"

class
	DRUMS_PASS_RECORD

create
	make,
	make_from_grader

feature {NONE} -- Initialization

	make (a_when: INTEGER_64; a_from, a_to: REAL_64; a_speed, a_score, a_good, a_fair, a_missed, a_extra: INTEGER)
			-- A pass with these values.
		require
			valid: is_valid (a_when, a_from, a_to, a_speed, a_score, a_good, a_fair, a_missed, a_extra)
		do
			when_played := a_when
			from_seconds := a_from
			to_seconds := a_to
			speed_percent := a_speed
			score_percent := a_score
			good_count := a_good
			fair_count := a_fair
			missed_count := a_missed
			extra_count := a_extra
		ensure
			when_set: when_played = a_when
			range_set: from_seconds = a_from and to_seconds = a_to
			speed_set: speed_percent = a_speed
			score_set: score_percent = a_score
			counts_set: good_count = a_good and fair_count = a_fair and missed_count = a_missed and extra_count = a_extra
		end

	make_from_grader (a_grader: DRUMS_GRADER; a_when: INTEGER_64)
			-- The pass `a_grader' graded, played at `a_when'.
		require
			when_not_negative: a_when >= 0
		do
			make (a_when, a_grader.from_seconds, a_grader.to_seconds, a_grader.speed_percent, a_grader.score_percent,
				a_grader.good_count, a_grader.fair_count, a_grader.missed_count, a_grader.extra_count)
		ensure
			score_kept: score_percent = a_grader.score_percent
		end

feature -- Access

	when_played: INTEGER_64
			-- Seconds since 1970, UTC.

	from_seconds, to_seconds: REAL_64
			-- The stretch of the song.

	speed_percent, score_percent: INTEGER
			-- How fast, and how well.

	good_count, fair_count, missed_count, extra_count: INTEGER
			-- The counts behind the score.

feature -- Status report

	is_valid (a_when: INTEGER_64; a_from, a_to: REAL_64; a_speed, a_score, a_good, a_fair, a_missed, a_extra: INTEGER): BOOLEAN
			-- Do these values make a pass?
		do
			Result := a_when >= 0 and a_from >= 0.0 and a_to > a_from
				and (create {PRACTICE_STATE}.make (1.0)).is_valid_speed (a_speed)
				and a_score >= 0 and a_score <= 100
				and a_good >= 0 and a_fair >= 0 and a_missed >= 0 and a_extra >= 0
		end

invariant
	valid: is_valid (when_played, from_seconds, to_seconds, speed_percent, score_percent, good_count, fair_count, missed_count, extra_count)

end
