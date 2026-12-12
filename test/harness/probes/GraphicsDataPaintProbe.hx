import openfl.Vector;
import openfl.display.BitmapData;
import openfl.display.GraphicsBitmapFill;
import openfl.display.GraphicsGradientFill;
import openfl.display.GraphicsShader;
import openfl.display.GraphicsShaderFill;
import openfl.display.GraphicsStroke;
import openfl.display.IGraphicsData;
import openfl.display.Shape;
#if harness_capture
import openfl.display._internal.DrawCommandReader;
#end

class GraphicsDataPaintProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final graphics = new Shape().graphics;
		final gradient = new GraphicsStroke(4);
		gradient.fill = new GraphicsGradientFill(LINEAR, [0xFF0000, 0x00FF00], [1., 1.], [0, 255]);
		final bitmap = new GraphicsStroke(5);
		bitmap.fill = new GraphicsBitmapFill(new BitmapData(2, 2, false, 0xFF112233));
		final commands = new Vector<IGraphicsData>();
		commands.push(gradient);
		commands.push(bitmap);
		commands.push(new GraphicsStroke(6));
		commands.push(new GraphicsShaderFill(new GraphicsShader()));
		graphics.drawGraphicsData(commands);

		#if harness_capture
		final recorded = @:privateAccess graphics.__commands;
		final reader = new DrawCommandReader(recorded);
		final types = [for (type in recorded.types) switch (type)
		{
			case LINE_STYLE:
				reader.readLineStyle();
				"lineStyle";
			case LINE_GRADIENT_STYLE:
				reader.readLineGradientStyle();
				"lineGradientStyle";
			case LINE_BITMAP_STYLE:
				reader.readLineBitmapStyle();
				"lineBitmapStyle";
			case BEGIN_SHADER_FILL:
				reader.readBeginShaderFill();
				"beginShaderFill";
			default:
				reader.skip(type);
				Std.string(type);
		}];
		#if (js && html5)
		types.shift();
		#end
		#else
		final types = [for (command in (@:privateAccess graphics.__records)) command.name];
		#end
		final expected = "lineStyle,lineGradientStyle,lineStyle,lineBitmapStyle,lineStyle,beginShaderFill";
		if (types.join(",") != expected) throw 'drawGraphicsData recorded ${types.join(",")} instead of $expected.';

		final strokes = [for (item in graphics.readGraphicsData(false)) if (item is GraphicsStroke) (cast item : GraphicsStroke)];
		if (strokes.length != 3 || strokes[0].thickness != 4 || strokes[1].thickness != 5 || !Math.isNaN(strokes[2].thickness))
			throw "A stroke without a paint must disable the previous stroke.";
		#if js
		js.Browser.document.body.dataset.graphicsDataPaint = "pass";
		#else
		Sys.println("PASS GraphicsData shader, gradient, bitmap and empty stroke");
		#end
	}
}
