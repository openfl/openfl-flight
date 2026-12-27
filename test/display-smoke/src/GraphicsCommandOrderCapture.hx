import openfl.display.BitmapData;
import openfl.display.Shape;

/**
	The order Graphics paints fills and lines in, against stock OpenFL 9.5.3 + Lime 8.4.0 (Neko, Cairo). Flash paints
	in command order: each beginFill/endFill closes a group, and a later fill covers a line drawn before it. Each case
	draws a Shape into a BitmapData and reads pixels. `-D harness_capture` prints them; otherwise they are checked
	against STOCK. `run()` is the whole check, for a stock project's Sprite to call.
**/
class GraphicsCommandOrderCapture
{
	private static final STOCK:Map<String, Int> = [
		// A stroke-only square, then a white rectangle over its right edge
		"later fill over line" => 0xFFFFFFFF,
		"line outside later fill" => 0xFF00FF00,
		// The same square from drawRect
		"later fill over drawRect line" => 0xFFFFFFFF,
		// A fill drawn before a line: the line is over it
		"line over earlier fill" => 0xFF00FF00,
	];

	static function main():Void
	{
		if (run() > 0) throw "Graphics paints in a different order from stock.";
	}

	public static function run():Int
	{
		var failures = 0;
		for (name => pixel in measure())
		{
			Sys.println('GRAPHICS ORDER $name ${StringTools.hex(pixel, 8)}');
			#if !harness_capture
			if (!STOCK.exists(name) || STOCK.get(name) != pixel)
			{
				Sys.println('MISMATCH $name: ${StringTools.hex(pixel, 8)}, stock ${STOCK.exists(name) ? StringTools.hex(STOCK.get(name), 8) : "none"}');
				failures++;
			}
			#end
		}
		if (failures == 0) Sys.println("PASS GraphicsCommandOrderCapture");
		return failures;
	}

	static function measure():Map<String, Int>
	{
		final result:Map<String, Int> = [];

		var shape = new Shape();
		var g = shape.graphics;
		g.lineStyle(10, 0x00FF00);
		g.moveTo(10, 10);
		g.lineTo(50, 10);
		g.lineTo(50, 50);
		g.lineTo(10, 50);
		g.lineTo(10, 10);
		g.lineStyle();
		g.endFill();
		g.beginFill(0xFFFFFF);
		g.drawRect(40, 0, 20, 60);
		g.endFill();
		var bitmapData = draw(shape);
		result.set("later fill over line", bitmapData.getPixel32(50, 30));
		result.set("line outside later fill", bitmapData.getPixel32(10, 30));

		shape = new Shape();
		g = shape.graphics;
		g.lineStyle(10, 0x00FF00);
		g.drawRect(10, 10, 40, 40);
		g.lineStyle();
		g.beginFill(0xFFFFFF);
		g.drawRect(40, 0, 20, 60);
		g.endFill();
		result.set("later fill over drawRect line", draw(shape).getPixel32(50, 30));

		shape = new Shape();
		g = shape.graphics;
		g.beginFill(0xFFFFFF);
		g.drawRect(0, 0, 60, 60);
		g.endFill();
		g.lineStyle(10, 0x00FF00);
		g.moveTo(10, 30);
		g.lineTo(50, 30);
		result.set("line over earlier fill", draw(shape).getPixel32(30, 30));

		return result;
	}

	static function draw(shape:Shape):BitmapData
	{
		final bitmapData = new BitmapData(64, 64, true, 0);
		bitmapData.draw(shape);
		return bitmapData;
	}
}
