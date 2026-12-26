package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	Folders watched for files added, deleted, changed and moved, as Lime 8.4's native library watches them with efsw
	(native/file-watcher, over native/thirdparty/lime/system and native/thirdparty/efsw). A watcher is named by an id
	of `create`'s; its native watcher, and the thread that watches, exist only while it watches a folder.
**/
@:noCompletion
class FileWatchers
{
	private static var nextID = 1;

	/** An id for a new watcher, which holds nothing native until it watches a folder **/
	public static function create():Int
	{
		return nextID++;
	}

	/** Starts watching `directory`: the watch's id, or one of efsw's errors, below zero **/
	public static function add(watcher:Int, directory:String, recursive:Bool):Int
	{
		final path = Bytes.ofString(directory + "\x00");
		#if cpp
		// Starting the watcher's thread, during which the collector may run
		cpp.vm.Gc.enterGCFreeZone();
		final result = FileWatcherAbi.add(watcher, pointer(path), recursive);
		cpp.vm.Gc.exitGCFreeZone();
		return result;
		#else
		return FileWatcherAbi.add(watcher, pointer(path), recursive);
		#end
	}

	/** Stops a watch. Once the watcher watches nothing, its thread ends and what it had not given is dropped **/
	public static function remove(watcher:Int, watch:Int):Void
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		FileWatcherAbi.remove(watcher, watch);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		FileWatcherAbi.remove(watcher, watch);
		#end
	}

	/** Stops every watch of the watcher **/
	public static function dispose(watcher:Int):Void
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		FileWatcherAbi.dispose(watcher);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		FileWatcherAbi.dispose(watcher);
		#end
	}

	/** What the watcher heard since the last take: directory, file, action and old file of each, or null for nothing **/
	public static function take(watcher:Int):Null<Array<Array<String>>>
	{
		var length = FileWatcherAbi.take(watcher, null, 0);
		if (length <= 0) return null;

		while (true)
		{
			final bytes = Bytes.alloc(length);
			final needed = FileWatcherAbi.take(watcher, pointer(bytes), length);
			// More came between the two takes
			if (needed > length)
			{
				length = needed;
				continue;
			}
			final events = [];
			for (record in bytes.getString(0, needed).split("\x1E"))
			{
				if (record.length > 0) events.push(record.split("\x1F"));
			}
			return events;
		}
	}

	/** Whether any watcher heard something since the last call **/
	public static function deliveryRequested():Bool
	{
		return FileWatcherAbi.deliveryRequested();
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/file-watcher", "flighthost_file_watcher", null, null, ["efsw"]))
#if cpp
@:include("flighthost_file_watcher.h")
#end
private extern class FileWatcherAbi
{
	#if hl @:hlNative("flighthost_file_watcher", "add") #else @:native("flighthost_file_watcher_add") #end
	static function add(watcher:Int, directory:BytePointer, recursive:Bool):Int;

	#if hl @:hlNative("flighthost_file_watcher", "remove") #else @:native("flighthost_file_watcher_remove") #end
	static function remove(watcher:Int, watch:Int):Void;

	#if hl @:hlNative("flighthost_file_watcher", "dispose") #else @:native("flighthost_file_watcher_dispose") #end
	static function dispose(watcher:Int):Void;

	#if hl @:hlNative("flighthost_file_watcher", "take") #else @:native("flighthost_file_watcher_take") #end
	static function take(watcher:Int, buffer:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flighthost_file_watcher", "delivery_requested") #else @:native("flighthost_file_watcher_delivery_requested") #end
	static function deliveryRequested():Bool;
}
#end
