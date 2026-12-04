package openfl.utils._internal;

#if (js && openfljs)
import js.Syntax;

/** Reads Haxe class information and the reflection metadata emitted by Royale. **/
@:noCompletion
class JsClassReflection
{
	private static final royaleClasses = new Map<String, Class<Dynamic>>();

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
			final constructor = Reflect.isFunction(value) ? value : Reflect.field(prototype, "constructor");
			if (Reflect.isFunction(constructor) && Reflect.field(constructor, "prototype") == prototype)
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
		if (Reflect.isFunction(value))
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
		final isStatic = Reflect.isFunction(value);
		final root = Xml.createElement("type");
		root.set("name", name);
		root.set("isStatic", Std.string(isStatic));

		var instance = root;
		if (isStatic)
		{
			root.set("base", "Class");
			instance = Xml.createElement("factory");
			instance.set("type", name);
			root.addChild(instance);
		}
		final declared = instancePrototype(value);
		var prototype = declared;
		final base = parentPrototype(prototype);
		final baseName = base == null ? null : prototypeName(base);
		if (!isStatic && baseName != null) root.set("base", qualify(baseName));

		final seenMembers = new Map<String, Bool>();
		final seenInterfaces = new Map<String, Bool>();
		while (prototype != null)
		{
			if (prototype == declared && isStatic)
				appendMembers(root, prototype, true, false, new Map());
			appendMembers(instance, prototype, false, prototype == declared, seenMembers);
			appendInterfaces(instance, prototype, seenInterfaces);

			prototype = parentPrototype(prototype);
			if (prototype == null) break;
			final parent = prototypeName(prototype);
			if (parent != null)
			{
				final node = Xml.createElement("extendsClass");
				node.set("type", qualify(parent));
				instance.addChild(node);
			}
		}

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
			final name = prototypeName(instancePrototype(value));
			if (name == null || seen.exists(name)) continue;
			seen.set(name, true);
			final node = Xml.createElement("implementsInterface");
			node.set("type", qualify(name));
			target.addChild(node);
		}
	}

	private static function appendMembers(target:Xml, prototype:Dynamic, isStatic:Bool, includeConstructor:Bool, seen:Map<String, Bool>):Void
	{
		if (!Reflect.hasField(prototype, "ROYALE_REFLECTION_INFO")) return;
		final callback = Reflect.field(prototype, "ROYALE_REFLECTION_INFO");
		if (!Reflect.isFunction(callback)) return;
		final info = Reflect.callMethod(prototype, callback, []);
		for (group in ["variables", "accessors", "methods"])
		{
			final read = Reflect.field(info, group);
			if (!Reflect.isFunction(read)) continue;
			final members = Reflect.callMethod(info, read, []);
			for (slot in Reflect.fields(members))
			{
				final memberStatic = StringTools.startsWith(slot, "|");
				if (memberStatic != isStatic || seen.exists(slot)) continue;
				seen.set(slot, true);
				final member = Reflect.field(members, slot);
				final name = memberStatic ? slot.substr(1) : slot;
				final type:String = Reflect.field(member, "type");
				final declaringClass:String = Reflect.field(member, "declaredBy");
				final kind = switch (group)
				{
					case "variables": "variable";
					case "accessors": "accessor";
					default: type == "" ? "constructor" : "method";
				};
				if (kind == "constructor" && !includeConstructor) continue;
				final node = Xml.createElement(kind);
				if (kind != "constructor") node.set("name", name);
				if (type != null && type != "") node.set(kind == "method" ? "returnType" : "type", qualify(type));
				if (declaringClass != null && kind != "constructor") node.set("declaredBy", qualify(declaringClass));
				final access:String = Reflect.field(member, "access");
				if (access != null) node.set("access", access);
				if (kind == "method" || kind == "constructor") appendParameters(node, member);
				target.addChild(node);
			}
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
		final name = royaleName(prototype);
		return name != null ? name : Type.getClassName(cast Reflect.field(prototype, "constructor"));
	}

	private static function royaleName(prototype:Dynamic):String
	{
		if (prototype == null || !Reflect.hasField(prototype, "ROYALE_CLASS_INFO")) return null;
		final info = Reflect.field(prototype, "ROYALE_CLASS_INFO");
		final names:Dynamic = Reflect.field(info, "names");
		final name:Dynamic = (names is Array) && names.length > 0 ? Reflect.field(names[0], "qName") : null;
		return name is String ? name : null;
	}

	private static function instancePrototype(value:Dynamic):Dynamic
	{
		if (value == null) return null;
		return Reflect.isFunction(value) ? Reflect.field(value, "prototype") : Syntax.code("Object.getPrototypeOf({0})", value);
	}

	private static function parentPrototype(prototype:Dynamic):Dynamic
		return prototype == null ? null : Syntax.code("Object.getPrototypeOf({0})", prototype);
}
#end
