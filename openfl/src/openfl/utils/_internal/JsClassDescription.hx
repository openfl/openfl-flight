package openfl.utils._internal;

#if (js && openfljs)
import js.Syntax;

/**
	`describeType`'s XML for a value, from its Haxe class information and Royale's reflection metadata. Kept apart from
	JsClassReflection, which core's npm runtime shares with every other runtime: only display (Lib.describeType) uses this.
**/
@:noCompletion
@:access(openfl.utils._internal.JsClassReflection)
class JsClassDescription
{
	public static function describe(value:Dynamic, name:String):Xml
	{
		if (name == null) return null;
		final isStatic = JsClassReflection.isConstructorFunction(value);
		final declared = JsClassReflection.instancePrototype(value);
		final flags = JsClassReflection.royaleClassEntry(declared);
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
			prototype = JsClassReflection.parentPrototype(prototype);
			if (prototype == null) break;
			final parent = JsClassReflection.prototypeName(prototype);
			if (parent != null) appendType(instance, "extendsClass", parent);
		}
		if (!isStatic && hierarchy.length > 1)
		{
			final baseName = JsClassReflection.prototypeName(hierarchy[1]);
			if (baseName != null) root.set("base", JsClassReflection.qualify(baseName));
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
			final implemented = JsClassReflection.instancePrototype(value);
			if (implemented == null) continue;
			final name = JsClassReflection.prototypeName(implemented);
			if (name == null || seen.exists(name)) continue;
			seen.set(name, true);
			appendType(target, "implementsInterface", name);
			appendInterfaces(target, implemented, seen);
		}
	}

	private static function appendType(target:Xml, kind:String, type:String):Void
	{
		final node = Xml.createElement(kind);
		node.set("type", JsClassReflection.qualify(type));
		target.addChild(node);
	}

	private static function appendMembers(target:Xml, prototype:Dynamic, isStatic:Bool, includeConstructor:Bool, seen:Map<String, Bool>):Void
	{
		final info = readGroup(prototype, "ROYALE_REFLECTION_INFO");
		if (info == null) return;
		final owner = JsClassReflection.prototypeName(prototype);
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
				if (type != null && type != "") node.set(kind == "method" ? "returnType" : "type", JsClassReflection.qualify(type));
				if (declaringClass != null && kind != "constructor") node.set("declaredBy", JsClassReflection.qualify(declaringClass));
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
			node.set("type", JsClassReflection.qualify(entries[2 * index]));
			node.set("optional", Std.string(entries[2 * index + 1]));
			target.addChild(node);
		}
	}
}
#end
