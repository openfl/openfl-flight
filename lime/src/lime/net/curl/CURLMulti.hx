package lime.net.curl;

#if (!lime_doc_gen || lime_curl)
import lime.system.CFFIPointer;
#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
import lime._internal.flight.CurlNative.CurlNativeMulti;
import lime.net.curl.CURL.CurlState;
import lime.system.CFFIPointer.ManagedHandle;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime.net.curl.CURL)
@:access(lime.net.curl.CURLMultiMessage)
class CURLMulti
{
	public var runningHandles(get, never):Int;

	@:noCompletion private final handle:CFFIPointer;
	#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
	private final state:CurlMultiState;
	#end

	public function new(handle:CFFIPointer = null)
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		final source:Dynamic = handle;
		state = source == null ? new CurlMultiState() : Std.downcast(source, CurlMultiState);
		this.handle = state == null ? handle : new CFFIPointer(state);
		#else
		this.handle = handle;
		#end
	}

	public function addHandle(curl:CURL):CURLMultiCode
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return BAD_HANDLE;
		if (curl == null || curl.state == null) return BAD_EASY_HANDLE;
		final result:CURLMultiCode = cast state.native.add(curl.state.native);
		if (result == OK)
		{
			state.members.push(curl);
			curl.state.owner = this;
		}
		return result;
		#else
		return cast 0;
		#end
	}

	public function infoRead():CURLMultiMessage
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return null;
		final result = state.native.read([for (member in state.members) member.state.native]);
		if (result != null)
		{
			final match = Lambda.find(state.members, member -> member.state.native == result.curl);
			if (match != null) return new CURLMultiMessage(match, cast result.code);
		}
		#end
		return null;
	}

	public function perform():CURLMultiCode
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return BAD_HANDLE;
		final result = state.native.perform();
		for (curl in state.members.copy()) curl.state.flush();
		return cast result;
		#else
		return cast 0;
		#end
	}

	public function removeHandle(curl:CURL):CURLMultiCode
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return BAD_HANDLE;
		if (curl == null || curl.state == null) return BAD_EASY_HANDLE;
		final result:CURLMultiCode = cast state.native.remove(curl.state.native);
		if (result == OK)
		{
			final match = Lambda.find(state.members, member -> member.state == curl.state);
			state.members.remove(match);
			curl.state.owner = null;
		}
		return result;
		#else
		return cast 0;
		#end
	}

	public function setOption(option:CURLMultiOption, parameter:Dynamic):CURLMultiCode
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return BAD_HANDLE;
		return switch (option)
		{
			case PIPELINING | MAXCONNECTS | MAX_HOST_CONNECTIONS | MAX_PIPELINE_LENGTH | MAX_TOTAL_CONNECTIONS
				| CONTENT_LENGTH_PENALTY_SIZE | CHUNK_LENGTH_PENALTY_SIZE:
				final value = CurlState.number(parameter);
				value == null ? UNKNOWN_OPTION : cast state.native.setNumber(option, value);
			default: OK;
		};
		#else
		return cast 0;
		#end
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Waits for activity on the transfers' sockets, as `wait()` does, until `timeoutMS` passes or
		`wakeup()` is called from another thread. Unlike `wait()`, it waits the whole time even
		when there are no transfers.
	**/
	public function poll(timeoutMS:Int):CURLMultiCode
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state == null ? BAD_HANDLE : cast state.native.poll(timeoutMS) #else cast 0 #end;
	}

	/**
		Ends a `poll()` in progress at once, or the next one if none is. Safe to call from any thread.
	**/
	public function wakeup():CURLMultiCode
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state == null ? BAD_HANDLE : cast state.native.wakeup() #else cast 0 #end;
	}
	#end

	public function wait(timeoutMS:Int):CURLMultiCode
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state == null ? BAD_HANDLE : cast state.native.wait(timeoutMS) #else cast 0 #end;
	}

	@:noCompletion private function get_runningHandles():Int
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state == null ? 0 : state.native.running() #else 0 #end;
	}
}

#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
private class CurlMultiState extends ManagedHandle
{
	public final native = new CurlNativeMulti();
	public final members:Array<CURL> = [];
}
#end
#end
