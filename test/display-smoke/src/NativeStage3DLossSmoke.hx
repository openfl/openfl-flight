import lime._internal.flight.HostRenderContext as RenderContext;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D.textures.Texture;
import openfl.events.ErrorEvent;
import openfl.events.Event;

class NativeStage3DLossSmoke
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final gl = backend == "sdl";
		final app = new Application();
		final window = app.createWindow(cast {width: 96, height: 64, title: "Stage3D context loss", storageRoot: Sys.args()[0], flightBackend: backend});
		final stage = window.stage;
		final layer = stage.stage3Ds[0];
		final initial = window.context;
		final order = new Array<String>();
		final sharedOrder = new Array<String>();
		var oldContext:Context3D = null;
		var oldBuffer:VertexBuffer3D = null;
		var oldTexture:Texture = null;
		var oldProgram:Program3D = null;
		var forced = false;
		var frames = 0;
		var lostFrame = 0;
		var finished = false;
		var renderedAfterLoss = false;

		layer.addEventListener(ErrorEvent.ERROR, (event:ErrorEvent) -> {
			if (gl || order.length != 0) throw event.text;
			order.push("unavailable");
		});
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = layer.context3D;
			if (!gl || context == null || context == oldContext) throw "Unexpected Stage3D context creation.";
			if (!forced)
			{
				oldContext = context;
				oldBuffer = context.createVertexBuffer(3, 2);
				oldTexture = context.createTexture(4, 4, BGRA, false);
				oldProgram = context.createProgram(GLSL);
				oldProgram.uploadSources("#version 330 core\nvoid main() { gl_Position = vec4(0.0); }",
					"#version 330 core\nout vec4 color; void main() { color = vec4(1.0); }");
				if (@:privateAccess oldBuffer.__id == null || @:privateAccess oldTexture.__glTexture == null
					|| @:privateAccess oldProgram.__glProgram == null)
					throw "The initial Stage3D resources were not created.";
				Sys.println("SDL reset notification strategy " + initial.gl.getParameter(0x8256));
			}
			else if (order.join(",") != "create,lost" || window.context == initial)
				throw "Stage3D recreation was out of order.";
			context.configureBackBuffer(32, 32, 0);
			context.clear(0.25, 0.5, 0.75, 1);
			context.present();
			order.push("create");
		});
		(cast window.onRenderContextLost : lime.app.Event<Void->Void>).add(() -> {
			if (window.context != null || layer.context3D != null) throw "The lost notification preceded disposal.";
			if (gl)
			{
				if (initial.gl != null || !StringTools.endsWith(oldContext.driverInfo, " (Disposed)"))
					throw "The old SDL context is usable after loss.";
				if (@:privateAccess oldBuffer.__context.gl != null || @:privateAccess oldTexture.__context.gl != null
					|| @:privateAccess oldProgram.__context.gl != null) throw "A Stage3D resource survived loss.";
				final bitmap = new BitmapData(4, 4, false, 0x804020);
				oldTexture.uploadFromBitmapData(bitmap);
				bitmap.dispose();
			}
			order.push("lost");
			lostFrame = frames;
			layer.requestContext3D();
			stage.invalidate();
		});
		(cast window.onRenderContextRestored : lime.app.Event<RenderContext->Void>).add(context -> {
			if (!gl || order.join(",") != "create,lost,create" || context != window.context || layer.context3D == null)
				throw "The restored notification preceded Stage3D creation.";
			order.push("restored");
		});
		@:privateAccess window.__sharedWindow.renderContextChanged.subscribe(context -> {
			final event = context == null ? "lost" : "restored";
			if (context != window.context || order[order.length - 1] != event) throw "Shared window context events were out of order.";
			sharedOrder.push(event);
		});
		stage.addEventListener(Event.RENDER, _ -> {
			if (window.context == null) throw "The lost context consumed a render invalidation.";
			if (lostFrame != 0) renderedAfterLoss = true;
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frames++;
			if (!forced && frames >= 4 && order.length != 0)
			{
				forced = true;
				if (!@:privateAccess window.__desktopHost.forceContextLoss()) throw "Could not force native context loss.";
			}
			if (lostFrame != 0 && frames >= lostFrame + 4)
			{
				final expected = gl ? "create,lost,create,restored" : "unavailable,lost";
				if (order.join(",") != expected) throw 'Expected $expected, got $order.';
				if (sharedOrder.join(",") != (gl ? "lost,restored" : "lost")) throw "Unexpected shared window context events.";
				if (gl && !renderedAfterLoss) throw "SDL did not render the pending invalidation after recovery.";
				if (!gl && (window.context != null || @:privateAccess window.__desktopHost.wgpuFrame != null
					|| !(@:privateAccess stage.__invalidated))) throw "Winit drew with a lost device.";
				finished = true;
				window.close();
			}
		});
		final timer = haxe.Timer.delay(() -> throw 'Timed out after $frames frames with $order.', 5000);
		layer.requestContext3D();
		app.exec();
		timer.stop();
		if (!finished) throw "The native context loss smoke did not finish.";
		Sys.println('PASS $backend context loss ' + order.join(","));
	}
}
