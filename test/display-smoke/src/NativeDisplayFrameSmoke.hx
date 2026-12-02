import flight.FlightNode;
import openfl.display._internal.FlightDesktopHost;

class NativeDisplayFrameSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length != 1) throw "Supply an empty absolute storage directory.";
		final host = new FlightDesktopHost("OpenFL Flight frame smoke", 160, 100, true, args[0], "openfl-frame-smoke");
		final root = flight.Scene2D.createSprite();
		final manager = flight.Input.createInputManager();
		final state = flight.Input.createInputState();
		final source:flight.InputIngressSource = cast host.inputSource;
		var connection:flight.InputDisposer = null;
		var failure:Null<haxe.Exception> = null;
		try
		{
			SceneContent.addBitmap(root, 0, 0, 160, 100, 0x111111);
			SceneContent.addBitmap(root, 76, 20, 30, 24, 0x29A86F);
			connection = flight.Input.connectInputStateToInputManager(state, manager);
			if (connection == null) throw "Flight could not connect mouse input state.";
			flight.Input.attachPointerInput(cast host.inputIngress, manager, source, null);

			if (!host.pump() || !host.renderScene(root)) throw "Flight did not submit the first frame.";
			Sys.println("OPENFL_FLIGHT_NATIVE_FRAME_READY");

			final deadline = Sys.time() + 10;
			var sawClick = false;
			while (Sys.time() < deadline && host.pump())
			{
				if (!host.renderScene(root)) throw "Flight failed to submit a frame.";
				if (flight.Input.isInputPointerButtonDown(state, 0, 0))
				{
					sawClick = true;
					break;
				}
				Sys.sleep(0.01);
			}
			if (!sawClick) throw "The Flight host did not deliver a mouse button press.";
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}

		if (connection != null)
		{
			flight.Input.detachPointerInput(manager, source);
			flight.Input.freeInputDisposer(connection);
		}
		flight.Input.freeInputManagerRef(cast manager);
		flight.Input.freeInputStateRef(cast state);
		host.close();
		root.free();
		if (failure != null) throw failure;
		Sys.println("PASS native Winit frame and mouse ingress");
	}

}

private class SceneContent
{
	public static function addBitmap(root:FlightNode, x:Int, y:Int, width:Int, height:Int, color:Int):Void
	{
		var bitmap = flight.Bitmap.createBitmap(width, height, haxe.Int64.make(0, (color << 8) | 0xFF));
		var source = BitmapTextureAbi.fromBitmap(bitmap);
		flight.Bitmap.freeBitmapRef(bitmap);

		var texture = flight.Texture.createTexture(null);
		BitmapTextureAbi.setSource(texture, source);
		flight.Texture.freeTextureSourceRef(cast source);

		var sprite = flight.Scene2D.createSprite();
		var assigned = BitmapTextureAbi.setSpriteTexture(sprite, texture);
		flight.Image.freeTextureRef(texture);
		if (!assigned)
		{
			sprite.free();
			throw "Could not attach the bitmap texture.";
		}

		var matrix = flight.Geometry.createMatrix(1, 0, 0, 1, x, y);
		flight.Node.setNodeLocalMatrix(sprite, matrix);
		flight.Geometry.freeMatrix(matrix);
		FlightNode.freeNullable(flight.Node.addNodeChild(root, sprite));
		sprite.free();
	}
}

#if cpp
@:include("flight_ffi.h")
#end
private extern class BitmapTextureAbi
{
	#if hl @:hlNative("flight", "flight_bitmap_as_texture_source") #else @:native("flight_bitmap_as_texture_source") #end
	static function fromBitmap(bitmap:flight.Bitmap):flight.TextureSourceRef;

	#if hl @:hlNative("flight", "flight_set_texture_source__texture") #else @:native("flight_set_texture_source__texture") #end
	static function setSource(texture:flight.Texture, source:flight.TextureSourceRef):Void;

	#if hl @:hlNative("flight", "flight_set_sprite_texture") #else @:native("flight_set_sprite_texture") #end
	static function setSpriteTexture(sprite:FlightNode, texture:flight.Texture):Bool;
}
