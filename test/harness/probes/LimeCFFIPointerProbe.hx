import lime.system.CFFIPointer;

class LimeCFFIPointerProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final library = Sys.args()[0];
		final address:Float = cpp.Lib.load(library, "pointer_address", 0)();
		final pointer = new CFFIPointer(cpp.Lib.load(library, "make_pointer", 0)());
		if (address <= 0 || pointer.get() != address || pointer == 0)
			throw "CFFIPointer did not expose the extension's native address.";
		if (new CFFIPointer(null).get() != 0) throw "A null CFFI pointer returned a nonzero address.";
		#if lime_flight
		final managed = new lime.system.CFFIPointer.ManagedHandle();
		if (new CFFIPointer(managed).get() != managed.id) throw "A shared Flight handle lost its identity.";
		#end
		Sys.println("PASS Lime CFFI extension address, null pointer and handle identity");
	}
}
