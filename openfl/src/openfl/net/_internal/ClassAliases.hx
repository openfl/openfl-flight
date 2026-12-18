package openfl.net._internal;

import openfl.errors.Error;
import openfl.errors.TypeError;
import openfl.utils.Dictionary;

@:noCompletion
class ClassAliases
{
	private static final aliases:Map<String, Class<Dynamic>> = new Map();
	private static final classes:Dictionary<Class<Dynamic>, String> = new Dictionary();

	public static function get(aliasName:String):Class<Dynamic>
	{
		if (!aliases.exists(aliasName)) throw new Error('Class $aliasName could not be found.');
		return aliases.get(aliasName);
	}

	public static function getAlias(classObject:Class<Dynamic>):String
	{
		return classes.get(classObject);
	}

	public static function register(aliasName:String, classObject:Class<Dynamic>):Void
	{
		if (classObject == null) throw new TypeError("Parameter classObject must be non-null");
		if (aliasName == null) throw new TypeError("Parameter aliasName must be non-null");
		aliases.set(aliasName, classObject);
		classes.set(classObject, aliasName);
	}
}
