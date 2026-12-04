note
	description: "[
		Unpacks a downloaded zip that holds one folder of plain files (the drum kit, the graphics card
		plug-in) into a home folder. One entry, `last_entry', is written last and an old copy of it is
		removed first, so a home holding that entry holds everything: an interrupted unpack is simply done
		again. Each entry's name is checked at run time in every build: the folder, a slash, then one
		plain file name (letters, digits, '_', '-' and '.', not starting with '.'), so nothing can climb
		out of the home or hide in it.
	]"
	author: "Larry Rix"

class
	DRUMS_ZIP_FOLDER

create
	make

feature {NONE} -- Initialization

	make (a_what: READABLE_STRING_32; a_folder_name, a_last_entry: READABLE_STRING_8)
			-- Unpack the folder `a_folder_name' of a zip, named `a_what' in errors ("The drum kit"), with
			-- `a_last_entry' (a file name in that folder) written last.
		require
			folder_named: not a_folder_name.is_empty
			last_named: not a_last_entry.is_empty
		do
			what := a_what.to_string_32
			folder_name := a_folder_name.to_string_8
			last_entry := folder_name + "/" + a_last_entry.to_string_8
			create last_error.make_empty
		ensure
			no_error: not has_error
		end

feature -- Access

	what: STRING_32
			-- What the zip holds, as errors name it.

	folder_name: STRING_8
			-- The folder in the zip.

	last_entry: STRING_8
			-- The entry written last, folder included.

	last_error: STRING_32
			-- Why the last `unpack' failed; empty when it worked.

	installed_count: INTEGER
			-- Files the last `unpack' wrote.

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `unpack' fail?
		do
			Result := not last_error.is_empty
		end

	is_plain_entry (a_name: READABLE_STRING_8): BOOLEAN
			-- Is `a_name' one plain file inside `folder_name': the folder, a slash, then letters, digits,
			-- '_', '-' and '.' only, not starting with '.'?
		local
			i: INTEGER
			c: CHARACTER_8
		do
			if a_name.count > folder_name.count + 1 and then a_name.starts_with (folder_name + "/") then
				Result := a_name [folder_name.count + 2] /= '.'
				from i := folder_name.count + 2 until i > a_name.count or not Result loop
					c := a_name [i]
					Result := c.is_alpha or c.is_digit or c = '_' or c = '-' or c = '.'
					i := i + 1
				end
			end
		end

feature -- Basic operations

	unpack (a_zip_path: PATH; a_home: PATH)
			-- Write every entry of the zip at `a_zip_path' into `a_home', `last_entry' last, after removing an
			-- old copy of it; nothing when an entry is not plain or `last_entry' is missing.
		local
			l_zip: SIMPLE_ZIP
			l_names: ARRAYED_LIST [STRING_8]
			l_folder: DIRECTORY
			l_old: RAW_FILE
		do
			last_error.wipe_out
			installed_count := 0
			create l_zip.make
			l_names := l_zip.list_archive (a_zip_path.utf_8_name)
			if l_zip.has_error then
				fail (what + {STRING_32} " could not be opened: " + l_zip.last_error.to_string_32)
			elseif not across l_names as ic some ic.same_string (last_entry) end then
				fail ({STRING_32} "The download holds no " + last_entry.substring (folder_name.count + 2, last_entry.count).to_string_32)
			elseif across l_names as ic some not is_plain_entry (ic) end then
				fail ({STRING_32} "The download holds a file outside the folder " + folder_name.to_string_32)
			else
				create l_folder.make_with_path (a_home)
				if not l_folder.exists then
					l_folder.recursive_create_dir
				end
				create l_old.make_with_path (a_home.extended (last_entry.substring (folder_name.count + 2, last_entry.count)))
				if l_old.exists then
					l_old.delete
				end
				across l_names as ic until has_error loop
					if not ic.same_string (last_entry) then
						write_entry (l_zip, a_zip_path, ic, a_home)
					end
				end
				if not has_error then
					write_entry (l_zip, a_zip_path, last_entry, a_home)
				end
			end
		ensure
			complete_or_explained: not has_error implies (create {RAW_FILE}.make_with_path (a_home.extended (last_entry.substring (folder_name.count + 2, last_entry.count)))).exists
		end

feature {NONE} -- Implementation

	write_entry (a_zip: SIMPLE_ZIP; a_zip_path: PATH; a_name: STRING_8; a_home: PATH)
			-- Write entry `a_name' of the zip at `a_zip_path' into `a_home'.
		require
			plain: is_plain_entry (a_name)
		local
			l_file: RAW_FILE
		do
			if attached a_zip.extract_entry (a_zip_path.utf_8_name, a_name) as al_bytes and then not a_zip.has_error then
				create l_file.make_with_path (a_home.extended (a_name.substring (folder_name.count + 2, a_name.count)))
				l_file.open_write
				l_file.put_string (al_bytes)
				l_file.close
				installed_count := installed_count + 1
			else
				fail (what + {STRING_32} "'s file " + a_name.to_string_32 + {STRING_32} " could not be read: " + a_zip.last_error.to_string_32)
			end
		end

	fail (a_why: READABLE_STRING_32)
			-- Record why it failed.
		do
			last_error := a_why.to_string_32
			if last_error.is_empty then
				last_error := what + {STRING_32} " could not be installed"
			end
		ensure
			failed: has_error
		end

invariant
	error_attached: last_error /= Void
	last_inside: last_entry.starts_with (folder_name + "/")

end
