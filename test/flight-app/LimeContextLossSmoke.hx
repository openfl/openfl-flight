import lime.app.Application;
import lime.graphics.RenderContext;

/**
	lime-flight's render context loss and restore, through Lime's public listeners: a forced loss dispatches
	`onRenderContextLost` once and `onRenderContextRestored` once, with the window's new context. The loss is
	forced through the host, as a driver reset would; nothing else reaches past the public API.
**/
class LimeContextLossSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({title: "Lime context loss", width: 64, height: 48});
		final initial = window.context;
		if (initial == null || initial.gl == null) throw "The SDL window has no OpenGL context to lose.";
		var lost = 0;
		var restored = 0;
		var restoredContext:RenderContext = null;
		var contextWhenLost:RenderContext = initial;
		var frames = 0;
		var forcedFrame = -1;
		var restoredFrame = -1;
		window.onRenderContextLost.add(() -> {
			lost++;
			contextWhenLost = window.context;
		});
		window.onRenderContextRestored.add(context -> {
			restored++;
			restoredContext = context;
			restoredFrame = frames;
		});
		app.onUpdate.add(_ -> {
			frames++;
			if (forcedFrame < 0 && frames == 3)
			{
				final force = @:privateAccess window.host.operations.forceContextLoss;
				if (force == null || !force()) throw "The host could not force a context loss.";
				forcedFrame = frames;
			}
			// A few frames past the restore, so a second dispatch of either would be seen
			if (restoredFrame >= 0 && frames == restoredFrame + 10)
			{
				if (lost != 1 || restored != 1) throw 'Lost was dispatched $lost times and restored $restored times, not once each.';
				if (contextWhenLost != null) throw "The window still had its old context when the loss was dispatched.";
				if (restoredContext == null || restoredContext != window.context || restoredContext == initial || restoredContext.gl == null)
					throw "The restored notification did not carry the window's new OpenGL context.";
				Sys.println("PASS Lime render context loss and restore, each dispatched once through public listeners");
				window.close();
			}
			if (frames > 600) throw 'No restore after the forced loss (lost $lost, restored $restored).';
		});
		if (app.exec() != 0) throw "The Lime app did not exit cleanly.";
	}
}
