package lime._internal.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

/**
	Holds OpenALLock through each OpenAL and ALC entry point on the desktop host's threaded targets, as OpenAL Soft
	locks its own state, so OpenAL may be called from any thread. Each public static function with a body and a
	declared return type keeps its signature and becomes a wrapper that takes the lock and calls the original body,
	moved to a private function. Those without a return type only call other entry points.
**/
class OpenALLockMacro
{
	public static function build():Array<Field>
	{
		final fields = Context.getBuildFields();
		if (!Context.defined("openfl_flight_native_host") || !Context.defined("target.threaded")) return fields;

		final added:Array<Field> = [];
		for (field in fields)
		{
			if (field.access == null || field.access.indexOf(APublic) < 0 || field.access.indexOf(AStatic) < 0
				|| field.access.indexOf(AInline) >= 0 || field.access.indexOf(AMacro) >= 0) continue;
			switch (field.kind)
			{
				case FFun(fn) if (fn.expr != null && fn.ret != null):
					final implName = "__openALLocked_" + field.name;
					added.push({
						name: implName,
						access: [APrivate, AStatic],
						kind: FFun({args: fn.args, ret: fn.ret, expr: fn.expr, params: fn.params}),
						pos: field.pos,
						meta: [{name: ":noCompletion", pos: field.pos}]
					});
					final call:Expr = {expr: ECall(macro $i{implName}, [for (arg in fn.args) macro $i{arg.name}]), pos: field.pos};
					final isVoid = switch (fn.ret)
					{
						case TPath({name: "Void", pack: [], params: []}): true;
						default: false;
					};
					final body = isVoid ? macro
						{
							lime.media.openal._internal.OpenALLock.acquire();
							try
							{
								$call;
							}
							catch (e:haxe.Exception)
							{
								lime.media.openal._internal.OpenALLock.release();
								throw e;
							}
							lime.media.openal._internal.OpenALLock.release();
						} : macro
						{
							lime.media.openal._internal.OpenALLock.acquire();
							final __result = try
							{
								$call;
							}
							catch (e:haxe.Exception)
							{
								lime.media.openal._internal.OpenALLock.release();
								throw e;
							}
							lime.media.openal._internal.OpenALLock.release();
							return __result;
						};
					field.kind = FFun({
						args: [for (arg in fn.args) {name: arg.name, opt: arg.opt, type: arg.type, value: arg.value, meta: arg.meta}],
						ret: fn.ret,
						expr: body,
						params: fn.params
					});
				default:
			}
		}
		return fields.concat(added);
	}
}
#end
