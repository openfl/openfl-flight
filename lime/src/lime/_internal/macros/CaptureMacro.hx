package lime._internal.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Type;
import haxe.macro.TypedExprTools;

/**
	Adds ALC's capture backend (lime.media.openal._internal.NativeCapture, over OpenAL Soft) to an application only
	when it captures: when it uses lime.media.AudioInput or one of ALC's capture calls. ALC finds the backend by name,
	so an application that only plays sound never loads it, and HashLink never resolves OpenAL Soft's natives at
	startup, nor does hxcpp link it.
**/
class CaptureMacro
{
	private static inline final BACKEND = "lime.media.openal._internal.NativeCapture";
	private static inline final NATIVE_CFFI = "lime._internal.backend.native.NativeCFFI";
	private static final CAPTURE_CALLS = [
		"captureOpenDevice", "captureCloseDevice", "captureStart", "captureStop", "captureSamples", "getStringList"
	];

	private static final IGNORED_PACKAGES = ["flight", "flight_hx", "haxe", "sys", "hl", "cpp", "eval", "js", "neko"];

	private static var added = false;

	public static function register():Void
	{
		Context.onAfterTyping(check);
	}

	private static function check(types:Array<ModuleType>):Void
	{
		if (added) return;
		for (type in types)
		{
			switch (type)
			{
				case TClassDecl(reference):
					final c = reference.get();
					// Flight's bindings and Haxe's standard library cannot call ALC, and are most of what is typed
					if (c.isExtern || IGNORED_PACKAGES.contains(c.pack[0])) continue;
					if (c.module == "lime.media.AudioInput" || c.module == BACKEND)
					{
						if (c.module == "lime.media.AudioInput") include();
						if (added) return;
						continue;
					}
					// ALC's own capture calls name each other, and NativeCFFI's raw open calls one
					if (c.module == "lime.media.openal.ALC" || c.module == NATIVE_CFFI) continue;
					final fields = c.statics.get().concat(c.fields.get());
					if (c.constructor != null) fields.push(c.constructor.get());
					for (field in fields)
					{
						final expression = field.expr();
						if (expression != null && callsCapture(expression))
						{
							include();
							return;
						}
					}
				default:
			}
		}
	}

	private static function callsCapture(expression:TypedExpr):Bool
	{
		var found = false;
		function visit(e:TypedExpr):Void
		{
			if (found) return;
			switch (e.expr)
			{
				case TField(_, FStatic(owner, field)) if (owner.get().module == "lime.media.openal.ALC" && CAPTURE_CALLS.contains(field.get().name)):
					found = true;
				case TField(_, FStatic(owner, field)) if (owner.get().module == NATIVE_CFFI && field.get().name == "lime_alc_capture_open_device"):
					found = true;
				default:
					TypedExprTools.iter(e, visit);
			}
		}
		visit(expression);
		return found;
	}

	private static function include():Void
	{
		added = true;
		// Typing it here adds it to the compilation, and typing runs again with it
		Context.getType(BACKEND);
	}
}
#end
