package;

import format.SVG;
import openfl.display.BitmapData;
import openfl.display.PNGEncoderOptions;
import openfl.display.Shape;
import sys.io.File;

/**
	lime-flight's image tool: svg.n's command (Lime's tools/SVGExport.hx), built as a native application against
	lime-flight and openfl-flight, since lime-flight ships no svg.n and its tools run without a native library
	(lime/tools/flight/image-tool.mjs builds and runs it). The same drawing: the SVG rendered by the svg library into a
	Shape, drawn into a transparent white bitmap and encoded as PNG.

	`process <svg> <width> <height> <png>`
**/
class ImageTool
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
			File.saveBytes(args[4], bitmapData.encode(bitmapData.rect, new PNGEncoderOptions()));
		}
		catch (error:haxe.Exception)
		{
			Sys.stderr().writeString(error.message + "\n");
			Sys.exit(1);
		}
		Sys.exit(0);
	}
}
