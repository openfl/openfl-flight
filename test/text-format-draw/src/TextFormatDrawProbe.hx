import openfl.Lib;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
	BitmapData.draw of a text field draws the formats just set on it, as HaxeFlixel's FlxText does: text, a format on a
	range, then a draw at once, with no stage render between. Desktop TextField sends its formats to the native node
	when the node is next read or the stage renders, so the draw must send them first. Each field is compared with the
	same field drawn after a render, on a stage and never on one, and with the same field left without the range format
	(the draw must differ from that, or the formats were not drawn).
**/
class TextFormatDrawProbe
{
	static function make():TextField
	{
		final field = new TextField();
		field.width = 160;
		field.height = 40;
		field.defaultTextFormat = new TextFormat("_sans", 14, 0x000000);
		field.text = "Hello format";
		return field;
	}

	// As FlxText: the field is drawn once, then given a format on a range and drawn again
	static function reformat(field:TextField):Void
	{
		field.setTextFormat(new TextFormat(null, 22, 0xFF0000, true), 0, 5);
	}

	static function draw(field:TextField):haxe.io.Bytes
	{
		final bitmap = new BitmapData(160, 40, true, 0);
		bitmap.draw(field);
		final pixels = bitmap.getPixels(bitmap.rect);
		bitmap.dispose();
		pixels.position = 0;
		final bytes = haxe.io.Bytes.alloc(pixels.length);
		for (i in 0...pixels.length) bytes.set(i, pixels.readUnsignedByte());
		return bytes;
	}

	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {title: "Text format draw", width: 200, height: 120,
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"), context: {background: 0xFFFFFF}});
		final root = Lib.current;
		final cases:Array<{name:String, field:TextField, immediate:haxe.io.Bytes, unformatted:haxe.io.Bytes}> = [];
		var frame = 0;
		var failures = 0;
		function check(name:String, ok:Bool):Void
		{
			Sys.println((ok ? "PASS " : "FAIL ") + name);
			if (!ok) failures++;
		}
		root.addEventListener(Event.ENTER_FRAME, _ ->
		{
			frame++;
			if (frame == 2)
			{
				for (onStage in [false, true])
				{
					final field = make();
					if (onStage) root.addChild(field);
					final unformatted = draw(field);
					reformat(field);
					cases.push({name: onStage ? "on a stage" : "never on a stage", field: field, immediate: draw(field),
						unformatted: unformatted});
				}
			}
			else if (frame == 5)
			{
				for (item in cases)
				{
					final rendered = draw(item.field);
					check('draw at once matches the draw after a render, ${item.name}', item.immediate.compare(rendered) == 0);
					check('draw at once shows the range format, ${item.name}', item.immediate.compare(item.unformatted) != 0);
				}
				Sys.println(failures == 0 ? "TEXT_FORMAT_DRAW PASS" : 'TEXT_FORMAT_DRAW FAIL $failures');
				Sys.exit(failures == 0 ? 0 : 1);
			}
		});
		app.exec();
	}
}
