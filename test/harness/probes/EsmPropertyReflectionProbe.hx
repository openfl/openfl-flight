import openfl.display.Sprite;

class EsmPropertyReflectionProbe
{
	static function main():Void
	{
		final math:Dynamic = Math;
		if (!Std.isOfType(math, Class) || Type.getClassName(math) != "Math" || Type.resolveClass("Math") != math)
			throw "Math was unavailable as a Haxe class.";

		final sprite = new Sprite();
		if (Reflect.getProperty(sprite, "alpha") != 1) throw "DisplayObject alpha getter was unavailable.";
		Reflect.setProperty(sprite, "alpha", 0.25);
		if (sprite.alpha != 0.25) throw "DisplayObject alpha setter was unavailable.";

		final item = new ReflectedSubclass();
		Reflect.setProperty(item, "amount", 18);
		if (Reflect.getProperty(item, "amount") != 9 || Reflect.getProperty(item, "text") != "child")
			throw "Subclass metadata hid an inherited accessor.";
		if (Reflect.getProperty(ReflectedSubclass, "limit") != 10) throw "Static getter was unavailable.";
		if (Reflect.getProperty(item, "methodOnly") != null) throw "A plain method became a property.";
		trace("PASS Haxe property reflection in Flight ESM");
	}
}

@:keep
private class ReflectedBase
{
	public var amount(get, set):Int;
	var stored = 0;

	public function new() {}

	function get_amount():Int return stored;
	function set_amount(value:Int):Int return stored = value >> 1;
}

@:keep
private class ReflectedSubclass extends ReflectedBase
{
	public var text(get, never):String;
	public static var limit(get, never):Int;

	function get_text():String return "child";
	static function get_limit():Int return 10;

	public function get_methodOnly():String return "method";
}
