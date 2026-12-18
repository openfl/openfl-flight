package lime._internal.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

/** Builds a lookup from the adapter's declared AL enumerants. **/
class OpenALEnums
{
	public static function build():Array<Field>
	{
		final fields = Context.getBuildFields();
		final cases:Array<Case> = [];
		for (field in fields)
		{
			if (field.access == null || !field.access.contains(AStatic) || !field.access.contains(AInline)) continue;
			if (!field.access.contains(APublic) && (field.meta == null || !Lambda.exists(field.meta, entry -> entry.name == ":alEnum"))) continue;
			switch (field.kind)
			{
				case FVar(TPath(type), value) if (type.name == "Int" && value != null):
					cases.push({values: [macro $v{"AL_" + field.name}], expr: value});
				default:
			}
		}
		final position = Context.currentPos();
		final lookup = {expr: ESwitch(macro name, cases, macro 0), pos: position};
		fields.push({
			name: "enumValue",
			access: [APrivate, AStatic],
			kind: FFun({args: [{name: "name", type: macro:String}], ret: macro:Int, expr: macro return $e{lookup}}),
			pos: position
		});
		return fields;
	}
}
#end
