import openfl.display.Application;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFormat;

class ConsumerWrapSmoke
{
	static function main():Void
	{
		#if html5
		Font.loadFromFile("assets/NotoSerif-Regular.ttf").onComplete(checkWrap).onError(error -> throw error);
		#else
		checkWrap(Font.fromFile(Sys.args()[0]));
		#end
	}

	static function checkWrap(font:Font):Void
	{
		if (font == null) throw "The consumer font fixture did not load.";
		Font.registerFont(font);
		final application = new Application();
		final window = application.createWindow({width: 160, height: 100});
		final field = new TextField();
		field.embedFonts = true;
		field.multiline = true;
		field.defaultTextFormat = new TextFormat(font.fontName, 24);
		field.text = "WWW";
		field.width = field.textWidth + 4.25;
		field.wordWrap = true;
		field.text = "WWWWWWW\nWWWWWWW iii";
		if (field.getLineText(0) != "WWW" || field.getLineText(1) != "WWW" || field.getLineText(2) != "W\n"
			|| field.getLineOffset(3) != 8 || field.getLineText(4) != "WWW")
			throw "The haxelib build did not wrap the overwide words.";
		#if html5
		js.Browser.document.body.dataset.consumerWrap = "pass";
		#else
		window.close();
		Sys.println("PASS haxelib desktop TextField wrapping");
		#end
	}
}
