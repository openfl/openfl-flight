import flight.HostSdl.createGlScreenRenderTarget;
import flight.HostSdl.createSdlHost;
import flight.HostSdl.createSdlHostOptions;
import flight.HostSdl.destroySdlHost;
#if hl
import flight.HostSdl.explainSdlHostFailure;
#end
import flight.HostSdl.freeGlScreenRenderTarget;
import flight.HostSdl.freeSdlHostOptions;
import flight.HostSdl.presentSdlHostGl;
import flight.HostSdl.readSdlHostGlPixels;
import haxe.io.Bytes;
import openfl.display._internal.FlightSdlGlFrame;

#if cpp
@:cppFileCode('#include "flight_ffi.h"')
#end
class Stage3DSdlHostProbe
{
	static function main():Void
	{
		var options = createSdlHostOptions("OpenFL SDL GL probe", 32, 32, true);
		var host = createSdlHost(options);
		freeSdlHostOptions(options);
		if (host == null)
		{
			#if hl
			var reason = explainSdlHostFailure();
			#else
			// The generated hxcpp binding uses a const pointer for this owned string.
			var message:cpp.Star<cpp.Char> = untyped __cpp__("flight_explain_sdl_host_failure()");
			var reason:String = message == null ? null : (cast message : cpp.ConstCharStar);
			if (message != null) untyped __cpp__("flight_free_string({0})", message);
			#end
			throw reason == null ? "Unable to create the Flight SDL GL host" : 'Unable to create the Flight SDL GL host: $reason';
		}

		function checkPixel(x:Int, y:Int, expected:String):Void
		{
			var pixels = Bytes.alloc(4);
			#if hl
			var pointer = pixels.getData().bytes;
			#else
			var pointer = cpp.Pointer.ofArray(pixels.getData()).raw;
			#end
			if (!readSdlHostGlPixels(host, x, y, 1, 1, cast pointer, pixels.length)) throw "Flight SDL GL readback failed";
			if (pixels.toHex() != expected) throw 'Unexpected SDL GL pixel at ($x, $y). Expected $expected, got ${pixels.toHex()}.';
		}

		var root = flight.Scene2D.createSprite();
		try
		{
			var frame = FlightSdlGlFrame.create(host);
			var target = createGlScreenRenderTarget(host, 32, 32);
			if (target == null) throw "Unable to create the Flight GL screen target";
			NativeBitmapSceneContent.addBitmap(root, 0, 0, 32, 32, 0x0000FF);
			NativeBitmapSceneContent.addBitmap(root, 12, 12, 8, 8, 0xFF0000);
			if (!frame.render(target, root)) throw "Flight could not render the GL display list";

			var callbackError = new haxe.Exception("Interrupted SDL GL frame");
			try
			{
				frame.render(target, root, () -> throw callbackError);
				throw "Flight swallowed the before-display-list error";
			}
			catch (error:Dynamic)
			{
				if (error != callbackError) throw error;
			}

			// Use a different scene color to test that the hook runs before the display list.
			NativeBitmapSceneContent.addBitmap(root, 12, 12, 8, 8, 0x00FF00);
			var sampledBeforeDraw = false;
			if (!frame.render(target, root, function():Void {
				checkPixel(16, 16, "ff0000ff");
				sampledBeforeDraw = true;
			})) throw "Flight could not render the next GL display list";
			if (!sampledBeforeDraw) throw "Flight skipped the before-display-list hook";
			checkPixel(16, 16, "00ff00ff");
			checkPixel(1, 1, "0000ffff");
			if (!presentSdlHostGl(host)) throw "Flight SDL GL present failed";
			frame.close();
			freeGlScreenRenderTarget(target);
		}
		catch (error:Dynamic)
		{
			destroySdlHost(host);
			root.free();
			throw error;
		}
		destroySdlHost(host);
		root.free();
		Sys.println("PASS Flight SDL GL host, display-list ordering, readback, and present");
	}
}
