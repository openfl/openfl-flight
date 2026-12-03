import haxe.crypto.Base64;
import haxe.io.Bytes;
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.NativeImageCodecs;
import openfl.utils.ByteArray;

class NativeImageCodecSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length != 1) throw "Supply a directory for the native image codec smoke assets.";
		final base64 = "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAAEUlEQVR4nGNQcEhoeNDg8B8ADggD4H1wzf8AAAAASUVORK5CYII=";
		final png = Base64.decode(base64);
		final decoded = NativeImageCodecs.decode(png);
		if (decoded == null || decoded.width != 2 || decoded.height != 1 || decoded.pixels.toHex() != "20406080e08040ff")
			throw "Native PNG decode lost dimensions, RGBA bytes or straight alpha.";
		final explicitMime = NativeImageCodecs.decodeBase64(base64, "image/png");
		if (explicitMime == null || explicitMime.pixels.toHex() != decoded.pixels.toHex()) throw "Native explicit MIME decode failed.";
		final path = haxe.io.Path.join([args[0], "native-codec-sample.png"]);
		if (sys.FileSystem.exists(path)) throw "Use an empty directory for the native image codec smoke assets.";
		sys.io.File.saveBytes(path, png);
		final file = NativeImageCodecs.decodeFile(path);
		if (file == null || file.pixels.toHex() != decoded.pixels.toHex()) throw "Native file decode failed.";
		sys.FileSystem.deleteFile(path);
		if (NativeImageCodecs.decodeFile(path) != null) throw "A missing file was accepted.";
		if (NativeImageCodecs.decode(Bytes.ofHex("89504e47"), "image/png") != null) throw "A truncated PNG was accepted.";
		final jpeg = NativeImageCodecs.decodeBase64("/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEB"
			+ "AQEBAQEBAQEBAQEBAQEBAQH/2wBDAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEB"
			+ "AQEBAQEBAQEBAQEBAQH/wAARCAABAAIDAREAAhEBAxEB/8QAFAABAAAAAAAAAAAAAAAAAAAACP/EABQQAQAAAAAAAAAAAAAA"
			+ "AAAAAAD/xAAUAQEAAAAAAAAAAAAAAAAAAAAJ/8QAFBEBAAAAAAAAAAAAAAAAAAAAAP/aAAwDAQACEQMRAD8AVAfzUP/Z");
		if (jpeg == null || jpeg.width != 2 || jpeg.height != 1 || jpeg.pixels.get(3) != 255 || Math.abs(jpeg.pixels.get(0) - 224) > 2)
			throw "Native JPEG decode failed.";
		final bitmap = BitmapStorage.createPremultiplied(decoded.width, decoded.height, 0);
		final rawAlpha = ByteArray.fromBytes(Bytes.ofHex("0040"));
		rawAlpha.position = 1;
		NativeImageCodecs.writeBitmap(decoded, bitmap, rawAlpha);
		final first = BitmapStorage.read(bitmap, 0, 0);
		final second = BitmapStorage.read(bitmap, 1, 0);
		BitmapStorage.dispose(bitmap);
		if (first != 0x08101840 || second != 0xE08040FF || rawAlpha.position != 2) throw "Native bitmap alpha merge or premultiplication failed.";
		Sys.println("PASS Flight native PNG and JPEG decode from bytes, base64 and file, including a bitmap alpha plane");
	}
}
