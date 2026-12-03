import flight.esm.Signals;
import js.Browser;
import js.html.webgl.RenderingContext;
import js.lib.Uint8Array;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.display.Sprite;

class PublicStageBlendWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 110, height: 60, context: {background: 0x666666}});
		final ancestor = new Sprite();
		ancestor.blendMode = MULTIPLY;
		final parent = new Sprite();
		ancestor.addChild(parent);
		Lib.current.addChild(ancestor);

		final shape = new Shape();
		shape.graphics.beginFill(0xAA6655);
		shape.graphics.drawRect(10, 10, 12, 12);
		shape.graphics.endFill();
		parent.addChild(shape);
		final bitmap = new Bitmap(new BitmapData(12, 12, false, 0xFFAA6655));
		bitmap.x = 30;
		bitmap.y = 10;
		bitmap.blendMode = null;
		parent.addChild(bitmap);
		final explicitBlend = new Bitmap(new BitmapData(12, 12, false, 0xFF441111));
		explicitBlend.x = 50;
		explicitBlend.y = 10;
		explicitBlend.blendMode = ADD;
		parent.addChild(explicitBlend);

		final gl = (@:privateAccess window.__webWindow).frame.context;
		final pixel = new Uint8Array(4);
		function check(x:Int, red:Int, green:Int, blue:Int):Void
		{
			gl.readPixels(x, gl.drawingBufferHeight - 16, 1, 1, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, pixel);
			if (Math.abs(pixel[0] - red) > 1 || Math.abs(pixel[1] - green) > 1 || Math.abs(pixel[2] - blue) > 1)
				throw 'Unexpected blend at x=$x: ${pixel[0]}, ${pixel[1]}, ${pixel[2]}.';
		}
		var inherited = true;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			check(55, 170, 119, 119);
			if (inherited)
			{
				check(15, 68, 41, 34);
				check(35, 68, 41, 34);
				inherited = false;
				ancestor.blendMode = NORMAL;
				return;
			}
			check(15, 170, 102, 85);
			check(35, 170, 102, 85);
			window.close();
			Browser.document.body.dataset.renderEvent = "pass";
		});
	}
}
