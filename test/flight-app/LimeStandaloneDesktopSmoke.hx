import lime.app.Application;
import lime.graphics.RenderContextType;
import lime.math.Rectangle;

class LimeStandaloneDesktopSmoke
{
	static function main():Void
	{
		final app = new Application();
		var creates = 0;
		var updates = 0;
		var renders = 0;
		var extraRenders = 0;
		var resized = false;
		var moved = false;
		var timerFired = false;
		#if !lime_window_reference
		var nativeGl:lime._internal.flight.NativeGLCommands = null;
		var bufferName = 0;
		#end
		app.meta.set("file", "LimeStandaloneDesktopSmoke");
		app.onCreateWindow.add(_ -> creates++);
		final first = app.createWindow({title: "Lime standalone desktop", width: 140, height: 96, resizable: true});
		final winit = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit";
		final second = app.createWindow({title: "Lime secondary desktop", width: 120, height: 80});
		if (creates != 2 || app.window != first || app.windows[0] != first)
			throw "Lime did not register the standalone windows.";
		first.onClose.add(() -> first.onClose.cancel(), true, 100);
		first.close();
		if (app.window != first) throw "The canceled close removed the primary window.";
		first.onResize.add((width, height) -> {
			if (width == 170 && height == 114) resized = true;
		});
		first.onMove.add((x, y) -> {
			if (x == 45 && y == 63) moved = true;
		});
		first.onRender.add(context -> {
			if (context != first.context || context.window != first) throw "The window lost its render context.";
			#if !lime_window_reference
			if (!winit && (context.type != RenderContextType.OPENGL || context.gl == null))
				throw "Lime did not select the SDL GL context.";
			if (!winit && (context.webgl == null || context.webgl2 != null))
				throw "The SDL desktop context exposed the wrong WebGL views.";
			if (winit && context.type != RenderContextType.CUSTOM) throw "Lime lost the Winit context.";
			if (!winit && nativeGl == null)
			{
				nativeGl = context.gl;
				final buffer = nativeGl.createObject(BUFFER);
				bufferName = nativeGl.objectName(BUFFER, buffer);
				if (bufferName == 0) throw "The window could not allocate a native GL buffer.";
			}
			#end
			if (!winit && renders == 0)
			{
				final gl = context.gl;
				gl.clearColor(0, 0, 0, 1);
				gl.clear(gl.COLOR_BUFFER_BIT);
				gl.enable(gl.SCISSOR_TEST);
				gl.scissor(0, 0, first.width, first.height - 1);
				gl.clearColor(1, 0, 0, 1);
				gl.clear(gl.COLOR_BUFFER_BIT);
				gl.disable(gl.SCISSOR_TEST);
				#if !lime_window_reference
				gl.bindBuffer(0x88EB, bufferName);
				#end
				final image = first.readPixels(new Rectangle(0, 0, 2, 2));
				if (image == null || image.width != 2 || image.height != 2
					|| image.getPixel32(1, 0, RGBA32) != 0x000000FF || image.getPixel32(1, 1, RGBA32) != 0xFF0000FF)
					throw 'Desktop framebuffer readback returned ${image?.getPixel32(1, 0, RGBA32)} and ${image?.getPixel32(1, 1, RGBA32)}. GL error ${gl.getError()}.';
				#if !lime_window_reference
				if (gl.getInteger(0x88ED) != bufferName) throw "The framebuffer read changed the pixel buffer binding.";
				gl.bindBuffer(0x88EB, null);
				#end
			}
			renders++;
		});
		second.onRender.add(context -> {
			if (context != second.context || context == first.context || context.window != second)
				throw "The windows shared the wrong render context.";
			extraRenders++;
		});
		haxe.Timer.delay(() -> {
			first.resize(170, 114);
			first.move(45, 63);
			timerFired = true;
		}, 80);
		final deadline = Sys.time() + 4;
		app.onUpdate.add(delta -> {
			if (delta < 0 || Sys.time() > deadline) throw "The standalone event loop did not finish.";
			updates++;
			if (renders < 2 || extraRenders < 2 || !resized || !moved || !timerFired) return;
			if (first.width != 170 || first.height != 114 || first.x != 45 || first.y != 63)
				throw "Lime reports stale standalone geometry.";
			first.maximized = true;
			if (!first.maximized || first.minimized || second.maximized) throw "A maximize request changed the wrong standalone window.";
			first.minimized = true;
			if (first.maximized || !first.minimized || second.minimized) throw "A minimize request changed the wrong standalone window.";
			first.minimized = false;
			if (first.maximized || first.minimized) throw "A standalone restore request left the window minimized or maximized.";
			second.close();
			if (app.window != first || app.windows.length != 1)
				throw "Closing the secondary window disturbed the primary window.";
			if (updates < 2) throw "The standalone application did not receive update callbacks.";
			Sys.println("PASS standalone Lime native creation, update, render, resize and close");
			first.close();
		});
		if (app.exec() != 0 || app.windows.length != 0) throw "The Lime app did not exit after the last window closed.";
		#if !lime_window_reference
		if (!winit && nativeGl.rememberObject(BUFFER, bufferName) != null)
			throw "The window's GL object registry survived native teardown.";
		#end
	}
}
