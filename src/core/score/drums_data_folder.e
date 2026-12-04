note
	description: "[
		Where simple_drums keeps what it downloads, in the user's data folder: %LOCALAPPDATA%\simple_drums
		on Windows, ~/Library/Application Support/simple_drums on macOS, and $XDG_DATA_HOME/simple_drums
		(or ~/.local/share/simple_drums) elsewhere. The kit goes in kits, the analysis models in models, the drum stems in stems.
	]"
	author: "Larry Rix"

class
	DRUMS_DATA_FOLDER

feature -- Access

	path: PATH
			-- The simple_drums folder in the user's data folder.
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
			Result := Result.extended ("simple_drums")
		end

	kits: PATH
			-- Where downloaded kits go, one folder each.
		do
			Result := path.extended ("kits")
		end

	models: PATH
			-- Where the analysis models go.
		do
			Result := path.extended ("models")
		end

	stems: PATH
			-- Where the drum stems of songs go, named by each song's SHA-256.
		do
			Result := path.extended ("stems")
		end

end
