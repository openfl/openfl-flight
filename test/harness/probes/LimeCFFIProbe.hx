import lime.system.CFFI;
import lime.system.System;

class LimeCFFIProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final available = #if lime_cffi true #else false #end;
		if (CFFI.available != available || CFFI.enabled != #if disable_cffi false #else available #end)
			throw "Unexpected CFFI availability.";

		#if (cpp && lime_cffi && !disable_cffi)
		final regular = System.load("lime_test_extension", "bump", 1);
		final lazy = CFFI.load("lime_test_extension", "bump", 1, true);
		if (regular == null || regular(40) != 42 || lazy(40) != 42 || TestExtension.bump(40) != 42)
			throw "The extension primitive returned an unexpected value.";
		#if !harness_capture
		final prime = CFFI.loadPrime("lime_test_extension", "bump", "ii");
		if (prime.call(40) != 42) throw "The prime wrapper returned an unexpected value.";
		#end
		#else
		if (TestExtension.bump(40) != 0) throw "The disabled extension macro returned the wrong default.";
		#end

		CFFI.enabled = false;
		final disabled = System.load("lime_test_extension", "bump", 1);
		if (!Reflect.isFunction(disabled) || !Reflect.isObject(disabled(40))) throw "Disabled CFFI should return a callable fallback.";
		System.disableCFFI = true;
		if (!System.disableCFFI) throw "System.disableCFFI did not retain its value.";

		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime CFFI extension and disabled-target behavior");
		#end
	}
}

@:build(lime.system.CFFI.build("lime_test_extension"))
private class TestExtension
{
	@:cffi public static function bump(value:Int):Int return -1;
}
