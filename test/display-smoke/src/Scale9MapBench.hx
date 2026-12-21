import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CapsStyle;
import openfl.display.GradientType;
import openfl.display.InterpolationMethod;
import openfl.display.JointStyle;
import openfl.display.LineScaleMode;
import openfl.display.SpreadMethod;
import openfl.display.TriangleCulling;
import openfl.display._internal.FlightDesktopGraphics;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

/**
	Times both desktop scale9 remaps, the overlay's Rust remap and the Haxe remap over Flight's command buffers, on a
	shape with gradient, bitmap and triangle paints, after checking that they rasterize to the same pixels.
**/
@:access(openfl.display.BitmapData)
class Scale9MapBench
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 32, height: 32, title: "Scale9 map bench", flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final bitmap = new BitmapData(16, 16, true, 0xFF336699);
		final source = FlightDesktopGraphics.createShape();
		final m = new Matrix();
		m.createGradientBox(80, 40, 0.3, 4, 6);
		for (row in 0...8)
		{
			FlightDesktopGraphics.appendShapeBeginGradientFill(source, GradientType.LINEAR, [0xFF0000FF, 0x0000FFFF], [0, 255], m, SpreadMethod.PAD, InterpolationMethod.RGB, 0);
			FlightDesktopGraphics.appendShapeRectangle(source, 0, row * 12, 100, 10);
			FlightDesktopGraphics.appendShapeEndFill(source);
			FlightDesktopGraphics.appendShapeLineGradientStyle(source, 1, GradientType.RADIAL, [0x00FF00FF, 0xFF00FFFF], [0, 255], m, SpreadMethod.PAD, InterpolationMethod.RGB, 0.4,
				false, LineScaleMode.NORMAL, CapsStyle.ROUND, JointStyle.ROUND, 3);
			FlightDesktopGraphics.appendShapeMoveTo(source, 0, row * 12);
			FlightDesktopGraphics.appendShapeLineTo(source, 100, row * 12 + 8);
			FlightDesktopGraphics.bitmapPaint(source, bitmap.__flightBitmap, null, true, false, false);
			FlightDesktopGraphics.appendShapeRectangle(source, 10, row * 12, 60, 10);
			FlightDesktopGraphics.appendShapeDrawTriangles(source, [0, 0, 40, 0, 0, 30], null, [0, 0, 2, 0, 0, 2], TriangleCulling.NONE, null);
			FlightDesktopGraphics.appendShapeEndFill(source);
		}
		final grid = new Rectangle(20, 10, 60, 70);
		final bounds = new Rectangle(0, 0, 100, 96);
		#if openfl_flight_desktop_scale9_export
		// Both remaps must give the same pixels before their times mean anything.
		for (scale in [[1.5, 0.75], [0.3, 0.4], [2.25, 1.8]])
		{
			final pixels = [for (useHaxe in [false, true])
			{
				final target = FlightDesktopGraphics.createShape();
				if (!FlightDesktopGraphics.mapScale9With(useHaxe, target, source, grid, bounds, scale[0], scale[1], 0, 0)) throw 'map failed (haxe $useHaxe)';
				final out = haxe.io.Bytes.alloc(240 * 160 * 4);
				if (!FlightDesktopGraphics.rasterize(target, out, 240, 160, new Matrix())) throw 'rasterize failed (haxe $useHaxe)';
				target.free();
				out;
			}];
			if (pixels[0].compare(pixels[1]) != 0) throw 'The Haxe and Rust scale9 remaps differ at scale $scale';
		}
		for (path in ["rust", "haxe"])
		#else
		for (path in ["rust"])
		#end
		{
			for (round in 0...2)
			{
				final calls = 400;
				final start = haxe.Timer.stamp();
				for (index in 0...calls)
				{
					final target = FlightDesktopGraphics.createShape();
					#if openfl_flight_desktop_scale9_export
					if (!FlightDesktopGraphics.mapScale9With(path == "haxe", target, source, grid, bounds, 1.5 + index * 0.001, 0.75, 0, 0)) throw "map failed";
					#else
					if (!FlightDesktopGraphics.mapScale9(target, source, grid, bounds, 1.5 + index * 0.001, 0.75, 0, 0)) throw "map failed";
					#end
					target.free();
				}
				if (round == 1) Sys.println('scale9_map_us $path ${Math.round((haxe.Timer.stamp() - start) * 1e6 / calls)} per call (8 rows: 40 commands)');
			}
		}
		window.close();
	}
}
