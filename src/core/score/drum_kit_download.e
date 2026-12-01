note
	description: "[
		The recorded kit fetched on first use (step 2e): the zip published as release kit-big-rusty-1 of
		simple_drums, checked by its SHA-256 and unpacked into the kit's home in the user's data folder.
		The audio worker fetches it when a performance names that home and no kit is there yet.

		kit.txt is written last, and an old one is removed first, so a folder holding kit.txt holds the
		whole kit: an interrupted install is simply fetched again. Everything from outside is checked at
		run time in every build, not only by contracts: the redirect addresses (https and ASCII only) and
		each entry's name (one plain file name inside the kit's folder, nothing that could climb out).
	]"
	author: "Larry Rix"

class
	DRUM_KIT_DOWNLOAD

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to fetch the kit into `default_home'.
		do
			home := default_home
			create last_error.make_empty
		ensure
			at_default_home: home ~ default_home
			no_error: not has_error
		end

feature -- Access

	home: PATH
			-- The folder the kit's files go in.

	last_error: STRING_32
			-- Why the last `fetch' or `install' failed; empty when it worked.

	installed_count: INTEGER
			-- Files the last `install' wrote.

	seconds_downloading: REAL_64
			-- How long the last `fetch' waited on the network.

	default_home: PATH
			-- The kit's folder in the user's data folder: %LOCALAPPDATA%\simple_drums\kits\big_rusty on Windows,
			-- ~/Library/Application Support/simple_drums/kits/big_rusty on macOS, and
			-- $XDG_DATA_HOME/simple_drums/kits/big_rusty (or ~/.local/share/...) elsewhere.
		local
			l_env: EXECUTION_ENVIRONMENT
			l_home: STRING_32
		do
			create l_env
			if attached l_env.item ("HOME") as al_h and then not al_h.is_empty then
				l_home := al_h
			else
				l_home := {STRING_32} "."
			end
			if {PLATFORM}.is_windows then
				if attached l_env.item ("LOCALAPPDATA") as al_local and then not al_local.is_empty then
					create Result.make_from_string (al_local)
				elseif attached l_env.item ("APPDATA") as al_roaming and then not al_roaming.is_empty then
					create Result.make_from_string (al_roaming)
				else
					create Result.make_from_string (l_home)
				end
			elseif {PLATFORM}.is_mac then
				create Result.make_from_string (l_home + {STRING_32} "/Library/Application Support")
			elseif attached l_env.item ("XDG_DATA_HOME") as al_data and then not al_data.is_empty then
				create Result.make_from_string (al_data)
			else
				create Result.make_from_string (l_home + {STRING_32} "/.local/share")
			end
			Result := Result.extended ("simple_drums").extended ("kits").extended (Folder_name)
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `fetch' or `install' fail?
		do
			Result := not last_error.is_empty
		end

	is_offline: BOOLEAN
			-- Did the last `fetch' fail without reaching any server (no network)?

	is_installed: BOOLEAN
			-- Is a kit in `home' (its kit.txt, which an install writes last)?
		do
			Result := (create {RAW_FILE}.make_with_path (home.extended ("kit.txt"))).exists
		end

	is_plain_entry (a_name: READABLE_STRING_8): BOOLEAN
			-- Is `a_name' one plain file inside the kit's folder: Folder_name, a slash, then letters, digits,
			-- '_', '-' and '.' only, not starting with '.'?
		local
			i: INTEGER
			c: CHARACTER_8
		do
			if a_name.count > Folder_name.count + 1 and then a_name.starts_with (Folder_name + "/") then
				Result := a_name [Folder_name.count + 2] /= '.'
				from i := Folder_name.count + 2 until i > a_name.count or not Result loop
					c := a_name [i]
					Result := c.is_alpha or c.is_digit or c = '_' or c = '-' or c = '.'
					i := i + 1
				end
			end
		end

feature -- Change

	set_home (a_folder: PATH)
			-- Put the kit in `a_folder' instead (tests).
		do
			home := a_folder
		ensure
			set: home = a_folder
		end

feature -- Basic operations

	fetch
			-- Download `Url' (following up to `Maximum_redirects' redirects), then `install' it.
		local
			l_http: SIMPLE_WINHTTP
			l_response: SIMPLE_WINHTTP_RESPONSE
			l_url: STRING_8
			l_hops: INTEGER
			l_done: BOOLEAN
			l_started: REAL_64
			l_clock: DRUMS_KERNELS
		do
			last_error.wipe_out
			installed_count := 0
			is_offline := False
			create l_clock
			l_started := l_clock.now_seconds
			create l_http.make
			l_http.set_body_maximum (Maximum_bytes)
			l_http.set_receive_timeout_seconds (Download_timeout_seconds)
			l_url := Url
			from
				l_response := l_http.get (l_url)
			until
				l_done
			loop
				if l_response.is_redirect and then attached l_response.location as al_next then
					if l_hops >= Maximum_redirects then
						fail ({STRING_32} "The drum kit download was redirected too many times")
						l_done := True
					elseif not (l_http.is_web_url (al_next) and l_http.is_ascii_url (al_next) and al_next.starts_with ("https://")) then
						fail ({STRING_32} "The drum kit download was redirected to an address that is not https")
						l_done := True
					else
						l_hops := l_hops + 1
						l_url := al_next.twin
						l_response := l_http.get (l_url)
					end
				else
					l_done := True
				end
			end
			seconds_downloading := l_clock.now_seconds - l_started
			if has_error then
					-- Already said why.
			elseif not l_response.is_exchanged then
				is_offline := l_hops = 0
				fail ({STRING_32} "The drum kit could not be downloaded: " + l_response.error)
			elseif not l_response.is_success then
				fail ({STRING_32} "The drum kit could not be downloaded: the server answered " + l_response.status.out)
			else
				install (l_response.body, Sha256)
			end
		ensure
			installed_or_explained: not has_error implies is_installed
			offline_is_a_failure: is_offline implies has_error
		end

	install (a_zip: READABLE_STRING_8; a_sha256: READABLE_STRING_8)
			-- Check the zip's bytes `a_zip' against `a_sha256' (lowercase hex) and unpack its kit into `home'.
		local
			l_zip_path: PATH
			l_file: RAW_FILE
			l_hash: STRING_8
		do
			last_error.wipe_out
			installed_count := 0
			l_hash := (create {SIMPLE_HASH}.make).sha256 (a_zip.to_string_8)
			if not l_hash.same_string (a_sha256) then
				fail ({STRING_32} "The downloaded drum kit is damaged: its SHA-256 is " + l_hash.to_string_32 + {STRING_32} ", not " + a_sha256.to_string_32)
			else
				l_zip_path := scratch_zip
				create l_file.make_with_path (l_zip_path)
				l_file.open_write
				l_file.put_string (a_zip.to_string_8)
				l_file.close
				unpack (l_zip_path)
				l_file.delete
			end
		ensure
			installed_or_explained: not has_error implies is_installed
		end

feature -- Constants

	Url: STRING_8 = "https://github.com/simple-eiffel/simple_drums/releases/download/kit-big-rusty-1/big_rusty_kit_1.zip"
			-- Where the kit is published.

	Sha256: STRING_8 = "37e5882748d60edceb3235d08bcfa3bcf3a7326f698372e84bda36e51677df74"
			-- The published zip's SHA-256.

	Megabytes: INTEGER = 34
			-- About how big the download is, to tell the player.

	Folder_name: STRING_8 = "big_rusty"
			-- The kit's folder, in the zip and in the data folder.

	Kit_name: STRING_32 = "Big Rusty Drums"
			-- The kit's name, as its kit.txt gives it.

	Maximum_bytes: INTEGER = 67_108_864
			-- The most a download may bring (64 MiB).

	Maximum_redirects: INTEGER = 5
			-- Redirects followed (GitHub sends a release download on to its file store).

	Download_timeout_seconds: INTEGER = 900
			-- The longest a download may take.

feature {NONE} -- Implementation

	unpack (a_zip_path: PATH)
			-- Write every entry of the zip at `a_zip_path' into `home', kit.txt last, after removing an old kit.txt.
		local
			l_zip: SIMPLE_ZIP
			l_names: ARRAYED_LIST [STRING_8]
			l_kit_entry: STRING_8
			l_folder: DIRECTORY
			l_old: RAW_FILE
		do
			create l_zip.make
			l_names := l_zip.list_archive (a_zip_path.utf_8_name)
			l_kit_entry := Folder_name + "/kit.txt"
			if l_zip.has_error then
				fail ({STRING_32} "The drum kit could not be opened: " + l_zip.last_error.to_string_32)
			elseif not across l_names as ic some ic.same_string (l_kit_entry) end then
				fail ({STRING_32} "The download holds no kit.txt")
			elseif across l_names as ic some not is_plain_entry (ic) end then
				fail ({STRING_32} "The download holds a file outside the kit's folder")
			else
				create l_folder.make_with_path (home)
				if not l_folder.exists then
					l_folder.recursive_create_dir
				end
				create l_old.make_with_path (home.extended ("kit.txt"))
				if l_old.exists then
					l_old.delete
				end
				across l_names as ic until has_error loop
					if not ic.same_string (l_kit_entry) then
						write_entry (l_zip, a_zip_path, ic)
					end
				end
				if not has_error then
					write_entry (l_zip, a_zip_path, l_kit_entry)
				end
			end
		end

	write_entry (a_zip: SIMPLE_ZIP; a_zip_path: PATH; a_name: STRING_8)
			-- Write entry `a_name' of the zip at `a_zip_path' into `home'.
		require
			plain: is_plain_entry (a_name)
		local
			l_file: RAW_FILE
		do
			if attached a_zip.extract_entry (a_zip_path.utf_8_name, a_name) as al_bytes and then not a_zip.has_error then
				create l_file.make_with_path (home.extended (a_name.substring (Folder_name.count + 2, a_name.count)))
				l_file.open_write
				l_file.put_string (al_bytes)
				l_file.close
				installed_count := installed_count + 1
			else
				fail ({STRING_32} "The drum kit's file " + a_name.to_string_32 + {STRING_32} " could not be read: " + a_zip.last_error.to_string_32)
			end
		end

	scratch_zip: PATH
			-- Where the download waits while it is unpacked: the temporary folder.
		do
			if attached (create {EXECUTION_ENVIRONMENT}).temporary_directory_path as al_temp then
				Result := al_temp.extended ("simple_drums_kit_download.zip")
			else
				Result := home.extended ("..").extended ("simple_drums_kit_download.zip")
			end
		end

	fail (a_why: READABLE_STRING_32)
			-- Record why it failed.
		do
			last_error := a_why.to_string_32
			if last_error.is_empty then
				last_error := {STRING_32} "The drum kit could not be installed"
			end
		ensure
			failed: has_error
		end

invariant
	error_attached: last_error /= Void

end
