package lime.system;

#if (lime >= "8.4.0-rc.1")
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
#else
#if (!lime_doc_gen || lime_cffi)
import lime.app.Event;
#if (sys && lime_cffi && !macro)
import haxe.io.Path;
import lime.app.Application;
import sys.FileStat;
import sys.FileSystem;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class FileWatcher
{
	public var onAdd = new Event<String->Void>();
	public var onDelete = new Event<String->Void>();
	public var onModify = new Event<String->Void>();
	public var onMove = new Event<String->String->Void>();

	#if (sys && lime_cffi && !macro)
	private final watches = new Map<String, DirectoryWatch>();
	private var application:Application;
	#end

	public function new() {}

	public function addDirectory(path:String, recursive:Bool = true):Bool
	{
		#if (sys && lime_cffi && !macro)
		if (path == null || !FileSystem.isDirectory(path)) return false;
		final absolute = FileSystem.fullPath(path);
		for (watch in watches)
		{
			if (watch.directory == absolute) return false;
		}
		// Lime 8.3.2 always enables recursive watching in its native backend.
		final watch = new DirectoryWatch(path, absolute);
		final entries = watch.scan();
		if (entries == null) return false;
		watch.entries = entries;
		watches.set(path, watch);
		if (application == null && Application.current != null)
		{
			application = Application.current;
			application.onUpdate.add(update);
		}
		return true;
		#else
		return false;
		#end
	}

	public function removeDirectory(path:String):Bool
	{
		#if (sys && lime_cffi && !macro)
		if (!watches.remove(path)) return false;
		if (!watches.keys().hasNext() && application != null)
		{
			application.onUpdate.remove(update);
			application = null;
		}
		return true;
		#else
		return false;
		#end
	}

	#if (sys && lime_cffi && !macro)
	private function update(_):Void
	{
		final active = [for (watch in watches) watch];
		for (watch in active)
		{
			if (watches.get(watch.path) != watch) continue;
			final changes = watch.changes();
			for (change in changes)
			{
				if (watches.get(watch.path) != watch) break;
				switch (change)
				{
					case Added(path): onAdd.dispatch(path);
					case Deleted(path): onDelete.dispatch(path);
					case Modified(path): onModify.dispatch(path);
					case Moved(from, to): onMove.dispatch(from, to);
				}
			}
		}
	}
	#end
}

#if (sys && lime_cffi && !macro)
private enum WatchChange
{
	Added(path:String);
	Deleted(path:String);
	Modified(path:String);
	Moved(from:String, to:String);
}

private typedef DirectoryEntry =
{
	final stat:FileStat;
	final directory:Bool;
}

private class DirectoryWatch
{
	public final path:String;
	public final directory:String;
	public var entries:Map<String, DirectoryEntry>;

	public function new(path:String, directory:String)
	{
		this.path = path;
		this.directory = directory;
	}

	public function scan():Map<String, DirectoryEntry>
	{
		final result = new Map<String, DirectoryEntry>();
		if (!FileSystem.exists(directory)) return result;
		final visited = new Map<String, Bool>();
		try readDirectory(directory, path, result, visited) catch (_:Dynamic) return null;
		return result;
	}

	private function readDirectory(absolute:String, display:String, result:Map<String, DirectoryEntry>, visited:Map<String, Bool>):Void
	{
		final resolved = FileSystem.fullPath(absolute);
		if (visited.exists(resolved)) return;
		visited.set(resolved, true);
		for (name in FileSystem.readDirectory(absolute))
		{
			final fullName = Path.join([absolute, name]);
			final displayName = Path.join([display, name]);
			final stat = try FileSystem.stat(fullName) catch (_:Dynamic) continue;
			final isDirectory = (stat.mode & 0xF000) == 0x4000;
			result.set(displayName, {stat: stat, directory: isDirectory});
			if (isDirectory) readDirectory(fullName, displayName, result, visited);
		}
	}

	public function changes():Array<WatchChange>
	{
		final next = scan();
		if (next == null) return [];
		final changes:Array<WatchChange> = [];
		final byIdentity = new Map<String, String>();
		for (name => entry in entries)
		{
			if (!next.exists(name))
			{
				final identity = entryIdentity(entry);
				if (identity != null) byIdentity.set(identity, name);
			}
		}
		final moved = new Map<String, Bool>();
		for (name => entry in next)
		{
			final prior = entries.get(name);
			if (prior == null)
			{
				final identity = entryIdentity(entry);
				final from = identity == null ? null : byIdentity.get(identity);
				if (from == null) changes.push(Added(name));
				else
				{
					changes.push(Moved(from, name));
					moved.set(from, true);
					byIdentity.remove(identity);
				}
			}
			else if (!entry.directory && hasChanged(prior.stat, entry.stat))
			{
				changes.push(Modified(name));
			}
		}
		for (name in entries.keys())
		{
			if (!next.exists(name) && !moved.exists(name)) changes.push(Deleted(name));
		}
		entries = next;
		return changes;
	}

	private static function entryIdentity(entry:DirectoryEntry):String
	{
		final stat = entry.stat;
		return stat.ino == 0 || (!entry.directory && stat.nlink != 1) ? null : stat.dev + ":" + stat.ino;
	}

	private static function hasChanged(prior:FileStat, current:FileStat):Bool
	{
		return prior.ino != current.ino || prior.size != current.size || prior.mode != current.mode
			|| prior.mtime.getTime() != current.mtime.getTime();
	}
}
#end
#end
#end
