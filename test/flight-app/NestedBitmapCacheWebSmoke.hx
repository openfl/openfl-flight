import flight.esm.Signals;
import js.Browser;
import js.lib.Uint8Array;
import openfl.display.Application;
import openfl.display.Shape;
import openfl.display.Sprite;

class NestedBitmapCacheWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final background = 0x192B3D;
		final window = app.createWindow({width: 96, height: 48, context: {background: background}});
		final stage = window.stage;
		final outer = new Sprite();
		outer.x = 14;
		outer.y = 8;
		outer.cacheAsBitmap = true;
		stage.addChild(outer);
		final inner = new Sprite();
		inner.x = 9;
		inner.y = 4;
		inner.cacheAsBitmap = true;
		outer.addChild(inner);
		final shape = new Shape();
		shape.x = 2;
		shape.y = 3;
		paint(shape, 0x376CA1);
		inner.addChild(shape);

		final gl:Dynamic = window.context.webgl;
		final pixel = new Uint8Array(4);
		final sampleY = 16;
		function checkPixel(x:Int, expected:Int):Void
		{
			gl.readPixels(x, gl.drawingBufferHeight - sampleY - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			final actual = (pixel[0] << 16) | (pixel[1] << 8) | pixel[2];
			if (actual != expected) throw 'Unexpected nested bitmap cache pixel at $x. Expected $expected, got $actual.';
		}
		var frame = 0;
		Signals.connectSignal(cast window.onRender, _ -> {
			switch (++frame)
			{
				case 1:
					checkPixel(26, 0x376CA1);
					paint(shape, 0x5B9C37);
				case 2:
					checkPixel(26, 0x5B9C37);
					inner.cacheAsBitmap = false;
					outer.x += 4;
				case 3:
					checkPixel(26, background);
					checkPixel(30, 0x5B9C37);
					inner.cacheAsBitmap = true;
					inner.x += 3;
				case 4:
					checkPixel(30, background);
					checkPixel(33, 0x5B9C37);
					outer.cacheAsBitmap = false;
					outer.x += 3;
				case 5:
					checkPixel(33, background);
					checkPixel(36, 0x5B9C37);
					if (gl.getError() != gl.NO_ERROR) throw "A nested bitmap cache left a WebGL error.";
					Browser.document.body.dataset.renderEvent = "pass";
				default:
			}
		});
	}

	private static function paint(shape:Shape, color:Int):Void
	{
		shape.graphics.clear();
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, 12, 8);
		shape.graphics.endFill();
	}
}
