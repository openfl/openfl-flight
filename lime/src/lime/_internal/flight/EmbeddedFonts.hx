package lime._internal.flight;

import haxe.io.Bytes;
import haxe.crypto.Sha256;
#if (js && flight_esm)
import flight.esm.HostWeb;
import js.html.FontFace;
import js.html.FontFaceLoadStatus;
import js.lib.Uint8Array;
#elseif (flight >= "0.6.0" && (hl || cpp))
import flight.HostText.createTextHost;
import flight.HostText.loadFontBytesWithTextHost;
import flight.TextHost;
import flight.TextHostUint8Pointer;
#end

/** Registers embedded fonts on the Flight host shared by the two facades. **/
@:noCompletion
class EmbeddedFonts
{
	public static function generatedName(bytes:Bytes, length:Int):String
	{
		return "OpenFL " + Sha256.make(bytes.sub(0, length)).toHex();
	}

	#if (js && flight_esm)
	public static function register(bytes:Bytes, name:String):FontFace
	{
		final face = new FontFace(name, new Uint8Array(bytes.getData(), 0, bytes.length));
		if (face.status != FontFaceLoadStatus.LOADED)
		{
			face.loaded.catchError(_ -> null);
			return null;
		}
		HostWeb.webHostFontLoading.addFontFace(face);
		HostWeb.clearCanvasTextShaperBackendCache(HostWeb.webHostTextShaper);
		return face;
	}
	#elseif (flight >= "0.6.0" && (hl || cpp))
	private static var textHost:TextHost;

	public static function host():TextHost
	{
		if (textHost == null) textHost = createTextHost(null);
		return textHost;
	}

	public static function register(bytes:Bytes, name:String):Bool
	{
		final data = bytes.getData();
		final pointer:TextHostUint8Pointer = #if hl cast data.bytes #else cast cpp.Pointer.ofArray(data).raw #end;
		final text = host();
		return text != null && loadFontBytesWithTextHost(text, name, pointer, bytes.length, null);
	}
	#end
}
