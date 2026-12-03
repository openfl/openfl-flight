import js.Browser;
import openfl.display.Application;
import openfl.events.Event;

class PublicRenderEligibilityWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100});
		final stage = window.stage;
		final host = @:privateAccess window.__webWindow;
		final loseContext:Dynamic = host.frame.context.getExtension("WEBGL_lose_context");
		if (loseContext == null) throw "The browser did not expose context loss.";

		var lost = false;
		var frames = 0;
		stage.addEventListener(Event.RENDER, _ -> throw "Stage rendered during context loss.");
		host.canvas.addEventListener("webglcontextlost", event -> {
			event.preventDefault();
			lost = true;
			stage.invalidate();
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (!lost || ++frames != 3) return;
			if (!(@:privateAccess stage.__invalidated)) throw "The undrawn Stage frame consumed its invalidation.";
			window.close();
			Browser.document.body.dataset.renderEvent = "pass";
		});
		loseContext.loseContext();
	}
}
