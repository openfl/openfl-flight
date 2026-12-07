import lime.graphics.RenderContext;

class SharedLimeRenderSmoke
{
	static function main():Void
	{
		final lime = new LimeRenderApplication();
		final removed = new LimeRenderApplication();
		lime.addModule(removed);
		lime.onUpdate.dispatch(1);
		lime.removeModule(removed);
		if (lime.updates != 1 || removed.updates != 1) throw "The registered application missed its update.";

		final app = new openfl.display.Application();
		final parameters = {fixture: "shared render"};
		final window = app.createWindow({width: 160, height: 100, parameters: parameters
			#if !html5
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final shared = lime.window;
		final context = shared.context;
		if (context == null || context != window.context) throw "The facades did not share their original render context.";
		if (shared.id < 0 || shared.parameters != parameters || shared.toString() != "[object Window]")
			throw "The Lime window lost its identity or creation parameters.";
		shared.title = "Lime title";
		if (window.title != "Lime title") throw "The Lime title did not reach the host.";
		window.title = "Shared title";
		if (shared.title != "Shared title") throw "Lime did not observe the updated host title.";
		shared.visible = false;
		if (!shared.hidden || window.visible) throw "The shared window did not hide.";
		window.visible = true;
		if (shared.hidden || !shared.visible) throw "Lime did not observe its window becoming visible.";
		shared.frameRate = 30;
		if (window.frameRate != 30 || shared.frameRate != 30) throw "The frame rate did not reach the host.";
		#if html5
		shared.frameRate = 0;
		if (window.frameRate != 1 || shared.frameRate != 0) throw "Expected Lime's one-second frame interval.";
		shared.frameRate = 120;
		if (window.frameRate != 0 || shared.frameRate != 60) throw "Expected the browser's native animation cadence.";
		#end
		var renders = 0;
		var lost = false;
		var restored = false;

		#if html5
		final loss:Dynamic = context.webgl.getExtension("WEBGL_lose_context");
		if (loss == null) throw "WEBGL_lose_context is required by this probe.";
		shared.onRenderContextLost.add(() -> {
			if (shared.context != null || lime.lost != 1) throw "Context was still live during the loss notification.";
			lost = true;
			js.Browser.window.setTimeout(() -> loss.restoreContext(), 0);
		});
		shared.onRenderContextRestored.add(value -> {
			if (!lost || value != context || shared.context != value || lime.restored != 1)
				throw "The restored context was unavailable during notification.";
			restored = true;
		});
		#end

		lime.onExit.add(code -> {
			if (code != 0 || lime.exits != 1 || removed.exits != 0 || removed.updates != 1)
				throw "Module exit was not delivered once to the active application.";
			#if html5
			if (!lost || !restored || renders < 2) throw "The browser did not render before and after context loss.";
			js.Browser.document.body.dataset.flightApp = "pass";
			#else
			if (renders != 1) throw "The desktop rendered again after closing from onRender.";
			Sys.println("PASS shared Lime render and module lifecycle");
			#end
		});

		shared.onRender.add(value -> {
			if (value != context || lime.renders != ++renders || lime.updates <= renders)
				throw "Expected one Lime render with the active context after the frame update.";
			#if html5
			if (renders == 1) loss.loseContext();
			if (lost && !restored) throw "Lime rendered during context loss.";
			if (restored) window.close();
			#else
			window.close();
			#end
		});
		if (lime.exec() != 0) throw "The shared application returned an unexpected exit code.";
		#if !html5
		if (lime.exits != 1) throw "The desktop loop exited without delivering Lime's exit hook.";
		#end
	}
}

private class LimeRenderApplication extends lime.app.Application
{
	public var updates(default, null) = 0;
	public var renders(default, null) = 0;
	public var exits(default, null) = 0;
	public var lost(default, null) = 0;
	public var restored(default, null) = 0;

	public override function update(deltaTime:Int):Void updates++;
	public override function render(context:RenderContext):Void renders++;
	public override function onModuleExit(code:Int):Void exits++;
	public override function onRenderContextLost():Void lost++;
	public override function onRenderContextRestored(context:RenderContext):Void restored++;
}
