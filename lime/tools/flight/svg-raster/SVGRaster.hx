package;

import format.SVG;
import openfl.display.BitmapData;
import openfl.display.Shape;
import sys.io.File;

/**
	lime-flight's SVG rasteriser for tools that must not start a native build (an html5 build's favicon): svg.n's
	`process <svg> <width> <height> <png>` (Lime's tools/SVGExport.hx), with the same drawing. The svg library renders
	the SVG into a Shape, which is drawn into a transparent white bitmap and saved as PNG. It runs in Haxe's
	interpreter, over stand-in openfl.geom and openfl.display types that rasterise in Haxe
	(lime/tools/flight/svg-raster).
**/
class SVGRaster
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length < 5 || args[0] != "process")
		{
			Sys.stderr().writeString("Usage: process <svg> <width> <height> <png>\n");
			Sys.exit(1);
		}
		try
		{
			final width = Std.parseInt(args[2]);
			final height = Std.parseInt(args[3]);
			final svg = new SVG(File.getContent(args[1]));
			final shape = new Shape();
			svg.render(shape.graphics, 0, 0, width, height);
			final bitmapData = new BitmapData(width, height, true, 0x00FFFFFF);
			bitmapData.draw(shape);
			final rgba = bitmapData.canvas.toRGBA();
			// format.png wants ARGB rows
			final argb = haxe.io.Bytes.alloc(rgba.length);
			for (i in 0...width * height)
			{
				argb.set(i * 4, rgba.get(i * 4 + 3));
				argb.set(i * 4 + 1, rgba.get(i * 4));
				argb.set(i * 4 + 2, rgba.get(i * 4 + 1));
				argb.set(i * 4 + 3, rgba.get(i * 4 + 2));
			}
			final output = File.write(args[4], true);
			new format.png.Writer(output).write(format.png.Tools.build32ARGB(width, height, argb));
			output.close();
		}
		catch (error:haxe.Exception)
		{
			Sys.stderr().writeString(error.message + "\n");
			Sys.exit(1);
		}
		Sys.exit(0);
	}
}
