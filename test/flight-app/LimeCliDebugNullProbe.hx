import lime.app.Application;

// A `lime build <target> -debug` build must be a Haxe debug build, as with stock Lime.
// On hxcpp that enables HXCPP_CHECK_POINTER, so a null access throws instead of ending the process.
class LimeCliDebugNullProbe extends Application
{
	public function new()
	{
		super();
		#if !debug
		throw "The -debug build did not compile with Haxe -debug.";
		#end
		var target:Dynamic = null;
		var thrown = false;
		try
		{
			target.premultiplied = true;
		}
		catch (error:Dynamic)
		{
			thrown = true;
		}
		if (!thrown) throw "A null field write did not throw.";
		Sys.println("PASS Lime CLI debug build throws on null access");
		Sys.exit(0);
	}
}
