import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.filters.ConvolutionFilter;
import openfl.geom.Rectangle;

class ConvolutionPreserveAlphaProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if (sys && !harness_capture)
		final limeApp = new lime.app.Application();
		#elseif js
		final element = js.Browser.document.createDivElement();
		element.style.width = "60px";
		element.style.height = "24px";
		js.Browser.document.body.appendChild(element);
		#end
		final app = new Application();
		final background = 0x102030;
		final window = app.createWindow(cast {
			title: "OpenFL convolution", width: 60, height: 24, frameRate: 60, context: {
				background: background, hardware: true
				#if js
				, type: lime.graphics.RenderContextType.WEBGL
				#end
			}
			#if js
			, element: element
			#elseif openfl_flight_native_host
			, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final stage = window.stage;
		stage.color = background;
		#if sys
		final captureWindow = #if harness_capture window #else limeApp.window #end;
		#end
		final source = new BitmapData(8, 8, true, 0x804080C0);
		source.fillRect(new Rectangle(4, 0, 4, 8), 0x40E08040);
		final copy = new BitmapData(8, 8, true, 0x40E08040);
		final kernel:Array<Float> = [0, 0, 0, 0, 0, 2, 0, 0, 0];
		for (i in 0...3)
		{
			final group = new Sprite();
			group.x = 7 + i * 16;
			group.y = 5;
			group.addChild(new Bitmap(i == 2 ? copy : source));
			if (i < 2) group.filters = [new ConvolutionFilter(3, 3, kernel, 2, 0, i == 0)];
			stage.addChild(group);
		}
		var frame = 0;
		function sample():Void
		{
			if (++frame != #if harness_capture 1 #else 4 #end) return;
			#if js
			final gl:Dynamic = window.context.webgl;
			final pixels = new js.lib.Uint8Array(4);
			final values = [for (x in [10, 26, 42]) {
				gl.readPixels(x, gl.drawingBufferHeight - 9 - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
				(pixels[0] << 16) | (pixels[1] << 8) | pixels[2];
			}];
			#else
			final image = captureWindow.readPixels();
			if (image == null) throw "The convolution frame was unavailable.";
			final values = [for (x in [10, 26, 42]) image.getPixel32(x, 9) >>> 8];
			#end
			checkColor("preserved alpha", values[0], 0x403028);
			checkColor("convolved alpha", values[1], 0x443834);
			checkColor("unfiltered control", values[2], 0x443834);
			trace("PASS convolution " + [for (value in values) StringTools.hex(value, 6)].join(","));
			#if js
			js.Browser.document.body.dataset.flightApp = "pass";
			#else
			captureWindow.close();
			#end
		}
		#if openfl_flight_web
		flight.esm.Signals.connectSignal(cast window.onRender, _ -> sample());
		#elseif js
		window.onRender.add(_ -> sample(), false, -1000);
		app.exec();
		#else
		captureWindow.onRender.add(_ -> sample(), false, -1000);
		app.exec();
		#end
	}

	static function checkColor(label:String, actual:Int, expected:Int):Void
	{
		for (shift in [0, 8, 16])
		{
			final actualChannel = (actual >>> shift) & 0xFF;
			final expectedChannel = (expected >>> shift) & 0xFF;
			if (Math.abs(actualChannel - expectedChannel) > 1)
				throw '$label produced ${StringTools.hex(actual, 6)}. Expected ${StringTools.hex(expected, 6)}.';
		}
	}
}
