import haxe.Constraints.IMap;
import haxe.ds.StringMap;

/** Reduced OpenFL 9.5.2 Dictionary.get generic return contract (Dictionary.hx:73). */
class DictionaryNullProbe
{
	static function main():Void
	{
		var primitive = new ReferenceDictionary<String, Int>();
		var nullable = new ReferenceDictionary<String, Null<Int>>();
		var reference = new ReferenceDictionary<String, String>();
		Sys.println(haxe.Json.stringify({
			intValue: primitive.get("missing"),
			nullableIntValue: nullable.get("missing"),
			stringValue: reference.get("missing")
		}));
	}
}

@:multiType(K)
private abstract ReferenceDictionary<K, V>(IMap<K, V>)
{
	public function new();
	public inline function get(key:K):V
	{
		return this.get(key);
	}

	@:to private static function toStringMap<K:String, V>(map:IMap<K, V>):StringMap<V>
	{
		return new StringMap<V>();
	}
}
