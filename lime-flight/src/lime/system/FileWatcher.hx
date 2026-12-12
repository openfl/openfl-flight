package lime.system;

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
