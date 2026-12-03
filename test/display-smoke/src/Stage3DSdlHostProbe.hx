import flight.HostSdl.readSdlHostGlPixels;
import haxe.io.Bytes;
import openfl.display._internal.BitmapSpriteTexture;
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.display._internal.TileNodes;
import openfl.geom.Rectangle;

@:access(openfl.display._internal.FlightDesktopHost)
class Stage3DSdlHostProbe
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length != 1) throw "Supply an absolute SDL service storage directory.";
		final host = new FlightDesktopHost("OpenFL SDL GL probe", 32, 32, true, args[0], "openfl-sdl-smoke");

		function checkPixel(x:Int, y:Int, expected:String):Void
		{
			var pixels = Bytes.alloc(4);
			#if hl
			var pointer = pixels.getData().bytes;
			#else
			var pointer = cpp.Pointer.ofArray(pixels.getData()).raw;
			#end
			if (!readSdlHostGlPixels(host.sdlWindow, x, y, 1, 1, cast pointer, pixels.length)) throw "Flight SDL GL readback failed";
			if (pixels.toHex() != expected) throw 'Unexpected SDL GL pixel at ($x, $y). Expected $expected, got ${pixels.toHex()}.';
		}

		var root = flight.Scene2D.createSprite();
		try
		{
			if (host.backend != FlightDesktopBackend.SDL || FlightDesktopHost.current != host) throw "SDL GL is not the default desktop host.";
			var frameCount = 0;
			host.run(delta -> {
				if (delta < 0) throw "The desktop frame clock ran backwards.";
				return ++frameCount < 2;
			}, () -> 60);
			if (frameCount != 2) throw "Flight SDL did not run the desktop frame loop.";
			NativeBitmapSceneContent.addBitmap(root, 0, 0, 32, 32, 0x0000FF);
			NativeBitmapSceneContent.addBitmap(root, 12, 12, 8, 8, 0xFF0000);
			if (!host.drawGlScene(root)) throw "Flight could not render the GL display list";

			var callbackError = new haxe.Exception("Interrupted SDL GL frame");
			try
			{
				host.renderScene(root, () -> throw callbackError);
				throw "Flight swallowed the before-display-list error";
			}
			catch (error:Dynamic)
			{
				if (error != callbackError) throw error;
			}

			// Use a different scene color to test that the hook runs before the display list.
			NativeBitmapSceneContent.addBitmap(root, 12, 12, 8, 8, 0x00FF00);
			var sampledBeforeDraw = false;
			if (!host.drawGlScene(root, function():Void {
				checkPixel(16, 16, "ff0000ff");
				sampledBeforeDraw = true;
			})) throw "Flight could not render the next GL display list";
			if (!sampledBeforeDraw) throw "Flight skipped the before-display-list hook";
			checkPixel(16, 16, "00ff00ff");
			checkPixel(1, 1, "0000ffff");
			var group = TileNodes.createContainer();
			var tile = flight.Scene2D.createSprite();
			var atlas = BitmapStorage.createPremultiplied(16, 8, 0xffff00ff);
			BitmapStorage.fill(atlas, new Rectangle(8, 0, 8, 8), 0x00ffffff);
			BitmapSpriteTexture.assign(tile, atlas, false, new Rectangle(8, 0, 8, 8));
			BitmapStorage.dispose(atlas);
			TileNodes.addAt(group, tile, 0);
			TileNodes.add(root, group);
			if (!host.drawGlScene(root)) throw "Flight could not render the tile texture region";
			checkPixel(4, 28, "00ffffff");
			checkPixel(12, 28, "0000ffff");
			TileNodes.remove(group, tile);
			tile.free();
			group.free();
			if (!host.renderScene(root)) throw "Flight SDL GL present failed";
		}
		catch (error:Dynamic)
		{
			host.close();
			root.free();
			throw error;
		}
		host.close();
		host.close();
		if (FlightDesktopHost.current != null || host.pump() || host.renderScene(root)) throw "The closed SDL desktop host still accepts work.";
		root.free();
		Sys.println("PASS Flight SDL GL host, display-list ordering, readback, and present");
	}
}
