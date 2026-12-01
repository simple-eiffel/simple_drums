note
	description: "[
		One file fetched over https in pieces (HTTP range requests), so a large download reports its
		progress, needs no more memory than a piece, and picks up where it stopped: the bytes go to the
		target's name plus ".part", and only a file whose SHA-256 matches is renamed into place.

		Redirects are followed (GitHub sends a release download on to its file store), to https and
		ASCII addresses only, at most Maximum_redirects; the address they lead to is reused for the next
		pieces and asked again when it stops answering (the file store's addresses expire). Every check
		on what comes from outside runs at run time in every build: the addresses, each piece's status
		and length, and the hash.
	]"
	author: "Larry Rix"

class
	DRUMS_FILE_DOWNLOAD

create
	make

feature {NONE} -- Initialization

	make
			-- Ready, with pieces of Default_piece_bytes and no limit on them.
		do
			create last_error.make_empty
			piece_bytes := Default_piece_bytes
		ensure
			no_error: not has_error
			default_pieces: piece_bytes = Default_piece_bytes
			no_limit: piece_limit = 0
		end

feature -- Access

	last_error: STRING_32
			-- Why the last `fetch' failed; empty when it worked.

	bytes_done: INTEGER_64
			-- Bytes of the file on disk after the last `fetch' (in the .part file while it is unfinished).

	pieces_fetched: INTEGER
			-- Pieces the last `fetch' downloaded.

	seconds_downloading: REAL_64
			-- How long the last `fetch' took, the hash check included.

	piece_bytes: INTEGER
			-- The most each request asks for.

	piece_limit: INTEGER
			-- Stop after this many pieces, leaving the .part file to resume (tests); 0 for no limit.

	progress_action: detachable PROCEDURE [INTEGER_64, INTEGER_64]
			-- Told the bytes done and the file's size after each piece.

	part_path (a_target: PATH): PATH
			-- Where the bytes of `a_target' wait until the whole file is checked.
		do
			if attached a_target.entry as al_entry then
				Result := a_target.parent.extended (al_entry.name + {STRING_32} ".part")
			else
				Result := a_target.extended (".part")
			end
		end

	remote_size (a_url: READABLE_STRING_8): INTEGER_64
			-- The size of the file at `a_url' as its server reports it (asking for its first byte only);
			-- 0 when it cannot be told, with `last_error' saying why.
		local
			l_http: SIMPLE_WINHTTP
			l_range: STRING_8
			i: INTEGER
		do
			reset
			l_http := new_http
			if attached piece (l_http, a_url, 0, 0) as al_response and not has_error then
				if al_response.status = 206 and then attached al_response.header ("Content-Range") as al_range then
					l_range := al_range.twin
					l_range.adjust
					i := l_range.last_index_of ('/', l_range.count)
					if i > 0 and then l_range.substring (i + 1, l_range.count).is_integer_64 then
						Result := l_range.substring (i + 1, l_range.count).to_integer_64
					end
				end
				if Result <= 0 then
					fail ({STRING_32} "The server answered " + al_response.status.out + {STRING_32} " without the file's size")
					Result := 0
				end
			end
		ensure
			sized_or_explained: Result = 0 implies has_error
			not_negative: Result >= 0
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last `fetch' fail?
		do
			Result := not last_error.is_empty
		end

	is_offline: BOOLEAN
			-- Did the last `fetch' fail without reaching any server (no network)?

	was_resumed: BOOLEAN
			-- Did the last `fetch' start from bytes an earlier one left?

	is_sha256 (a_text: READABLE_STRING_8): BOOLEAN
			-- Is `a_text' a SHA-256 in lowercase hex?
		do
			Result := a_text.count = 64 and then across a_text as ic all ic.is_digit or (ic >= 'a' and ic <= 'f') end
		end

feature -- Change

	set_piece_bytes (a_bytes: INTEGER)
			-- Ask for `a_bytes' at a time.
		require
			sensible: a_bytes >= 1024 and a_bytes <= Maximum_piece_bytes
		do
			piece_bytes := a_bytes
		ensure
			set: piece_bytes = a_bytes
		end

	set_piece_limit (a_count: INTEGER)
			-- Stop after `a_count' pieces (0: no limit).
		require
			not_negative: a_count >= 0
		do
			piece_limit := a_count
		ensure
			set: piece_limit = a_count
		end

	set_progress_action (a_action: detachable PROCEDURE [INTEGER_64, INTEGER_64])
			-- Tell `a_action' the progress after each piece.
		do
			progress_action := a_action
		ensure
			set: progress_action = a_action
		end

feature -- Basic operations

	fetch (a_what: READABLE_STRING_32; a_url: READABLE_STRING_8; a_size: INTEGER_64; a_sha256: READABLE_STRING_8; a_target: PATH)
			-- Download the `a_size' bytes at `a_url' into `a_target', named `a_what' in any error ("The drum kit"),
			-- continuing a .part file an earlier fetch left; the finished file must match `a_sha256'.
		require
			positive_size: a_size > 0
		local
			l_http: SIMPLE_WINHTTP
			l_part: RAW_FILE
			l_target_file: RAW_FILE
			l_folder: DIRECTORY
			l_last: INTEGER_64
			l_clock: DRUMS_KERNELS
			l_started: REAL_64
			l_hash: detachable STRING_8
		do
			reset
			create l_clock
			l_started := l_clock.now_seconds
			if not (is_secure_url (a_url) and is_sha256 (a_sha256)) then
				fail (a_what + {STRING_32} " has no proper https address or SHA-256 to download it by")
			else
				create l_folder.make_with_path (a_target.parent)
				if not l_folder.exists then
					l_folder.recursive_create_dir
				end
				create l_part.make_with_path (part_path (a_target))
				if l_part.exists and then l_part.count > a_size then
					l_part.delete
				end
				if l_part.exists then
					bytes_done := l_part.count
					was_resumed := bytes_done > 0
				end
				l_http := new_http
				from until has_error or bytes_done >= a_size or (piece_limit > 0 and pieces_fetched >= piece_limit) loop
					l_last := (bytes_done + piece_bytes - 1).min (a_size - 1)
					if attached piece (l_http, a_url, bytes_done, l_last) as al_response and not has_error then
						if al_response.status = 206 and al_response.body.count.to_integer_64 = l_last - bytes_done + 1 then
							l_part.open_append
							l_part.put_string (al_response.body)
							l_part.close
							bytes_done := bytes_done + al_response.body.count
							pieces_fetched := pieces_fetched + 1
							if attached progress_action as al_action then
								al_action (bytes_done, a_size)
							end
						else
							fail (a_what + {STRING_32} " could not be downloaded: the server answered " + al_response.status.out
								+ {STRING_32} " with " + al_response.body.count.out + {STRING_32} " bytes where "
								+ (l_last - bytes_done + 1).out + {STRING_32} " were asked for")
						end
					elseif not last_error.has_substring (a_what) then
						last_error.prepend (a_what + {STRING_32} " could not be downloaded: ")
					end
				end
				if not has_error and bytes_done >= a_size then
					l_hash := (create {SIMPLE_HASH}.make).sha256_path (part_path (a_target))
					if attached l_hash as al_hash and then al_hash.same_string (a_sha256) then
						create l_target_file.make_with_path (a_target)
						if l_target_file.exists then
							l_target_file.delete
						end
						l_part.rename_path (a_target)
					else
						l_part.delete
						bytes_done := 0
						fail (a_what + {STRING_32} " arrived damaged: its SHA-256 is "
							+ (if attached l_hash as al_hash then al_hash.to_string_32 else {STRING_32} "unreadable" end)
							+ {STRING_32} ", not " + a_sha256.to_string_32 + {STRING_32} "; it will be downloaded again")
					end
				end
			end
			seconds_downloading := l_clock.now_seconds - l_started
		ensure
			whole_and_checked: not has_error and bytes_done >= a_size implies (create {RAW_FILE}.make_with_path (a_target)).exists
			offline_is_a_failure: is_offline implies has_error
		end

feature -- Constants

	Default_piece_bytes: INTEGER = 8_388_608
			-- 8 MiB a request.

	Maximum_piece_bytes: INTEGER = 67_108_864
			-- The most a request may bring (64 MiB).

	Maximum_redirects: INTEGER = 5
			-- Redirects followed for one piece.

	Piece_timeout_seconds: INTEGER = 300
			-- The longest a piece may take.

feature {NONE} -- Implementation

	resolved_url: detachable STRING_8
			-- Where the redirects from `resolved_from' led last time, asked first for its next piece.

	resolved_from: detachable STRING_8
			-- The address `resolved_url' stands in for.

	reset
			-- Forget the last fetch.
		do
			last_error.wipe_out
			bytes_done := 0
			pieces_fetched := 0
			is_offline := False
			was_resumed := False
		ensure
			no_error: not has_error
		end

	new_http: SIMPLE_WINHTTP
			-- A client for pieces.
		do
			create Result.make
			Result.set_body_maximum (piece_bytes + 1)
			Result.set_receive_timeout_seconds (Piece_timeout_seconds)
		end

	is_secure_url (a_url: READABLE_STRING_8): BOOLEAN
			-- Is `a_url' an https address in plain ASCII?
		local
			l_http: SIMPLE_WINHTTP
		do
			create l_http.make
			Result := l_http.is_web_url (a_url) and then l_http.is_ascii_url (a_url) and then a_url.starts_with ("https://")
		end

	piece (a_http: SIMPLE_WINHTTP; a_url: READABLE_STRING_8; a_first, a_last: INTEGER_64): detachable SIMPLE_WINHTTP_RESPONSE
			-- Bytes `a_first' to `a_last' of the file at `a_url', from where the redirects led last time when that
			-- still answers; Void with `last_error' set when no answer came.
		local
			l_headers: HASH_TABLE [STRING_8, STRING_8]
			l_url: STRING_8
			l_hops: INTEGER
			l_done: BOOLEAN
			l_response: SIMPLE_WINHTTP_RESPONSE
		do
			create l_headers.make (1)
			l_headers.put ("bytes=" + a_first.out + "-" + a_last.out, "Range")
			if attached resolved_url as al_known and then attached resolved_from as al_from and then al_from.same_string (a_url) then
				l_response := a_http.send ("GET", al_known, l_headers, Void, Piece_timeout_seconds)
				if l_response.status = 206 then
					Result := l_response
				end
			end
			if Result = Void then
				resolved_url := Void
				l_url := a_url.to_string_8
				from
					l_response := a_http.send ("GET", l_url, l_headers, Void, Piece_timeout_seconds)
				until
					l_done
				loop
					if l_response.is_redirect and then attached l_response.location as al_next then
						if l_hops >= Maximum_redirects then
							fail ({STRING_32} "redirected too many times")
							l_done := True
						elseif not is_secure_url (al_next) then
							fail ({STRING_32} "redirected to an address that is not https")
							l_done := True
						else
							l_hops := l_hops + 1
							l_url := al_next.twin
							l_response := a_http.send ("GET", l_url, l_headers, Void, Piece_timeout_seconds)
						end
					else
						l_done := True
					end
				end
				if has_error then
						-- Already said why.
				elseif not l_response.is_exchanged then
						-- No answer from the first server asked, before any piece came: no network. (A body
						-- beyond the maximum is also no answer, but a server did answer.)
					is_offline := l_hops = 0 and pieces_fetched = 0 and not l_response.error.has_substring ("body_maximum")
					fail (l_response.error)
				else
					Result := l_response
					if l_response.status = 206 then
						resolved_url := l_url
						resolved_from := a_url.to_string_8
					end
				end
			end
		ensure
			answer_or_explained: Result = Void implies has_error
		end

	fail (a_why: READABLE_STRING_GENERAL)
			-- Record why it failed.
		do
			last_error := a_why.to_string_32
			if last_error.is_empty then
				last_error := {STRING_32} "The download failed"
			end
		ensure
			failed: has_error
		end

invariant
	error_attached: last_error /= Void
	pieces_sensible: piece_bytes >= 1024 and piece_bytes <= Maximum_piece_bytes
	not_negative: bytes_done >= 0 and pieces_fetched >= 0

end
