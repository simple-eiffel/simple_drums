note
	description: "[
		A copy of a text that lives on another processor. No reference may cross from one
		processor's region into another's, so a class that keeps a text (or a list of numbers, step 3d)
		handed to it through a separate call copies it first. This is that copy, stated once (the same rule as
		simple_gui's GUI_SEPARATE_TEXT, without depending on simple_gui). Inherit it beside the
		class's other parents; the feature is secret.
	]"
	author: "Larry Rix"

deferred class
	DRUMS_SEPARATE_TEXT

feature {NONE} -- Conversion

	copied_text (a_text: separate READABLE_STRING_GENERAL): STRING_32
			-- A new string on this processor holding `a_text''s characters.
		local
			i, n: INTEGER
		do
			n := a_text.count
			create Result.make (n)
			from i := 1 until i > n loop
				Result.extend (a_text.code (i).to_character_32)
				i := i + 1
			end
		ensure
			same_count: Result.count = a_text.count
		end

	copied_reals (a_list: separate ARRAYED_LIST [REAL_64]): ARRAYED_LIST [REAL_64]
			-- A new list on this processor holding `a_list''s numbers.
		local
			i, n: INTEGER
		do
			n := a_list.count
			create Result.make (n)
			from i := 1 until i > n loop
				Result.extend (a_list.i_th (i))
				i := i + 1
			end
		ensure
			same_count: Result.count = a_list.count
		end

	copied_integers (a_list: separate ARRAYED_LIST [INTEGER]): ARRAYED_LIST [INTEGER]
			-- A new list on this processor holding `a_list''s numbers.
		local
			i, n: INTEGER
		do
			n := a_list.count
			create Result.make (n)
			from i := 1 until i > n loop
				Result.extend (a_list.i_th (i))
				i := i + 1
			end
		ensure
			same_count: Result.count = a_list.count
		end

end
