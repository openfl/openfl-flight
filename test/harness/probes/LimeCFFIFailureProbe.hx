import lime.system.CFFI;

class LimeCFFIFailureProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final library = #if neko "std" #else "lime_test_extension" #end;
		final symbol = #if neko "sys_time" #else "bump" #end;
		final arity = #if neko 0 #else 1 #end;
		final firstMiss = #if cpp Sys.args().contains("lime-ndll-path") ? "load threw" : "null" #else "null" #end;
		final missingSymbol = #if cpp "null" #else "load threw" #end;
		final lazyMissingSymbol = #if cpp "null" #else "call threw" #end;

		check("missing library, first", firstMiss, () -> CFFI.load("lime_missing_extension_probe_18127", "bump", 1));
		check("missing library, second", "load threw", () -> CFFI.load("lime_missing_extension_probe_18127", "bump", 1));
		check("missing symbol, first", firstMiss, () -> CFFI.load(library, "missing_symbol_probe_18127", 1));
		check("existing primitive", "function", () -> CFFI.load(library, symbol, arity));
		check("missing symbol, cached", missingSymbol, () -> CFFI.load(library, "missing_symbol_probe_18127", 1));
		check("lazy missing library", "call threw", () -> CFFI.load("lime_missing_lazy_probe_18127", "bump", 1, true), true);
		check("lazy missing symbol", lazyMissingSymbol, () -> CFFI.load(library, "missing_lazy_symbol_probe_18127", 1, true), true);

		#if !harness_capture
		final unavailable = "missing_lime_backend_primitive";
		check("missing Flight Lime primitive, first", #if cpp "load threw" #else "null" #end, () -> CFFI.load("lime", unavailable, 1));
		check("missing Flight Lime primitive, cached", "load threw", () -> CFFI.load("lime", unavailable, 1));
		check("missing Flight Lime primitive, lazy", "call threw", () -> CFFI.load("lime", unavailable, 1, true), true);
		#if cpp
		check("missing Flight Lime primitive, typed", "call threw", () -> ReservedExtension.missing_lime_backend_primitive, true);
		#end
		#end

		Sys.println("PASS Lime CFFI missing libraries and symbols");
	}

	static function check(label:String, expected:String, load:Void->Dynamic, call:Bool = false):Void
	{
		var phase = "load";
		var actual:String;
		var detail:String = null;
		try
		{
			final primitive = load();
			if (primitive == null) actual = "null";
			else if (!Reflect.isFunction(primitive)) actual = "other";
			else if (!call) actual = "function";
			else
			{
				phase = "call";
				primitive(1);
				actual = "function returned";
			}
		}
		catch (error:Dynamic)
		{
			actual = '$phase threw';
			detail = Std.string(error);
		}
		if (actual != expected) throw '$label returned $actual, expected $expected. $detail';
		Sys.println('$label: $actual');
		if (detail != null) Sys.println('  $detail');
	}
}

#if (cpp && !harness_capture)
@:build(lime.system.CFFI.build())
private class ReservedExtension
{
	@:cffi public static function missing_lime_backend_primitive(value:Int):Int return -1;
}
#end
