import js.Browser;
import lime.utils.UInt8Array;
import openfl.display.Application;
import openfl.display.DOMRenderer;
import openfl.display.Shape;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.RenderEvent;

class Stage3DDomProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow({width: 96, height: 72, context: {type: "dom", background: 0x111111}});
		final stage = window.stage;
		stage.scaleMode = SHOW_ALL;
		stage.align = BOTTOM_RIGHT;
		final shape = new Shape();
		shape.graphics.beginFill(0x00FF00);
		shape.graphics.drawRect(4, 4, 8, 8);
		shape.graphics.endFill();
		stage.addChild(shape);
		#if !harness_capture
		final overlay = Browser.document.createDivElement();
		overlay.style.cssText = "width:8px;height:8px;background:lime;";
		shape.addEventListener(RenderEvent.RENDER_DOM, event -> (cast event.renderer : DOMRenderer).applyStyle(shape, overlay));
		#end
		final layer = stage.stage3Ds[0];
		layer.x = 13.25;
		layer.y = 7.75;
		layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		var resized = false;
		#if !harness_capture
		var generation = 0;
		var requestedLoss = false;
		#end
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			#if !harness_capture
			final currentGeneration = ++generation;
			#end
			final context = layer.context3D;
			context.configureBackBuffer(32, 32, 0);
			context.clear(1, 0, 0);
			context.present();
			final gl:Dynamic = @:privateAccess context.gl;
			final pixels = new UInt8Array(4);
			function checkFrame():Void
			{
				if (layer.context3D != context) return;
				gl.readPixels(16, gl.drawingBufferHeight - 12, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
				if (pixels[0] != 255 || pixels[1] != 0 || pixels[2] != 0) return;
				if (!resized)
				{
					resized = true;
					window.resize(124, 92);
					return;
				}
				if (gl.drawingBufferWidth != 124 || gl.drawingBufferHeight != 92) return;
				final projection = @:privateAccess layer.__projectionTransform.rawData;
				if (Math.abs(projection[0] - 2.0 / 124) > 0.0001 || Math.abs(projection[5] + 2.0 / 92) > 0.0001)
					throw "Stage3D did not update its projection after a DOM window resize.";
				if (context.backBufferWidth != 32 || context.backBufferHeight != 32)
					throw "The application back buffer changed size during a DOM resize.";
				#if !harness_capture
				final container:js.html.Element = window.context.dom;
				if (!container.contains(overlay) || container.style.zIndex != "1" || window.context.webgl != null)
					throw "The DOM display list must stay above the Stage3D canvas.";
				if (currentGeneration == 1)
				{
					if (requestedLoss) return;
					requestedLoss = true;
					final loss:{loseContext:Void->Void, restoreContext:Void->Void} = gl.getExtension("WEBGL_lose_context");
					if (loss == null) throw "The Chromium loss extension is unavailable.";
					final canvas:js.html.CanvasElement = gl.canvas;
					canvas.addEventListener("webglcontextlost", _ -> {
						if (layer.context3D != null || window.context.dom != container || !container.contains(overlay))
							throw "Stage3D context loss disrupted the DOM renderer.";
						Browser.window.setTimeout(() -> loss.restoreContext(), 20);
					}, {once: true});
					loss.loseContext();
					return;
				}
				#end
				Browser.document.body.dataset.stage3dDom = "pass";
			}
			#if harness_capture
			window.onRender.add(_ -> checkFrame());
			#else
			flight.esm.Signals.connectSignal(cast window.onRender, _ -> checkFrame());
			#end
		});
		layer.requestContext3D();
	}
}
