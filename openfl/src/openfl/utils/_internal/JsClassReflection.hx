package openfl.utils._internal;

#if (js && openfljs)
import js.Syntax;

/** Reads Haxe class information and the reflection metadata emitted by Royale. **/
@:noCompletion
class JsClassReflection
{
	private static final royaleClasses = new Map<String, Class<Dynamic>>();

	/**
		Adds a runtime's Haxe class table to the registry every runtime shares. The npm ESM runtimes each
		have their own table, so a class one runtime owns is otherwise invisible to `Type.resolveClass` in
		another, and `Lib.getDefinitionByName` could not find it.
	**/
	public static function registerClasses(classes:Dynamic):Void
	{
		if (classes == null) return;
		final registry = sharedClasses(true);
		for (name in Reflect.fields(classes))
		{
			if (!Syntax.code("Object.prototype.hasOwnProperty.call({0}, {1})", registry, name)) Reflect.setField(registry, name, Reflect.field(classes, name));
		}
	}

	/** A class registered by any loaded runtime, by its Haxe name. **/
	public static function resolveSharedClass(name:String):Class<Dynamic>
	{
		final registry = sharedClasses(false);
		return registry != null && Syntax.code("Object.prototype.hasOwnProperty.call({0}, {1})", registry, name) ? Reflect.field(registry, name) : null;
	}

	private static function sharedClasses(create:Bool):Dynamic
	{
		var registry:Dynamic = Syntax.code("globalThis[Symbol.for(\"openfl.classes\")]");
		if (registry == null && create)
		{
			registry = Syntax.code("Object.create(null)");
			Syntax.code("globalThis[Symbol.for(\"openfl.classes\")] = {0}", registry);
		}
		return registry;
	}

	/**
		Flash's name for a primitive value or primitive class, as `getQualifiedClassName` returns it:
		"null", "void", "Boolean", "String", "int" for an integer in the int range, "Number" otherwise.
		A uint is the same JavaScript number as an int, so it reports "int" (or "Number" above the int range).
	**/
	public static function flashPrimitiveName(value:Dynamic):String
	{
		if (Syntax.code("{0} === undefined", value)) return "void";
		if (Syntax.code("{0} === null", value)) return "null";
		return switch (Syntax.typeof(value))
		{
			case "boolean": "Boolean";
			case "string": "String";
			case "number": Syntax.code("Number.isInteger({0}) && {0} >= -2147483648 && {0} <= 2147483647", value) ? "int" : "Number";
			default:
				// Each npm runtime has its own Haxe Int and Float objects, so match those by name.
				final haxeName:Dynamic = Syntax.code("typeof {0} === \"object\" ? {0}.__name__ : null", value);
				if (value == Int || haxeName == "Int") "int";
				else if (value == Float || haxeName == "Float" || Syntax.code("{0} === Number", value)) "Number";
				else if (value == Bool || Syntax.code("{0} === Boolean", value)) "Boolean";
				else if (value == String) "String";
				else null;
		}
	}

	public static function qualify(name:String):String
	{
		if (name == null || name.indexOf("::") >= 0) return name;
		final separator = name.lastIndexOf(".");
		return separator < 0 ? name : name.substr(0, separator) + "::" + name.substr(separator + 1);
	}

	public static function royaleClassName(value:Dynamic):String
	{
		final prototype = instancePrototype(value);
		final name = royaleName(prototype);
		if (name != null)
		{
			final constructor = isConstructorFunction(value) ? value : Reflect.field(prototype, "constructor");
			if (isConstructorFunction(constructor) && Reflect.field(constructor, "prototype") == prototype)
				royaleClasses.set(StringTools.replace(name, "::", "."), cast constructor);
		}
		return name;
	}

	public static function resolveRoyaleClass(name:String):Class<Dynamic>
	{
		var value:Dynamic = Syntax.code("globalThis");
		for (part in name.split("."))
		{
			if (value == null || !Reflect.hasField(value, part)) return royaleClasses.get(name);
			value = Reflect.field(value, part);
		}
		if (isConstructorFunction(value))
		{
			final found = royaleClassName(value);
			if (found != null && StringTools.replace(found, "::", ".") == name) return cast value;
		}
		return royaleClasses.get(name);
	}

	public static function parentName(value:Dynamic):String
	{
		final parent = parentPrototype(instancePrototype(value));
		return parent == null ? null : prototypeName(parent);
	}

	private static function prototypeName(prototype:Dynamic):String
	{
		if (Syntax.code("{0} === Object.prototype", prototype)) return "Object";
		final name = royaleName(prototype);
		return name != null ? name : Type.getClassName(cast Reflect.field(prototype, "constructor"));
	}

	private static function royaleName(prototype:Dynamic):String
	{
		final name:Dynamic = Reflect.field(royaleClassEntry(prototype), "qName");
		return name is String ? name : null;
	}

	private static function royaleClassEntry(prototype:Dynamic):Dynamic
	{
		if (prototype == null || !Reflect.hasField(prototype, "ROYALE_CLASS_INFO")) return null;
		final info = Reflect.field(prototype, "ROYALE_CLASS_INFO");
		final names:Dynamic = Reflect.field(info, "names");
		return (names is Array) && names.length > 0 ? names[0] : null;
	}

	// Haxe Reflect.isFunction excludes constructors marked with a Haxe __name__.
	private static inline function isConstructorFunction(value:Dynamic):Bool
	{
		return Syntax.code("typeof {0} === 'function'", value);
	}

	private static function instancePrototype(value:Dynamic):Dynamic
	{
		if (value == null) return null;
		return isConstructorFunction(value) ? Reflect.field(value, "prototype") : Syntax.code("Object.getPrototypeOf({0})", value);
	}

	private static function parentPrototype(prototype:Dynamic):Dynamic
		return prototype == null ? null : Syntax.code("Object.getPrototypeOf({0})", prototype);
}
#end
