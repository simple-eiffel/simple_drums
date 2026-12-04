note
	description: "[
		NVIDIA's TensorRT for RTX execution provider for ONNX Runtime (spike S6): the plug-in that runs the
		analysis models on an NVIDIA graphics card, about 30 times faster than the processor. It is fetched
		on first use from NVIDIA's own release (github.com/NVIDIA/TensorRT-RTX-EP-ABI, v0.5.0, Apache-2.0),
		checked by its SHA-256 and unpacked into the data folder; the engines it builds are kept in a cache
		folder beside it, so later loads are quicker.

		It is wanted only on Windows with NVIDIA's driver installed (nvml.dll in the system folder). Linux
		and macOS use the processor for now: NVIDIA ships a Linux build too, not yet tried under WSL.
	]"
	author: "Larry Rix"

class
	DRUMS_GPU_PLUGIN

create
	make

feature {NONE} -- Initialization

	make
			-- Ready to fetch into the data folder.
		do
			home := (create {DRUMS_DATA_FOLDER}).path.extended ("gpu").extended (Folder_name)
			create last_error.make_empty
		ensure
			no_error: not has_error
		end

feature -- Access

	home: PATH
			-- The plug-in's folder.

	cache: PATH
			-- Where the engines built for the card are kept.
		do
			Result := home.parent.extended ("engine_cache")
		end

	last_error: STRING_32
			-- Why the last `fetch' failed; empty when it worked.

	seconds_downloading: REAL_64
			-- How long the last `fetch' took to download.

	progress_action: detachable PROCEDURE [INTEGER_64, INTEGER_64]
			-- Told the bytes done and the zip's size as the download goes.

feature -- Status report

	is_wanted: BOOLEAN
			-- Could the plug-in run here: Windows, with NVIDIA's driver installed?
		do
			if {PLATFORM}.is_windows and then attached (create {EXECUTION_ENVIRONMENT}).item ("SystemRoot") as al_root then
				Result := (create {RAW_FILE}.make_with_path ((create {PATH}.make_from_string (al_root)).extended ("System32").extended ("nvml.dll"))).exists
			end
		end

	is_installed: BOOLEAN
			-- Is the plug-in in `home' (its provider library, which an install writes last)?
		do
			Result := (create {RAW_FILE}.make_with_path (home.extended (Provider_file))).exists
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
			-- Keep the plug-in in `a_folder' instead (tests).
		do
			home := a_folder
		ensure
			set: home = a_folder
		end

	set_progress_action (a_action: detachable PROCEDURE [INTEGER_64, INTEGER_64])
			-- Tell `a_action' how the download goes.
		do
			progress_action := a_action
		ensure
			set: progress_action = a_action
		end

feature -- Basic operations

	fetch
			-- Download the plug-in (DRUMS_FILE_DOWNLOAD: in pieces, resumed, checked by its SHA-256) and unpack
			-- it into `home', its provider library last.
		local
			l_download: DRUMS_FILE_DOWNLOAD
			l_unpacker: DRUMS_ZIP_FOLDER
			l_zip: PATH
			l_file: RAW_FILE
		do
			last_error.wipe_out
			l_zip := home.parent.extended (Folder_name + ".zip")
			create l_download.make
			l_download.set_progress_action (progress_action)
			l_download.fetch ({STRING_32} "The graphics card plug-in", Url, Size, Sha256, l_zip)
			seconds_downloading := l_download.seconds_downloading
			is_offline := l_download.is_offline
			if l_download.has_error then
				last_error := l_download.last_error.twin
			else
				create l_unpacker.make ({STRING_32} "The graphics card plug-in", Folder_name, Provider_file)
				l_unpacker.unpack (l_zip, home)
				if l_unpacker.has_error then
					last_error := l_unpacker.last_error.twin
				end
				create l_file.make_with_path (l_zip)
				if l_file.exists then
					l_file.delete
				end
			end
		ensure
			installed_or_explained: not has_error implies is_installed
			offline_is_a_failure: is_offline implies has_error
		end

feature -- Constants

	Url: STRING_8 = "https://github.com/NVIDIA/TensorRT-RTX-EP-ABI/releases/download/v0.5.0/TensorRT-RTX-EP-ABI-v0.5.0-cu13.zip"
			-- NVIDIA's release of the plug-in for Windows.

	Sha256: STRING_8 = "41469e0b21cabf997cbee3638d9aa4400ae19601667e18ccf6628a960fb0aca3"
			-- The zip's SHA-256 (GitHub's digest agrees).

	Size: INTEGER_64 = 112_819_790
			-- The zip's size in bytes.

	Megabytes: INTEGER = 113
			-- About how big the download is, to tell the user.

	Folder_name: STRING_8 = "TensorRT-RTX-EP-ABI-v0.5.0-cu13"
			-- The plug-in's folder, in the zip and in the data folder.

	Provider_file: STRING_8 = "onnxruntime_providers_nv_tensorrt_rtx.dll"
			-- The provider library ONNX Runtime registers.

invariant
	error_attached: last_error /= Void

end
