import openfl.filesystem.File;

/** Missing-path stat must not populate the reference's initially empty cache. */
@:access(openfl.filesystem.File)
class PinnedFileStatProbe {
	static function main():Void {
		var root = File.createTempDirectory();
		root.createDirectory();
		try {
			var path = root.nativePath + File.separator + "absent.txt";
			var nativeStat:Dynamic;
			try {
				var stat = sys.FileSystem.stat(path);
				nativeStat = {threw: false, createdTime: stat.ctime.getTime()};
			} catch (_:Dynamic) {
				nativeStat = {threw: true};
			}
			check(File.__flightStat(path) == null, "Flight host returns null for a missing path");
			var cached = new File(path);
			check(cached.creationDate == null && cached.modificationDate == null && cached.size == 0,
				"missing File starts with null dates and zero size");
			File.saveText(path, "flight");
			check(cached.exists && cached.creationDate == null && cached.modificationDate == null && cached.size == 0,
				"external write does not refresh a clean metadata cache");
			check(!cached.__fileStatsDirty, "cache remains clean");
			var stat = File.__flightStat(path);
			check(stat != null && Date.fromTime(stat.createdTime).getTime() > 0 && stat.size == 6,
				"existing-path Flight metadata round-trips through Date.fromTime");
			var fresh = new File(path);
			check(fresh.creationDate != null && fresh.modificationDate != null && fresh.size == 6,
				"a fresh File observes existing metadata");
			Sys.println(haxe.Json.stringify({nativeMissingStat: nativeStat, missingFlightStatIsNull: true,
				cachedDatesStayNull: true, freshMetadataPresent: true}));
		} catch (error:Dynamic) {
			root.deleteDirectory(true);
			throw error;
		}
		root.deleteDirectory(true);
	}

	static function check(ok:Bool, message:String):Void {
		if (!ok) throw message;
	}
}
