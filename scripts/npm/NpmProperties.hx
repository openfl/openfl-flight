#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.ExprTools;
#end

class NpmProperties
{
	public static macro function runtimeValue(type:String):Expr
	{
		final actual = Context.follow(Context.getType(type));
		switch (actual)
		{
			case TInst(reference, _):
				final cls = reference.get();
				final module = cls.module.split(".");
				if (cls.name != module[module.length - 1]) module.push(cls.name);
				final value = macro $p{module};
				if (cls.isInterface) return value;
				return macro {
					NpmProperties.expose($value);
					$value;
				};
			default:
				Context.fatalError('Expected a runtime class for ${type}, found ${actual}', Context.currentPos());
				return macro null;
		}
	}

	public static macro function expose(type:Expr):Expr
	{
		final expressions:Array<Expr> = [];
		switch (Context.getType(ExprTools.toString(type)))
		{
			case TInst(reference, _):
				final cls = reference.get();
				final groups = [
					{target: macro js.Syntax.code("{0}.prototype", $type), fields: cls.fields.get()},
					{target: type, fields: cls.statics.get()},
				];
				for (group in groups) for (field in group.fields)
				{
					if (!field.isPublic) continue;
					switch (field.kind)
					{
						case FVar(read, write) if (read == AccCall || (write == AccCall && read != AccNormal)):
							final name = field.name;
							final getter = read == AccCall
								? macro js.Syntax.code("function() { return this[{0}](); }", $v{"get_" + name})
								: macro null;
							final setter = write == AccCall
								? macro js.Syntax.code("function(value) { this[{0}](value); }", $v{"set_" + name})
								: macro null;
							expressions.push(macro js.Syntax.code(
								"((p, k, get, set) => { const d = Object.getOwnPropertyDescriptor(p, k); if (!d || d.configurable) Object.defineProperty(p, k, { get: get || undefined, set: set || undefined, configurable: true }); })({0}, {1}, {2}, {3})",
								${group.target}, $v{name}, $getter, $setter
							));
						default:
					}
				}
			default:
		}
		return macro $b{expressions};
	}
}
