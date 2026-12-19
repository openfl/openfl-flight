package lime._internal.format;

import haxe.io.Bytes;
import lime.graphics.Image;
import lime.graphics.ImageFileFormat;

/**
	Lime 8.4's JPEG codec, on Flight's image codecs: the native decoder Lime calls through CFFI is Flight's on the
	desktop, and encoding goes through Image.encode, which already writes JPEG with Flight.
**/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class JPEG
{
	public static function decodeBytes(bytes:Bytes, decodeData:Bool = true):Image
	{
		if (!ImageCodecs.isJPEG(bytes)) return null;
		final image = Image.fromBytes(bytes);
		if (image == null || decodeData) return image;
		return ImageCodecs.header(image.width, image.height, image.transparent);
	}

	public static function decodeFile(path:String, decodeData:Bool = true):Image
	{
		#if sys
		if (path == null || !sys.FileSystem.exists(path)) return null;
		return decodeBytes(sys.io.File.getBytes(path), decodeData);
		#else
		return null;
		#end
	}

	public static function encode(image:Image, quality:Int):Bytes
	{
		return image == null ? null : image.encode(ImageFileFormat.JPEG, quality);
	}
}
