import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;
using Lambda;

class ApplicationEntry
{
	::if coupled::
	public static macro function run():Expr
	{
		final entry = ::entry::;
		switch (Context.follow(Context.getType(entry)))
		{
			case TInst(type, _):
				if (type.get().statics.get().exists(field -> field.name == "main"))
					return Context.parse('@:privateAccess ${entry}.main()', Context.currentPos());
				if (type.get().constructor != null)
					return Context.parse('openfl.Lib.current.addChild(new ${entry}())', Context.currentPos());
			default:
		}
		return Context.error('Invalid OpenFL entry point ${entry}', Context.currentPos());
	}
	::else::
	public static macro function create():Expr
	{
		final entry = ::entry::;
		if (!Context.unify(Context.getType(entry), Context.getType("lime.app.Application")))
			return Context.error('The Lime entry point ${entry} must extend lime.app.Application', Context.currentPos());
		return Context.parse('new ${entry}()', Context.currentPos());
	}
	::end::
}
