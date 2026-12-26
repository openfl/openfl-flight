package lime._internal.flight;

import lime.app.Promise;

#if (js && (html5 || flight_esm))
#if (flight_esm && flight >= "0.6.0")
import flight.esm.HostWeb;
import flight.esm.ImageCodec;
import haxe.io.Bytes;
import js.lib.Uint8Array;
#end
import js.Browser;
import js.html.ImageElement;
import js.html.URL;
import js.lib.Promise;

@:noCompletion
class WebImageCodecs
{
	#if (flight_esm && flight >= "0.6.0")
	public static function decode(bytes:Bytes, ?mimeType:String):Promise<DecodedImagePixels>
	{
		if (bytes == null || bytes.length == 0) return Promise.resolve(null);
		final data = new Uint8Array(bytes.getData(), 0, bytes.length);
		return ImageCodec.decodeImage(HostWeb.webHostImageDecode, data, mimeType).then(decoded -> {
			if (decoded == null) return null;
			final pixels = decoded.data;
			final storage = pixels.byteOffset == 0 && pixels.byteLength == pixels.buffer.byteLength ? pixels.buffer : pixels.slice().buffer;
			return {width: Std.int(decoded.width), height: Std.int(decoded.height), pixels: Bytes.ofData(storage)};
		});
	}

	public static function encodeBitmap(bitmap:flight.esm.types.bitmap.Types.Bitmap, format:String, quality:Float):Bytes
	{
		final data = flight.esm.Bitmap.encodeBitmap(HostWeb.webHostBitmapEncode, bitmap, cast format, quality);
		return data == null ? null : Bytes.ofData(data.slice().buffer);
	}
	#end

	public static function loadElement(source:String):Promise<ImageElement>
	{
		return new Promise((resolve, reject) -> {
			final url = new URL(source, Browser.document.baseURI);
			final image = Browser.document.createImageElement();
			if ((url.protocol == "http:" || url.protocol == "https:") && url.origin != Browser.window.location.origin)
				image.crossOrigin = "anonymous";
			image.onload = _ -> resolve(image);
			image.onerror = _ -> reject("Unable to load image " + source);
			image.src = source;
		});
	}
}
#end
