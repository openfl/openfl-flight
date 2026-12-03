#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.ExprTools;
#end

class NpmProperties
{
	public static macro function expose(type:Expr):Expr
	{
		final expressions:Array<Expr> = [];
		switch (Context.getType(ExprTools.toString(type)))
		{
			case TInst(reference, _):
				for (field in reference.get().fields.get())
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
								"((p, k, get, set) => { const d = Object.getOwnPropertyDescriptor(p, k); if (!d || d.configurable) Object.defineProperty(p, k, { get: get || undefined, set: set || undefined, configurable: true }); })({0}.prototype, {1}, {2}, {3})",
								$type, $v{name}, $getter, $setter
							));
						default:
					}
				}
			default:
		}
		return macro $b{expressions};
	}
}
