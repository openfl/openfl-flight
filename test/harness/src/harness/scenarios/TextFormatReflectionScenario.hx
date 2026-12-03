package harness.scenarios;

import openfl.text.TextFormat;

class TextFormatReflectionScenario {
	public static function main():Void {
		var format = new TextFormat("Verdana", 18, null, true, false);
		assertFields(format, "Verdana", 18, true, false);

		format.font = "Arial";
		format.size = 24;
		format.bold = false;
		format.italic = true;
		assertFields(format, "Arial", 24, false, true);
	}

	private static function assertFields(format:TextFormat, font:String, size:Int, bold:Bool, italic:Bool):Void {
		if (Reflect.field(format, "font") != font) throw "Unexpected reflected TextFormat.font";
		if (Reflect.field(format, "size") != size) throw "Unexpected reflected TextFormat.size";
		if (Reflect.field(format, "bold") != bold) throw "Unexpected reflected TextFormat.bold";
		if (Reflect.field(format, "italic") != italic) throw "Unexpected reflected TextFormat.italic";
	}
}
