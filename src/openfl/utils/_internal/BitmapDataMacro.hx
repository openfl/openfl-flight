package openfl.utils._internal;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

class BitmapDataMacro
{
	public static function embed():Array<Field>
	{
		final type = Context.getLocalClass().get();
		final entries = type.meta.extract(":bitmap");
		if (entries.length == 0) return null;

		final embed = entries[0];
		if (embed.params.length != 1) Context.error("@:bitmap requires one image path", embed.pos);
		final filename = switch (embed.params[0].expr)
		{
			case EConst(CString(value)): value;
			default: Context.error("@:bitmap requires a string image path", embed.params[0].pos);
		};
		final path = FileSystem.fullPath(FileSystem.exists(filename) ? filename : Context.resolvePath(filename));
		final resource = "openfl.bitmap:" + type.module + ":" + type.name;
		Context.registerModuleDependency(type.module, path);
		Context.addResource(resource, File.getBytes(path));

		final fields = Context.getBuildFields();
		final constructor = if (Context.defined("js"))
		{
			fields.push({
				name: "preload",
				access: [APublic, AStatic],
				kind: FVar(macro :openfl.display.BitmapData),
				pos: embed.pos
			});
			macro function(width:Int, height:Int, transparent:Bool = true, fillRGBA:Int = 0xFFFFFFFF, ?onload:Dynamic)
			{
				super(0, 0, transparent, fillRGBA);
				if (preload != null)
				{
					__applyEmbeddedBitmap(preload);
				}
				else
				{
					final bytes = openfl.utils.ByteArray.fromBytes(haxe.Resource.getBytes($v{resource}));
					openfl.display.BitmapData.loadFromBytes(bytes).onComplete(bitmap -> {
						__applyEmbeddedBitmap(bitmap);
						if (preload == null) preload = bitmap;
						if (Reflect.isFunction(onload)) onload(this);
					});
				}
			};
		}
		else macro function(width:Int, height:Int, transparent:Bool = true, fillRGBA:Int = 0xFFFFFFFF)
		{
			super(0, 0, transparent, fillRGBA);
			__loadNativeEmbeddedBitmap(haxe.Resource.getBytes($v{resource}));
		};
		switch (constructor.expr)
		{
			case EFunction(_, method):
				fields.push({name: "new", access: [APublic], kind: FFun(method), pos: embed.pos});
			default:
		}
		return fields;
	}
}
#end
