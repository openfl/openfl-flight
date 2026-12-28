package lime.system;

// Lime 8.4.0-rc.1's FileWatcher (MIT), over lime._internal.flight.FileWatchers: Lime's native watcher and efsw
#if (!lime_doc_gen || lime_cffi)
import lime.app.Application;
import lime.app.Event;

/**
	Watches folders for files added, deleted, changed and moved, and reports
	them on the main thread, in the application's updates.

	While it watches a folder, the application keeps it. Once it watches none,
	after `removeDirectory()` of each or `dispose()`, it holds no thread and
	can be collected.
**/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeApplication)
@:access(lime.app.Application)
class FileWatcher
{
	public var onAdd = new Event<String->Void>();
	public var onDelete = new Event<String->Void>();
	public var onModify = new Event<String->Void>();
	public var onMove = new Event<String->String->Void>();

	// lime-flight: the watcher's id in lime._internal.flight.FileWatchers, whose native watcher exists only while it watches
	@:noCompletion private var handle:Dynamic;
	@:noCompletion private var __hasUpdate:Bool;
	// The watchers that are watching something, while which the loop polls for their events
	@:noCompletion private static var __watching = 0;
	@:noCompletion private var __ids:Map<String, Int>;
	// Given to each update, so the native watcher holds nothing that keeps this one (#2729)
	@:noCompletion private var __onChange:Dynamic;

	public function new()
	{
		#if (lime_cffi && !macro)
		handle = lime._internal.flight.FileWatchers.create();
		__ids = new Map();
		__onChange = this_onChange;
		#end
	}

	/**
		Starts watching `path`. Returns `false` when it can't be watched, where
		there is no native watcher, or once this is disposed of.
	**/
	public function addDirectory(path:String, recursive:Bool = true):Bool
	{
		#if (lime_cffi && !macro)
		if (handle == null || path == null) return false;

		var id:Int = lime._internal.flight.FileWatchers.add(handle, path, recursive);

		if (id >= 0)
		{
			if (!__hasUpdate && Application.current != null)
			{
				Application.current.onUpdate.add(this_onUpdate);
				Application.current.__onDeliver.add(this_onDeliver);
				__hasUpdate = true;
				__watching++;

				// Lime's watcher asks for a delivery between frames as it hears something; lime-flight's loop asks
				// flighthost on each look for events
				lime._internal.backend.native.NativeApplication.__pollFileWatchers = pollDelivery;
			}

			__ids[path] = id;
			return true;
		}
		else
		{
			// throw error?
			// FileNotFound	= -1,
			// FileRepeated	= -2,
			// FileOutOfScope	= -3,
			// FileNotReadable	= -4,
			// FileRemote		= -5, /** Directory in remote file system ( create a generic FileWatcher instance to watch this directory ). */
		}
		#end

		return false;
	}

	/**
		Stops watching every folder, and lets go of the native watcher, whose
		thread has ended. Once disposed of, `addDirectory()` returns `false`.
	**/
	public function dispose():Void
	{
		#if (lime_cffi && !macro)
		if (handle == null) return;

		for (path in [for (path in __ids.keys()) path])
		{
			removeDirectory(path);
		}

		lime._internal.flight.FileWatchers.dispose(handle);
		handle = null;
		#end
	}

	@:noCompletion private function combine(directory:String, file:String):String
	{
		var trailingSlash = (directory.substr(-1) == "/" || directory.substr(-1) == "\\");
		var startingSlash = (file.substr(0, 1) == "/" || file.substr(0, 1) == "\\");
		var path;

		if (trailingSlash && startingSlash)
		{
			path = directory + file.substr(1);
		}
		else if (!trailingSlash && !startingSlash)
		{
			path = directory + #if windows "\\" #else "/" #end + file;
		}
		else
		{
			path = directory + file;
		}

		return path;
	}

	/**
		Stops watching `path`. Once it watches no folder, the native watcher's
		thread ends.
	**/
	public function removeDirectory(path:String):Bool
	{
		#if (lime_cffi && !macro)
		if (handle != null && __ids.exists(path))
		{
			lime._internal.flight.FileWatchers.remove(handle, __ids[path]);
			__ids.remove(path);

			if (!__ids.keys().hasNext() && __hasUpdate)
			{
				// Nothing else keeps it from now
				Application.current.onUpdate.remove(this_onUpdate);
				Application.current.__onDeliver.remove(this_onDeliver);
				__hasUpdate = false;
				// With no watcher watching, the loop stops polling for them and can sleep again
				if (--__watching == 0) lime._internal.backend.native.NativeApplication.__pollFileWatchers = null;
			}

			return true;
		}
		#end

		return false;
	}

	@:noCompletion private function this_onChange(directory:String, file:String, action:Int, oldFile:String):Void
	{
		var path = combine(directory, file);

		switch (action)
		{
			case 1:
				onAdd.dispatch(path);

			case 2:
				onDelete.dispatch(path);

			case 3:
				onModify.dispatch(path);

			case 4:
				onMove.dispatch(combine(directory, oldFile), path);
		}
	}

	@:noCompletion private function this_onUpdate(_):Void
	{
		#if (lime_cffi && !macro)
		if (handle != null)
		{
			var events = lime._internal.flight.FileWatchers.take(handle);

			if (events != null)
			{
				for (event in events)
				{
					__onChange(event[0], event[1], Std.parseInt(event[2]), event[3]);
				}
			}
		}
		#end
	}

	#if (lime_cffi && !macro)
	@:noCompletion private static function pollDelivery():Void
	{
		if (lime._internal.flight.FileWatchers.deliveryRequested() && Application.current != null) Application.current.__backend.requestDelivery();
	}
	#end

	// What the watcher saw is heard between frames as well, where they come at an idle rate
	@:noCompletion private function this_onDeliver():Void
	{
		this_onUpdate(0);
	}
}
#end
