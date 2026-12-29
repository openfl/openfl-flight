package lime.media.openal._internal;

/**
	The one lock the OpenAL emulation's state is kept under. OpenAL Soft may be called from any thread, and Lime's video
	source feeds its sound from one of its own, so every OpenAL and ALC entry point takes it (OpenALLockMacro), as does
	anything else that changes OpenAL objects, such as a source's voice ending on the desktop services' pump. It is
	re-entrant, so an entry point that calls another holds it once more.
**/
@:noCompletion
class OpenALLock
{
	#if openfl_flight_native_host
	#if target.threaded
	private static final mutex = new sys.thread.Mutex();
	#end
	#end

	public static inline function acquire():Void
	{
		#if openfl_flight_native_host
		#if target.threaded
		mutex.acquire();
		#end
		#end
	}

	public static inline function release():Void
	{
		#if openfl_flight_native_host
		#if target.threaded
		mutex.release();
		#end
		#end
	}

	/** Runs `action` holding the lock. **/
	public static function run(action:Void->Void):Void
	{
		acquire();
		try
		{
			action();
		}
		catch (e:haxe.Exception)
		{
			release();
			throw e;
		}
		release();
	}
}
