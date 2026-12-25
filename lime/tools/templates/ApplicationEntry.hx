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
				// As OpenFL's DocumentClass: the document's constructor already sees the stage, then it joins Lib.current
				// and receives ADDED_TO_STAGE. openfl-flight's DisplayObject takes the stage its constructor reports from
				// __initStageReference; stock OpenFL has no such field, so its document is built as stock's tools build it.
				final stageReference = switch (Context.follow(Context.getType("openfl.display.DisplayObject")))
				{
					case TInst(display, _): display.get().statics.get().exists(field -> field.name == "__initStageReference");
					default: false;
				}
				if (type.get().constructor != null)
					return Context.parse('{
						final current = openfl.Lib.current;
						${stageReference ? "@:privateAccess openfl.display.DisplayObject.__initStageReference = current.stage;" : ""}
						final document = new ${entry}();
						current.addChild(document);
						document.dispatchEvent(new openfl.events.Event(openfl.events.Event.ADDED_TO_STAGE, false, false));
					}', Context.currentPos());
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
