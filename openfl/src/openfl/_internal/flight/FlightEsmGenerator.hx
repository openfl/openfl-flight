package openfl._internal.flight;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Type;

/** Preserves Haxe runtime type and property lookup in Flight ESM modules. **/
class FlightEsmGenerator extends EsmGenerator
{
	public static function configure():Void
	{
		Compiler.setCustomJSGenerator(api -> new FlightEsmGenerator(api).generate());
	}

	override function genType(type:Type):Void
	{
		super.genType(type);
		switch (type)
		{
			case TInst(reference, _) if (reference.get().isExtern && getPath(reference.get()) == "Math"):
				if (api.hasFeature("js.Boot.isClass") || api.hasFeature("Type.getClassName"))
				{
					print('Math.__name__ = "Math"');
					newline();
				}
			default:
		}
	}

	override function genClass(type:ClassType):Void
	{
		super.genClass(type);
		final binding = flatName(getPath(type));
		if (type.isInterface && api.hasFeature("js.Boot.__instanceof"))
		{
			print('$binding.__isInterface__ = true');
			newline();
		}
		if (type.interfaces.length > 0 && api.hasFeature("js.Boot.__interfLoop"))
		{
			final interfaces = type.interfaces.map(contract -> getType(TInst(contract.t, contract.params)));
			print('$binding.__interfaces__ = [${interfaces.join(", ")}]');
			newline();
		}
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
