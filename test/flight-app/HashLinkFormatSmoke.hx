import haxe.crypto.Md5;
import haxe.crypto.Sha1;
import haxe.io.Bytes;
import haxe.zip.Compress;
import haxe.zip.Uncompress;

/** The Haxe standard library calls that bind HashLink's fmt library, which the application carries (native/fmt) **/
class HashLinkFormatSmoke
{
	static function main():Void
	{
		check(Md5.encode("abc") == "900150983cd24fb0d6963f7d28e17f72", "Md5");
		check(Sha1.encode("abc") == "a9993e364706816aba3e25717850c26c9cd0d89d", "Sha1");
		final text = [for (i in 0...64) "the quick brown fox jumps over the lazy dog"].join(" ");
		final compressed = Compress.run(Bytes.ofString(text), 9);
		check(compressed.length < text.length, "Compress");
		check(Uncompress.run(compressed).toString() == text, "Uncompress");
		Sys.println("PASS HashLink fmt: Md5, Sha1, Compress and Uncompress");
	}

	static function check(condition:Bool, name:String):Void
	{
		if (condition) return;
		Sys.println('FAIL HashLink fmt: $name');
		Sys.exit(1);
	}
}
