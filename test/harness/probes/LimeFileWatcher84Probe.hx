import lime.system.FileWatcher;
import sys.FileSystem;
import sys.io.File;

/**
	Lime 8.4's FileWatcher on lime-flight's native watcher (efsw, through Lime's FileWatcher.cpp), which Lime's own tests
	reach only from ResourceLeakTest and FrameLoopTest. Run by run-lime-filewatcher-probe.sh, which compares what it
	prints with LimeFileWatcher84Probe.expected. The watcher is pumped here rather than by an application's loop.
	Repeated modify events for one write are folded into one, as inotify gives one for each write the file takes.
**/
class LimeFileWatcher84Probe
{
	static function main()
	{
		final args = Sys.args();
		final dir = haxe.io.Path.join([args.length > 0 ? args[0] : Sys.getCwd(), "lime-filewatcher-probe"]);
		if (FileSystem.exists(dir)) for (f in FileSystem.readDirectory(dir)) FileSystem.deleteFile(dir + "/" + f) else FileSystem.createDirectory(dir);
		final w = new FileWatcher();
		final log:Array<String> = [];
		function note(line:String)
		{
			if (log.length == 0 || log[log.length - 1] != line || !StringTools.startsWith(line, "modify ")) log.push(line);
		}
		w.onAdd.add(p -> note("add " + haxe.io.Path.withoutDirectory(p)));
		w.onDelete.add(p -> note("delete " + haxe.io.Path.withoutDirectory(p)));
		w.onModify.add(p -> note("modify " + haxe.io.Path.withoutDirectory(p)));
		w.onMove.add((a, b) -> note("move " + haxe.io.Path.withoutDirectory(a) + " " + haxe.io.Path.withoutDirectory(b)));
		Sys.println("handle " + (@:privateAccess w.handle != null));
		Sys.println("add " + w.addDirectory(dir, false) + " missing " + w.addDirectory(dir + "/nope", false));
		function pump(seconds:Float)
		{
			final end = haxe.Timer.stamp() + seconds;
			while (haxe.Timer.stamp() < end)
			{
				@:privateAccess w.this_onUpdate(0);
				Sys.sleep(0.01);
			}
		}
		Sys.sleep(0.2);
		File.saveContent(dir + "/a.txt", "x");
		pump(0.5);
		File.saveContent(dir + "/a.txt", "xyz");
		pump(0.5);
		FileSystem.rename(dir + "/a.txt", dir + "/b.txt");
		pump(0.5);
		FileSystem.deleteFile(dir + "/b.txt");
		pump(0.5);
		Sys.println("events " + log.join(", "));
		Sys.println("delivery requested " + lime._internal.flight.FileWatchers.deliveryRequested());
		Sys.println("remove " + w.removeDirectory(dir) + " again " + w.removeDirectory(dir));
		final heard = log.length;
		File.saveContent(dir + "/c.txt", "x");
		pump(0.3);
		Sys.println("heard after remove " + (log.length != heard));
		Sys.println("readd " + w.addDirectory(dir, false));
		w.dispose();
		Sys.println("disposed handle " + (@:privateAccess w.handle) + " add " + w.addDirectory(dir, false));
		FileSystem.deleteFile(dir + "/c.txt");
		FileSystem.deleteDirectory(dir);
	}
}
