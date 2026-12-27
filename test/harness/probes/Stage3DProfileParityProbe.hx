import openfl.Vector;
import openfl.display.Application;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DProfile;
import openfl.events.ErrorEvent;
import openfl.events.Event;

class Stage3DProfileParityProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final mode = #if js new js.html.URL(js.Browser.window.location.href).searchParams.get("mode") #else Sys.args()[0] #end;
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48
			#if js, element: js.Browser.document.body #end
			#if (!harness_capture && sys), storageRoot: Sys.args()[1], flightBackend: "sdl" #end});
		final layer = window.stage.stage3Ds[0];
		var requested = false;
		var observed:String = null;
		var first:Context3D = null;
		function finish(result:String):Void
		{
			if (!requested) throw "Stage3D completed synchronously.";
			observed = result;
			#if js
			js.Browser.document.body.dataset.stage3dProfile = result;
			#else
			Sys.println('PROFILE $mode $result');
			window.close();
			#end
		}
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = layer.context3D;
			if (context == null) throw "Stage3D signaled creation without a context.";
			if (mode == "reuse" && first == null)
			{
				first = context;
				requested = false;
				layer.requestContext3D(AUTO, BASELINE_CONSTRAINED);
				requested = true;
				return;
			}
			if (first != null && context != first) throw "Stage3D replaced the live context.";
			final profile:String = context.profile;
			finish('create:$profile');
		});
		layer.addEventListener(ErrorEvent.ERROR, _ -> finish("error"));
		final profiles:Map<String, Context3DProfile> = [
			"baselineConstrained" => BASELINE_CONSTRAINED, "baseline" => BASELINE, "baselineExtended" => BASELINE_EXTENDED,
			"standardConstrained" => STANDARD_CONSTRAINED, "standard" => STANDARD, "standardExtended" => STANDARD_EXTENDED
		];
		switch (mode)
		{
			case "auto", "reuse": layer.requestContext3D();
			case "matching": layer.requestContext3DMatchingProfiles(Vector.ofArray([BASELINE, STANDARD, BASELINE_EXTENDED]));
			case "matching-baseline": layer.requestContext3DMatchingProfiles(Vector.ofArray([BASELINE, BASELINE_EXTENDED]));
			case "software": layer.requestContext3D(SOFTWARE, BASELINE);
			default:
				if (!profiles.exists(mode)) throw 'Unexpected profile case $mode.';
				layer.requestContext3D(AUTO, profiles[mode]);
		}
		requested = true;
		#if sys
		if (app.exec() != 0 || observed == null) throw "Stage3D profile capture did not finish.";
		if (observed != "create:standard") throw 'Expected create:standard for $mode, observed $observed.';
		#end
	}
}
