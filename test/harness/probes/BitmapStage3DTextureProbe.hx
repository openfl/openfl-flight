import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.textures.RectangleTexture;
import openfl.display3D.textures.TextureBase;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.geom.Rectangle;
#if harness_capture
import lime.utils.UInt8Array;
#else
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

class BitmapStage3DTextureProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow({width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final layer = window.stage.stage3Ds[0];
		layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			try exercise(layer.context3D) catch (error:Dynamic)
			{
				trace(error);
				throw error;
			}
			#if js
			js.Browser.document.body.dataset.bitmapStage3dTexture = "pass";
			#else
			Sys.println("PASS BitmapData Stage3D texture updates");
			#end
			window.close();
		});
		layer.requestContext3D();
		#if sys
		app.exec();
		#end
	}

	static function exercise(context:Context3D):Void
	{
		final bitmap = new BitmapData(3, 2, false, 0xFFFF0000);
		final texture = bitmap.getTexture(context);
		expectPixel(context, texture, 0, 0xFF0000FF, "initial pixel");
		if (bitmap.getTexture(context) != texture) throw "An unchanged bitmap must reuse its Stage3D texture.";

		bitmap.fillRect(new Rectangle(1, 0, 2, 1), 0xFF00FF00);
		if (bitmap.getTexture(context) != texture) throw "A pixel mutation must update the existing Stage3D texture.";
		expectPixel(context, texture, 1, 0x00FF00FF, "pixel updated by fillRect");
		expectPixel(context, texture, 0, 0xFF0000FF, "pixel outside fillRect");
		bitmap.setPixel32(0, 0, 0xFF0000FF);
		if (bitmap.getTexture(context) != texture) throw "A second revision must keep the texture identity.";
		expectPixel(context, texture, 0, 0x0000FFFF, "pixel updated by setPixel32");

		final replacement = new BitmapData(3, 2, false, 0xFFFFFF00);
		(cast texture : RectangleTexture).uploadFromBitmapData(replacement);
		if (bitmap.getTexture(context) != texture) throw "Looking up an unchanged bitmap must preserve the texture.";
		expectPixel(context, texture, 0, 0xFFFF00FF, "unchanged bitmap did not reupload");

		final wrapper = BitmapData.fromTexture(texture);
		if (wrapper.getTexture(context) != texture) throw "A bitmap created from a texture must retain that texture.";
		wrapper.dispose();
		expectPixel(context, texture, 0, 0xFFFF00FF, "texture remains valid after wrapper disposal");
	}

	static function expectPixel(context:Context3D, texture:TextureBase, x:Int, expected:Int, label:String):Void
	{
		final gl = @:privateAccess context.gl;
		final previous = gl.getParameter(gl.FRAMEBUFFER_BINDING);
		final name = #if harness_capture @:privateAccess texture.__textureID #else @:privateAccess texture.__glTexture #end;
		final framebuffer = gl.createFramebuffer();
		gl.bindFramebuffer(gl.FRAMEBUFFER, framebuffer);
		gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, name, 0);
		if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) != gl.FRAMEBUFFER_COMPLETE) throw "Bitmap texture framebuffer is incomplete.";
		final pixels = new UInt8Array(4);
		#if harness_capture
		gl.readPixels(x, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		#else
		Stage3DGL.readPixels(gl, x, 0, 1, 1, pixels);
		#end
		gl.bindFramebuffer(gl.FRAMEBUFFER, previous);
		gl.deleteFramebuffer(framebuffer);
		final actual = (pixels[0] << 24) | (pixels[1] << 16) | (pixels[2] << 8) | pixels[3];
		if (actual != expected) throw '$label expected ${StringTools.hex(expected, 8)}, got ${StringTools.hex(actual, 8)}.';
	}
}
