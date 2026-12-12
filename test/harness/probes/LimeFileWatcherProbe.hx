import lime.app.Application;
import lime.system.FileWatcher;

class LimeFileWatcherProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final watcher = new FileWatcher();
		#if (sys && lime_cffi)
		final directory = Sys.args()[0];
		final app = new Application();
		final events:Array<String> = [];
		watcher.onAdd.add(path -> events.push("add:" + path));
		watcher.onDelete.add(path -> events.push("delete:" + path));
		watcher.onModify.add(path -> events.push("modify:" + path));
		watcher.onMove.add((oldPath, path) -> events.push("move:" + oldPath + ":" + path));

		final nested = directory + "/nested";
		sys.FileSystem.createDirectory(nested);
		if (watcher.addDirectory(directory + "/missing") || !watcher.addDirectory(directory) || watcher.addDirectory(directory))
			throw "Unexpected result while adding a directory.";

		final oldPath = nested + "/old.txt";
		final newPath = nested + "/new.txt";
		sys.io.File.saveContent(oldPath, "first");
		awaitEvent(app, events, "add:" + oldPath);
		sys.io.File.saveContent(oldPath, "changed length");
		awaitEvent(app, events, "modify:" + oldPath);
		sys.FileSystem.rename(oldPath, newPath);
		awaitEvent(app, events, 'move:$oldPath:$newPath');
		sys.FileSystem.deleteFile(newPath);
		awaitEvent(app, events, "delete:" + newPath);

		if (!watcher.removeDirectory(directory) || watcher.removeDirectory(directory) || !watcher.addDirectory(directory, false))
			throw "Unexpected result while removing or re-adding a directory.";
		events.resize(0);
		sys.io.File.saveContent(oldPath, "Lime always watches nested directories");
		awaitEvent(app, events, "add:" + oldPath);
		sys.FileSystem.deleteFile(oldPath);
		watcher.removeDirectory(directory);
		awaitEvent(app, events, "delete:" + oldPath, false);
		sys.FileSystem.deleteDirectory(nested);
		Sys.println("PASS Lime FileWatcher lifecycle and directory events");
		#else
		if (watcher.addDirectory(".") || watcher.removeDirectory(".")) throw "A disabled FileWatcher should reject directory operations.";
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime FileWatcher disabled target");
		#end
		#end
	}

	#if (sys && lime_cffi)
	static function awaitEvent(app:Application, events:Array<String>, event:String, expected:Bool = true):Void
	{
		final deadline = haxe.Timer.stamp() + (expected ? 2.0 : 0.15);
		while (!events.contains(event) && haxe.Timer.stamp() < deadline)
		{
			Sys.sleep(0.02);
			app.onUpdate.dispatch(20);
		}
		if (events.contains(event) != expected) throw 'Unexpected watch event result for "$event". Received $events.';
		events.resize(0);
	}
	#end
}
