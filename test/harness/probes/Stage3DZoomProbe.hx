import flight.esm.Signals;
import js.Browser;
import js.Syntax;
import js.lib.Uint8Array;
import openfl.display.Application;
import openfl.display.Window;
import openfl.events.ErrorEvent;
import openfl.events.Event;

class Stage3DZoomProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 144, height: 78, allowHighDPI: true, context: {background: 0x111111}});
		final stage = window.stage;
		final fixed = stage.stage3Ds[0];
		final zoomed = stage.stage3Ds[1];
		final best = stage.stage3Ds[2];
		zoomed.x = 48;
		best.x = 96;
		final layers = [fixed, zoomed, best];
		final initialRatio = Browser.window.devicePixelRatio;
		final factors = [1., 1.5, 2., 1.];
		var index = 0;
		var checked = -1;
		function paint():Void
		{
			for (slot in 0...layers.length)
			{
				final c = layers[slot].context3D;
				c.clear(slot == 0 ? 1 : 0, slot == 1 ? 1 : 0, slot == 2 ? 1 : 0);
				c.present();
			}
		}
		function start():Void
		{
			stage.addEventListener(Event.BROWSER_ZOOM_CHANGE, _ -> {
				index++;
				final factor = factors[index];
				if (stage.browserZoomFactor != factor || stage.contentsScaleFactor != initialRatio)
					throw "Unexpected Stage browser zoom event.";
				final expected = [32, Std.int(32 * factor), Std.int(32 * factor * initialRatio)];
				for (slot in 0...layers.length)
				{
					final c = layers[slot].context3D;
					if (c.backBufferWidth != expected[slot] || c.backBufferHeight != expected[slot])
						throw 'Layer $slot had ${c.backBufferWidth}×${c.backBufferHeight} pixels after zoom to $factor.';
				}
				paint();
			});
			paint();
			Signals.connectSignal(cast window.onRender, _ -> {
				if (checked == index) return;
				checked = index;
				for (slot in 0...layers.length)
				{
					expectPixel(window, layers[slot].x + 30, 16, [0xFF0000, 0x00FF00, 0x0000FF][slot]);
					expectPixel(window, layers[slot].x + 33, 16, 0x111111);
				}
				if (index == factors.length - 1) Browser.document.body.dataset.stage3dZoom = "pass";
				else Browser.window.setTimeout(() -> setDeviceRatio(initialRatio * factors[index + 1]), 0);
			});
		}
		var pending = layers.length;
		for (layer in layers)
		{
			layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
			layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
				layer.context3D.configureBackBuffer(32, 32, 0, false, layer == best, layer != fixed);
				if (--pending > 0) return;
				start();
			});
			layer.requestContext3D();
		}
	}

	static function expectPixel(window:Window, x:Float, y:Float, expected:Int):Void
	{
		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		final pixels = new Uint8Array(4);
		gl.readPixels(Math.floor(x * window.scale), gl.drawingBufferHeight - Math.floor(y * window.scale) - 1, 1, 1, gl.RGBA,
			gl.UNSIGNED_BYTE, pixels);
		final actual = pixels[0] << 16 | pixels[1] << 8 | pixels[2];
		if (actual != expected) throw 'Stage3D pixel $x,$y was ${StringTools.hex(actual, 6)} instead of ${StringTools.hex(expected, 6)}.';
	}

	static function setDeviceRatio(ratio:Float):Void
	{
		Syntax.code("Object.defineProperty({0}, 'devicePixelRatio', {configurable: true, value: {1}})", Browser.window, ratio);
	}
}
