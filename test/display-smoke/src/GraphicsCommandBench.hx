import openfl.display.Application;
import openfl.display.GradientType;
import openfl.display.Shape;
import openfl.geom.Matrix;

/**
	Times recording drawing commands through the public Graphics API on the desktop host: solid and gradient fills,
	strokes, rectangles, lines and curves. Prints microseconds per command and the drawn bounds as a check.
**/
class GraphicsCommandBench
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, title: "Graphics command bench", flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final shape = new Shape();
		final graphics = shape.graphics;
		final gradient = new Matrix();
		gradient.createGradientBox(40, 20, 0.5, 2, 3);
		final rows = 200;
		// Each row records eight commands.
		final commands = rows * 8;
		for (round in 0...3)
		{
			final start = haxe.Timer.stamp();
			for (repeat in 0...10)
			{
				graphics.clear();
				for (row in 0...rows)
				{
					final y = row * 2.0;
					graphics.beginFill(0x336699, 0.8);
					graphics.drawRect(0, y, 50, 1.5);
					graphics.endFill();
					graphics.lineStyle(1, 0xFF0000);
					graphics.moveTo(0, y);
					graphics.lineTo(60, y + 1);
					graphics.curveTo(70, y, 80, y + 1);
					graphics.beginGradientFill(GradientType.LINEAR, [0xFF0000, 0x0000FF], [1, 1], [0, 255], gradient);
				}
				graphics.endFill();
			}
			final elapsed = haxe.Timer.stamp() - start;
			if (round == 2)
			{
				final bounds = shape.getBounds(shape);
				Sys.println('graphics_command_us ${Math.round(elapsed * 1e7 / (commands * 10)) / 10} per command (bounds ${bounds.width}x${bounds.height})');
			}
		}
		window.close();
	}
}
