note
	description: "[
		The analysis models (step 3a), fetched on first use from release models-1 of simple_drums and checked
		by their SHA-256: the drum separator (HT-Demucs drums, MIT), the beat tracker (Beat This!, MIT) and
		the drum transcriber (ADTOF, CC BY-NC-SA 4.0). The transcriber is fetched only after the user has
		accepted its license, which is kept as a file beside the models. MODELS_NOTICE.txt in the release
		gives each one's source, changes and attribution.

		A model's file only gets its name once its whole download matched its hash, so a file of the
		right size under its own name is installed.
	]"
	author: "Larry Rix"

class
	DRUM_MODELS

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to fetch into the data folder's models folder.
		do
			home := (create {DRUMS_DATA_FOLDER}).models
			create last_error.make_empty
		ensure
			no_error: not has_error
		end

feature -- Access

	home: PATH
			-- The folder the models go in.

	last_error: STRING_32
			-- Why the last `fetch' failed; empty when it worked.

	seconds_downloading: REAL_64
			-- How long the last `fetch' took.

	progress_action: detachable PROCEDURE [INTEGER_64, INTEGER_64]
			-- Told the bytes done and the model's size as a download goes.

	file_name (a_model: INTEGER): STRING_8
			-- The model's file, in the release and in `home'.
		require
			model: is_model (a_model)
		do
			inspect a_model
			when Separator then
				Result := "htdemucs_ft_drums.onnx"
			when Beats then
				Result := "beat_this.onnx"
			else
				Result := "adtof_frame_rnn.onnx"
			end
		end

	title (a_model: INTEGER): STRING_32
			-- What the model is called to the user.
		require
			model: is_model (a_model)
		do
			inspect a_model
			when Separator then
				Result := {STRING_32} "the drum separation model"
			when Beats then
				Result := {STRING_32} "the beat model"
			else
				Result := {STRING_32} "the drum transcription model"
			end
		end

	size (a_model: INTEGER): INTEGER_64
			-- The model's size in bytes.
		require
			model: is_model (a_model)
		do
			inspect a_model
			when Separator then
				Result := 316_446_953
			when Beats then
				Result := 190_649_026
			else
				Result := 1_822_284
			end
		ensure
			positive: Result > 0
		end

	megabytes (a_model: INTEGER): INTEGER
			-- About how big the download is, to tell the user.
		require
			model: is_model (a_model)
		do
			Result := ((size (a_model) + 999_999) // 1_000_000).to_integer
		end

	sha256 (a_model: INTEGER): STRING_8
			-- The model's SHA-256.
		require
			model: is_model (a_model)
		do
			inspect a_model
			when Separator then
				Result := "f76b68af36066e38885b369299b5032a861038f9b49da5aa6cf1c31cfa69cf27"
			when Beats then
				Result := "1337dc6c21257ed6b803418efc320df42b5d8eb296ef16648ef60457cd4b9e55"
			else
				Result := "40d69a7dfad530914c359ec048363e1025eb038581926b17db813db7c3cfb7f7"
			end
		end

	url (a_model: INTEGER): STRING_8
			-- Where the model is published.
		require
			model: is_model (a_model)
		do
			Result := Release_url + file_name (a_model)
		end

	path (a_model: INTEGER): PATH
			-- The model's file once installed.
		require
			model: is_model (a_model)
		do
			Result := home.extended (file_name (a_model))
		end

	license_text: STRING_32
			-- What the user accepts before the transcriber is fetched.
		once
			Result := {STRING_32} "[
				The drum transcription model is ADTOF, by Mickael Zehren, Marco Alunno and Paolo Bientinesi
				(github.com/MZehren/ADTOF), converted to PyTorch by github.com/xavriley/ADTOF-pytorch and to ONNX
				for simple_drums, with no weight changed. It is licensed under Creative Commons
				Attribution-NonCommercial-ShareAlike 4.0 International (creativecommons.org/licenses/by-nc-sa/4.0):
				you may use it only for non-commercial purposes. The drum separation and beat models are MIT.
			]"
		end

feature -- Status report

	is_model (a_model: INTEGER): BOOLEAN
			-- Is `a_model' one of the models?
		do
			Result := a_model >= Separator and a_model <= Transcriber
		end

	needs_license (a_model: INTEGER): BOOLEAN
			-- Must the user accept `license_text' before `a_model' is fetched?
		require
			model: is_model (a_model)
		do
			Result := a_model = Transcriber
		end

	is_license_accepted: BOOLEAN
			-- Has the user accepted `license_text'?
		do
			Result := (create {RAW_FILE}.make_with_path (home.extended (License_file_name))).exists
		end

	is_installed (a_model: INTEGER): BOOLEAN
			-- Is `a_model' in `home'?
		require
			model: is_model (a_model)
		local
			l_file: RAW_FILE
		do
			create l_file.make_with_path (path (a_model))
			Result := l_file.exists and then l_file.count.to_integer_64 = size (a_model)
		end

	may_fetch (a_model: INTEGER): BOOLEAN
			-- May `a_model' be fetched (its license accepted if it has one)?
		require
			model: is_model (a_model)
		do
			Result := not needs_license (a_model) or is_license_accepted
		end

	has_error: BOOLEAN
			-- Did the last `fetch' fail?
		do
			Result := not last_error.is_empty
		end

	is_offline: BOOLEAN
			-- Did the last `fetch' fail without reaching any server?

feature -- Change

	set_home (a_folder: PATH)
			-- Keep the models in `a_folder' instead (tests).
		do
			home := a_folder
		ensure
			set: home = a_folder
		end

	set_progress_action (a_action: detachable PROCEDURE [INTEGER_64, INTEGER_64])
			-- Tell `a_action' how a download goes.
		do
			progress_action := a_action
		ensure
			set: progress_action = a_action
		end

	accept_license
			-- Record that the user accepted `license_text'.
		local
			l_folder: DIRECTORY
			l_file: PLAIN_TEXT_FILE
		do
			create l_folder.make_with_path (home)
			if not l_folder.exists then
				l_folder.recursive_create_dir
			end
			create l_file.make_with_path (home.extended (License_file_name))
			l_file.open_write
			l_file.put_string ({UTF_CONVERTER}.string_32_to_utf_8_string_8 (license_text))
			l_file.put_new_line
			l_file.close
		ensure
			accepted: is_license_accepted
		end

feature -- Basic operations

	fetch (a_model: INTEGER)
			-- Download `a_model' into `home' and check it.
		require
			model: is_model (a_model)
			allowed: may_fetch (a_model)
		local
			l_download: DRUMS_FILE_DOWNLOAD
			l_title: STRING_32
		do
			create l_download.make
			l_download.set_progress_action (progress_action)
			l_title := title (a_model)
			l_title.put (l_title [1].as_upper, 1)
			l_download.fetch (l_title, url (a_model), size (a_model), sha256 (a_model), path (a_model))
			last_error := l_download.last_error.twin
			is_offline := l_download.is_offline
			seconds_downloading := l_download.seconds_downloading
		ensure
			installed_or_explained: not has_error implies is_installed (a_model)
			offline_is_a_failure: is_offline implies has_error
		end

feature -- Constants

	Separator: INTEGER = 1
			-- HT-Demucs drums: the drums out of a song.

	Beats: INTEGER = 2
			-- Beat This!: beats and downbeats.

	Transcriber: INTEGER = 3
			-- ADTOF: drum hits from the drum stem.

	Release_url: STRING_8 = "https://github.com/simple-eiffel/simple_drums/releases/download/models-1/"
			-- Where the models are published.

	License_file_name: STRING_8 = "adtof_license_accepted.txt"
			-- Kept in `home' once the user accepts `license_text'.

invariant
	error_attached: last_error /= Void

end
