import flight.esm.Text as FlightText;
import flight.esm.types.textformat.Types.TextFormat as FlightTextFormat;
import js.Browser;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLLoaderDataFormat;
import openfl.net.URLRequest;
import openfl.text.Font;
import openfl.text.FontType;
import openfl.text.TextField;
import openfl.text.TextFormat;

@:access(openfl.text.TextField)
class BrowserEmbeddedFontSmoke
{
	static function main():Void
	{
		final loader = new URLLoader();
		loader.dataFormat = URLLoaderDataFormat.BINARY;
		loader.addEventListener(IOErrorEvent.IO_ERROR, event -> {throw event.text;});
		loader.addEventListener(Event.COMPLETE, _ -> {
			final embedded = Font.fromBytes(cast loader.data);
			if (embedded.fontType != FontType.EMBEDDED || embedded.fontName != "Noto Serif") throw "Could not load the embedded face.";
			final field = new TextField();
			field.text = "sample";
			field.defaultTextFormat = new TextFormat(embedded.fontName, 14, 0x123456);
			field.setTextFormat(field.defaultTextFormat);
			assertColor(field, 0x123456FF);
			field.embedFonts = true;
			assertColor(field, 0x12345600);
			Font.registerFont(embedded);
			if (field.textWidth <= 0) throw "The registered face did not produce a measured advance.";
			assertColor(field, 0x123456FF);

			Font.loadFromFile("assets/NotoSerif-Regular.ttf").onComplete(variant -> {
				variant.fontName = "Fixture Face Bold";
				Font.registerFont(variant);
				field.setTextFormat(new TextFormat("Fixture Face", 14, 0x123456, true));
				final resolved:FlightTextFormat = {};
				FlightText.getRichTextFormatRangeAt(resolved, field.__flightText, 0);
				if (resolved.font != "Noto Serif" || resolved.bold || resolved.color != 0x123456FF)
					throw "The registered style alias did not resolve to its loaded face.";
				field.setTextFormat(new TextFormat("sans-serif", 14, 0x123456));
				assertColor(field, 0x12345600);
				field.embedFonts = false;
				assertColor(field, 0x123456FF);
				if (field.getTextFormat().font != "sans-serif") throw "Rendering changed the public format family.";
				Browser.document.body.setAttribute("data-embedded-font", "pass");
			}).onError(error -> throw error);
		});
		loader.load(new URLRequest("assets/NotoSerif-Regular.ttf"));
	}

	static function assertColor(field:TextField, expected:Float):Void
	{
		final format:FlightTextFormat = {};
		FlightText.getRichTextFormatRangeAt(format, field.__flightText, 0);
		if (format.color != expected) throw 'Unexpected Flight glyph color ${format.color}';
	}
}
