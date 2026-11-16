import openfl.utils.Dictionary;

/** Verify private key-constraint isolation does not alter multitype map selection. */
class DictionaryBackingProbe
{
	static function main():Void
	{
		var strings = new Dictionary<String, Int>();
		var integers = new Dictionary<Int, String>();
		var objects = new Dictionary<{}, String>();
		var enums = new Dictionary<ProbeKey, Int>();
		Sys.println(haxe.Json.stringify({
			strings: className(cast strings),
			integers: className(cast integers),
			objects: className(cast objects),
			enums: className(cast enums)
		}));
	}

	static function className(value:Dynamic):String
	{
		return Type.getClassName(Type.getClass(value));
	}
}

private enum ProbeKey
{
	First;
	Second;
}
