package lime._internal.macros;

#if macro
import haxe.crypto.Base64;
import haxe.io.Bytes;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

class ImageMacros
{
	public static function embed():Array<Field>
	{
		if (Context.defined("display")) return null;

		final type = Context.getLocalClass().get();
		final entries = type.meta.extract(":image");
		if (entries.length == 0 || entries[0].params.length == 0) return null;
		final entry = entries[0];
		final filename = switch (entry.params[0].expr)
		{
			case EConst(CString(value)): value;
			default: return null;
		};
		if (filename == "") return null;

		final path = FileSystem.fullPath(FileSystem.exists(filename) ? filename : Context.resolvePath(filename));
		if (FileSystem.isDirectory(path)) return null;
		final bytes = File.getBytes(path);
		final resource = "lime.image:" + type.module + ":" + type.name;
		Context.registerModuleDependency(type.module, path);
		final fields = Context.getBuildFields().filter(field -> field.name != "new");
		final definition = if (Context.defined("html5"))
		{
			final mimeType = switch (haxe.io.Path.extension(path).toLowerCase())
			{
				case "jpeg", "jpg": "image/jpeg";
				case "gif": "image/gif";
				default: "image/png";
			};
			Context.addResource(resource, Bytes.ofString(Base64.encode(bytes)));
			macro class EmbeddedImage
			{
				public static var preload:js.html.ImageElement;

				public function new(?buffer:lime.graphics.ImageBuffer, ?offsetX:Int, ?offsetY:Int, ?width:Int, ?height:Int, ?color:Null<Int>,
						?type:lime.graphics.ImageType, ?onload:Dynamic = true)
				{
					super();
					if (preload != null)
					{
						__fromImageBuffer(lime.graphics.Image.fromImageElement(preload).buffer);
					}
					else
					{
						__fromBase64(haxe.Resource.getString($v{resource}), $v{mimeType}, image -> {
							if (preload == null) preload = cast image.src;
							if (Reflect.isFunction(onload)) onload(image);
						});
					}
				}
			};
		}
		else
		{
			Context.addResource(resource, bytes);
			macro class EmbeddedImage
			{
				public function new(?buffer:lime.graphics.ImageBuffer, ?offsetX:Int, ?offsetY:Int, ?width:Int, ?height:Int, ?color:Null<Int>,
						?type:lime.graphics.ImageType)
				{
					super();
					__fromBytes(haxe.Resource.getBytes($v{resource}));
				}
			};
		};
		return fields.concat(definition.fields);
	}
}
#end
