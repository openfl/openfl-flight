package lime._internal.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

class FontMacro
{
	public static function embed():Array<Field>
	{
		final type = Context.getLocalClass().get();
		final fields = Context.getBuildFields();
		final fonts = type.meta.extract(":font");
		if (fonts.length == 0) return fields;
		final position = fonts[0].pos;
		if (fonts[0].params.length != 1) Context.error("Expected a font file path", position);
		final filename = switch (fonts[0].params[0].expr)
		{
			case EConst(CString(path)): path;
			default: Context.error("Expected a font file path", position);
		};
		final path = sys.FileSystem.exists(filename) ? filename : Context.resolvePath(filename);
		final resource = "LIME_font_" + type.pack.concat([type.name]).join("_");
		Context.addResource(resource, sys.io.File.getBytes(path));
		final replacement = macro class EmbeddedFont {
			public function new()
			{
				super();
				@:privateAccess __fromBytes(haxe.Resource.getBytes($v{resource}));
			}
		};
		return fields.filter(field -> field.name != "new").concat(replacement.fields);
	}
}
#end
