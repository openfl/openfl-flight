package openfl.utils._internal;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

/**
	Embeds the file named by `@:file` in a `ByteArrayData` subclass, as OpenFL 9.5.2 does through Lime's
	`AssetsMacro.embedByteArray`: the bytes become a resource, and the constructor fills the byte array with them.

	It names the resource as Lime does, so with lime-flight on the class path, whose `embedBytes` builds every
	`haxe.io.Bytes` subclass, the two agree whichever runs first: Lime's finds the resource registered and leaves the
	class alone, and this one replaces a constructor Lime's added before it.
**/
class ByteArrayMacro
{
	public static function embed():Array<Field>
	{
		if (Context.defined("display")) return null;

		final type = Context.getLocalClass().get();
		final entries = type.meta.extract(":file");
		if (entries.length == 0 || entries[0].params.length == 0) return null;

		final filename = switch (entries[0].params[0].expr)
		{
			case EConst(CString(value)) if (value != null && value != ""): value;
			default: return null;
		};
		final path = FileSystem.exists(filename) ? filename : Context.resolvePath(filename);
		if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) return null;

		final resource = "__ASSET__:file_" + (type.pack.length > 0 ? type.pack.join("_") + "_" : "") + type.name;
		if (!Context.getResources().exists(resource))
		{
			Context.registerModuleDependency(type.module, FileSystem.fullPath(path));
			Context.addResource(resource, File.getBytes(path));
		}

		final fields = Context.getBuildFields().filter(field -> field.name != "new");
		final constructor = macro function(?length:Int = 0)
		{
			super();
			__fromBytes(haxe.Resource.getBytes($v{resource}));
		};
		switch (constructor.expr)
		{
			case EFunction(_, method):
				fields.push({name: "new", access: [APublic], kind: FFun(method), pos: entries[0].pos});
			default:
		}
		return fields;
	}
}
#end
