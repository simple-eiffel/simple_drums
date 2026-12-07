note
	description: "[
		One ONNX Runtime a processor for the models of steps 3b and later (DRUMS_STEM_SEPARATOR,
		DRUMS_BEAT_TRACKER), and the graphics card plug-in registered once among them. ONNX Runtime allows
		one registration of a plug-in's name in a process, while each SIMPLE_ONNX keeps its own list of
		what it registered: two of them meant the second registration failed and its model fell back to
		the processor. So the classes share this object's runtime and count who holds the plug-in; the
		last to let go unregisters it, after its session is unloaded.

		The runtime is once a processor: the analyzer's processor and a test's each have their own, and
		one of them should hold the plug-in at a time.
	]"
	author: "Larry Rix"

class
	DRUMS_ONNX_SHARED

feature -- Access

	onnx: SIMPLE_ONNX
			-- The runtime this processor's models share.
		once
			create Result.make
		end

	gpu_holders: INTEGER
			-- How many models on this processor hold the plug-in.
		do
			Result := gpu_holder_count.item
		end

	holds_gpu: BOOLEAN
			-- Does this model hold the plug-in?

feature {NONE} -- Plug-in

	hold_gpu (a_provider, a_library: READABLE_STRING_GENERAL)
			-- Register the plug-in library `a_library' as `a_provider' unless it is already, and hold it.
		require
			provider_named: not a_provider.is_empty
			not_held: not holds_gpu
		do
			if not onnx.environment.is_registered (a_provider) then
				onnx.environment.register_provider_library (a_provider, a_library)
			end
			if onnx.environment.is_registered (a_provider) then
				gpu_holder_count.put (gpu_holder_count.item + 1)
				holds_gpu := True
			end
		ensure
			held_when_registered: holds_gpu = onnx.environment.is_registered (a_provider)
		end

	let_go_of_gpu (a_provider: READABLE_STRING_GENERAL)
			-- Stop holding the plug-in; unregister it when no model holds it any more. Unload this model's
			-- session first.
		require
			provider_named: not a_provider.is_empty
		do
			if holds_gpu then
				holds_gpu := False
				gpu_holder_count.put ((gpu_holder_count.item - 1).max (0))
				if gpu_holder_count.item = 0 and onnx.environment.is_ready and then onnx.environment.is_registered (a_provider) then
					onnx.environment.unregister_provider_library (a_provider)
				end
			end
		ensure
			let_go: not holds_gpu
		end

	gpu_holder_count: CELL [INTEGER]
			-- The count behind `gpu_holders', shared on this processor.
		once
			create Result.put (0)
		end

end
