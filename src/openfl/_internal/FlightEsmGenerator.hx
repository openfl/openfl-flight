package openfl._internal;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Type;

/** Preserves Haxe property lookup in modules emitted by the pinned Flight generator. **/
class FlightEsmGenerator extends EsmGenerator
{
	public static function configure():Void
	{
		Compiler.setCustomJSGenerator(api -> new FlightEsmGenerator(api).generate());
	}

	override function genClass(type:ClassType):Void
	{
		super.genClass(type);
		final binding = flatName(getPath(type));
		emitProperties(binding + ".prototype", type.fields.get());
		emitProperties(binding, type.statics.get());
	}

	function emitProperties(target:String, fields:Array<ClassField>):Void
	{
		final retained = new Map<String, Bool>();
		for (field in fields) retained.set(field.name, true);

		final accessors = [];
		for (field in fields)
		{
			switch (field.kind)
			{
				case FVar(read, write):
					final getter = "get_" + field.name;
					final setter = "set_" + field.name;
					if (read == AccCall && retained.exists(getter)) accessors.push(api.quoteString(getter) + ": " + api.quoteString(getter));
					if (write == AccCall && retained.exists(setter)) accessors.push(api.quoteString(setter) + ": " + api.quoteString(setter));
				default:
			}
		}

		if (accessors.length == 0) return;
		final table = "{ " + accessors.join(", ") + " }";
		print('$target.__properties__ = Object.assign(Object.create($target.__properties__ || null), $table)');
		newline();
	}
}
#end
