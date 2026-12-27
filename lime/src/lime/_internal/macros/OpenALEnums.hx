package lime._internal.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;
#end

/** Looks up one of the calling class's AL enumerants by its `AL_` name. **/
class OpenALEnums
{
	/**
		Expands to a switch over the calling class's public static inline Int constants, and the private ones marked
		`@:alEnum`, keyed by `"AL_" + name`, with 0 for a name it does not have. It is an expression macro rather than
		a `@:build` on the class, so `AL` carries the same metadata as Lime's.
	**/
	public static macro function lookup(name:Expr):Expr
	{
		final owner = Context.getLocalClass().get();
		final cases:Array<Case> = [];
		for (field in owner.statics.get())
		{
			switch (field.kind)
			{
				case FVar(AccInline, _):
				default:
					continue;
			}
			if (!field.isPublic && !field.meta.has(":alEnum")) continue;
			switch (Context.followWithAbstracts(field.type))
			{
				case TAbstract(_.get() => {name: "Int", pack: []}, _):
				default:
					continue;
			}
			final value = field.expr();
			if (value == null) continue;
			cases.push({values: [macro $v{"AL_" + field.name}], expr: Context.getTypedExpr(value)});
		}
		return {expr: ESwitch(name, cases, macro 0), pos: Context.currentPos()};
	}
}
