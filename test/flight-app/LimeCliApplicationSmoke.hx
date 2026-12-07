import lime.app.Application;
import lime.graphics.RenderContext;
import lime.utils.Assets;

class LimeCliApplicationSmoke extends Application
{
	var ready = false;

	public override function onPreloadComplete():Void
	{
		if (meta.get("name") != "Standalone Lime CLI" || window.width != 140 || window.height != 96 || window.frameRate != 30)
			throw "The CLI lost metadata or window attributes.";
		if (Assets.getText("assets/message.txt") != "Standalone Lime assets\n") throw "The CLI did not preload the text asset.";
		ready = true;
	}

	public override function render(context:RenderContext):Void
	{
		if (!ready) return;
		ready = false;
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime CLI application, assets, window and render");
		window.close();
		#end
	}
}
