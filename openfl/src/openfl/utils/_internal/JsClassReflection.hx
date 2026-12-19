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

	public static function describe(value:Dynamic, name:String):Xml
	{
		if (name == null) return null;
		final isStatic = isConstructorFunction(value);
		final declared = instancePrototype(value);
		final flags = royaleClassEntry(declared);
		final root = Xml.createElement("type");
		root.set("name", name);
		root.set("isDynamic", Std.string(isStatic || Reflect.field(flags, "isDynamic") == true));
		root.set("isFinal", Std.string(isStatic || Reflect.field(flags, "isFinal") == true));
		root.set("isStatic", Std.string(isStatic));

		var instance = root;
		if (isStatic)
		{
			root.set("base", "Class");
			appendType(root, "extendsClass", "Class");
			appendType(root, "extendsClass", "Object");
			appendMembers(root, declared, true, false, new Map());
			instance = Xml.createElement("factory");
			instance.set("type", name);
			root.addChild(instance);
		}

		final hierarchy = [];
		final seenInterfaces = new Map<String, Bool>();
		var prototype = declared;
		while (prototype != null)
		{
			hierarchy.push(prototype);
			prototype = parentPrototype(prototype);
			if (prototype == null) break;
			final parent = prototypeName(prototype);
			if (parent != null) appendType(instance, "extendsClass", parent);
		}
		if (!isStatic && hierarchy.length > 1)
		{
			final baseName = prototypeName(hierarchy[1]);
			if (baseName != null) root.set("base", qualify(baseName));
		}
		for (prototype in hierarchy) appendInterfaces(instance, prototype, seenInterfaces);
		final seenMembers = new Map<String, Bool>();
		for (prototype in hierarchy) appendMembers(instance, prototype, false, prototype == declared, seenMembers);
		appendMetadata(instance, readGroup(declared, "ROYALE_REFLECTION_INFO"));

		final document = Xml.createDocument();
		document.addChild(root);
		return document;
	}

	private static function appendInterfaces(target:Xml, prototype:Dynamic, seen:Map<String, Bool>):Void
	{
		if (!Reflect.hasField(prototype, "ROYALE_CLASS_INFO")) return;
		final info = Reflect.field(prototype, "ROYALE_CLASS_INFO");
		final interfaces:Dynamic = Reflect.field(info, "interfaces");
		if (!(interfaces is Array)) return;
		for (value in (cast interfaces : Array<Dynamic>))
		{
			final implemented = instancePrototype(value);
			if (implemented == null) continue;
			final name = prototypeName(implemented);
			if (name == null || seen.exists(name)) continue;
			seen.set(name, true);
			appendType(target, "implementsInterface", name);
			appendInterfaces(target, implemented, seen);
		}
	}

	private static function appendType(target:Xml, kind:String, type:String):Void
	{
		final node = Xml.createElement(kind);
		node.set("type", qualify(type));
		target.addChild(node);
	}

	private static function appendMembers(target:Xml, prototype:Dynamic, isStatic:Bool, includeConstructor:Bool, seen:Map<String, Bool>):Void
	{
		final info = readGroup(prototype, "ROYALE_REFLECTION_INFO");
		if (info == null) return;
		final owner = prototypeName(prototype);
		for (group in ["constants", "variables", "accessors", "methods"])
		{
			final members = readGroup(info, group);
			for (slot in Reflect.fields(members))
			{
				final memberStatic = StringTools.startsWith(slot, "|");
				if (memberStatic != isStatic || slot.indexOf("::") >= 0 || seen.exists(slot)) continue;
				final member = Reflect.field(members, slot);
				final name = memberStatic ? slot.substr(1) : slot;
				final type:String = Reflect.field(member, "type");
				final declaringClass:String = Reflect.field(member, "declaredBy") ?? owner;
				final kind = switch (group)
				{
					case "constants": "constant";
					case "variables": Reflect.field(member, "isConst") == true ? "constant" : "variable";
					case "accessors": "accessor";
					default: type == "" ? "constructor" : "method";
				};
				if (kind == "constructor" && !includeConstructor) continue;
				seen.set(slot, true);
				final node = Xml.createElement(kind);
				if (kind != "constructor") node.set("name", name);
				if (type != null && type != "") node.set(kind == "method" ? "returnType" : "type", qualify(type));
				if (declaringClass != null && kind != "constructor") node.set("declaredBy", qualify(declaringClass));
				final access:String = Reflect.field(member, "access");
				if (kind == "accessor" && access != null) node.set("access", access);
				if (kind == "method" || kind == "constructor") appendParameters(node, member);
				appendMetadata(node, member);
				target.addChild(node);
			}
		}
	}

	private static function readGroup(owner:Dynamic, name:String):Dynamic
	{
		if (owner == null || !Reflect.hasField(owner, name)) return null;
		final value = Reflect.field(owner, name);
		return Reflect.isFunction(value) ? Reflect.callMethod(owner, value, []) : null;
	}

	private static function appendMetadata(target:Xml, owner:Dynamic):Void
	{
		final tags:Dynamic = readGroup(owner, "metadata");
		if (!(tags is Array)) return;
		for (tag in (cast tags : Array<Dynamic>))
		{
			final name:String = Reflect.field(tag, "name");
			if (name == null) continue;
			final node = Xml.createElement("metadata");
			node.set("name", name);
			final args:Dynamic = Reflect.field(tag, "args");
			if (args is Array)
			{
				for (arg in (cast args : Array<Dynamic>))
				{
					final entry = Xml.createElement("arg");
					entry.set("key", Reflect.field(arg, "key") ?? "");
					entry.set("value", Reflect.field(arg, "value") ?? "");
					node.addChild(entry);
				}
			}
			target.addChild(node);
		}
	}

	private static function appendParameters(target:Xml, member:Dynamic):Void
	{
		final params = Reflect.field(member, "parameters");
		if (!Reflect.isFunction(params)) return;
		final entries:Array<Dynamic> = Reflect.callMethod(member, params, []);
		for (index in 0...Std.int(entries.length / 2))
		{
			final node = Xml.createElement("parameter");
			node.set("index", Std.string(index + 1));
			node.set("type", qualify(entries[2 * index]));
			node.set("optional", Std.string(entries[2 * index + 1]));
			target.addChild(node);
		}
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
