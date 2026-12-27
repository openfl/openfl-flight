import openfl.display.Application;
import openfl.display.OpenGLRenderer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;
#if js
import flight.esm.Signals;
import js.Browser;
import js.lib.Uint8Array;
#end

class NativeCachedRenderEventProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL cached render event",
			width: 128,
			height: 64,
			context: {hardware: true},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: "sdl"
			#end
		});
		final stage = window.stage;
		stage.color = 0x14283C;
		var frame = 0;
		final calls:Array<String> = [];
		final cachedRenderers = new Map<String, OpenGLRenderer>();
		final clips = [{name: "plain", x: 8}, {name: "cached", x: 48}, {name: "filtered", x: 88}];
		var cachedChild:Shape = null;
		var cachedSprite:Sprite = null;
		for (clip in clips)
		{
			final sprite = new Sprite();
			sprite.x = clip.x;
			sprite.y = 8;
			final child = new Shape();
			child.x = 3;
			child.y = 4;
			paint(child, 0x215FA0);
			sprite.addChild(child);
			if (clip.name == "cached")
			{
				sprite.cacheAsBitmap = true;
				cachedChild = child;
				cachedSprite = sprite;
			}
			else if (clip.name == "filtered")
			{
				sprite.filters = [new ColorMatrixFilter([
					0, 0, 1, 0, 0,
					0, 1, 0, 0, 0,
					1, 0, 0, 0, 0,
					0, 0, 0, 1, 0
				])];
			}
			stage.addChild(sprite);
			sprite.addEventListener(RenderEvent.RENDER_OPENGL, event -> {
				checkMatrix(event, sprite.x, 8);
				final renderer = cast(event.renderer, OpenGLRenderer);
				final gl = #if js (cast renderer.gl : Dynamic) #else renderer.gl #end;
				final viewport:#if harness_capture lime.utils.Int32Array #else Array<Int> #end = cast gl.getParameter(gl.VIEWPORT);
				if (viewport[2] == 128) calls.push(clip.name + " screen");
				else
				{
					calls.push(clip.name + " bake");
					cachedRenderers.set(clip.name, renderer);
				}
			});
			child.addEventListener(RenderEvent.RENDER_OPENGL, event -> {
				checkMatrix(event, sprite.x + 3, 12);
				calls.push(clip.name + " child");
				if (clip.name == "plain") return;
				final renderer = cast(event.renderer, OpenGLRenderer);
				if (cachedRenderers.get(clip.name) != renderer) throw "The cache owner and its child received different renderers.";
				final gl = #if js (cast renderer.gl : Dynamic) #else renderer.gl #end;
				final viewport:#if harness_capture lime.utils.Int32Array #else Array<Int> #end = cast gl.getParameter(gl.VIEWPORT);
				final projection:#if harness_capture lime.math.Matrix4 #else Array<Float> #end = cast renderer.getMatrix(event.objectMatrix);
				final x = Math.round((projection[12] + 1) * viewport[2] / 2);
				final y = Math.round((projection[13] + 1) * viewport[3] / 2);
				final down = projection[5] > 0;
				if (x != 0 || y != (down ? 0 : viewport[3])) throw 'Unexpected cache projection $x,$y for viewport ${viewport[2]},${viewport[3]}.';
				gl.enable(gl.SCISSOR_TEST);
				if (clip.name == "filtered") gl.scissor(x, down ? y : y - 12, 14, 12);
				else gl.scissor(x + 4, down ? y + 4 : y - 7, 3, 3);
				gl.clearColor(0.8, 0.2, 0.4, 1);
				gl.clear(gl.COLOR_BUFFER_BIT);
				gl.disable(gl.SCISSOR_TEST);
			});
		}

		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			final expected = switch (++frame)
			{
				case 2: "plain screen|plain child|cached bake|cached child|cached screen|filtered bake|filtered child|filtered screen";
				case 3: "plain screen|plain child|cached screen|filtered screen";
				case 4: "plain screen|plain child|cached bake|cached child|cached screen|filtered screen";
				case 5: "plain screen|plain child|cached screen|filtered screen";
				default: null;
			};
			if (expected != null && calls.join("|") != expected) throw 'Unexpected cache callback sequence on frame ${frame - 1}. ${calls.join("|")}';
			calls.resize(0);
			if (frame <= 4) stage.color = 0x14283C + frame;
			if (frame == 3) paint(cachedChild, 0x117755);
			if (frame == 4) cachedSprite.x += 2;
			#if !js
			if (frame == 5) Sys.println("OPENFL_RENDER_EVENT_READY");
			#end
		});
		#if js
		Signals.connectSignal(cast window.onRender, _ -> {
			if (frame != 5) return;
			final gl:Dynamic = window.context.webgl;
			final pixels = new Uint8Array(128 * 64 * 4);
			gl.readPixels(0, 0, 128, 64, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
			for (y in 0...64)
			{
				for (x in 0...128)
				{
					var expected = 0x142840;
					if (y >= 12 && y < 24)
					{
						if (x >= 11 && x < 25) expected = 0x215FA0;
						else if (x >= 53 && x < 67) expected = 0x117755;
						else if (x >= 91 && x < 105) expected = 0x6633CC;
					}
					if (x >= 57 && x < 60 && y >= 16 && y < 19) expected = 0xCC3366;
					final index = ((63 - y) * 128 + x) * 4;
					final actual = (pixels[index] << 16) | (pixels[index + 1] << 8) | pixels[index + 2];
					if (actual != expected) throw 'Unexpected cached pixel at $x,$y. Expected $expected and received $actual.';
				}
			}
			if (gl.getError() != gl.NO_ERROR) throw "A cached draw left a WebGL error.";
			Browser.document.body.dataset.renderEvent = "pass";
		});
		#else
		app.exec();
		#end
	}

	private static function paint(shape:Shape, color:Int):Void
	{
		shape.graphics.clear();
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, 14, 12);
		shape.graphics.endFill();
	}

	private static function checkMatrix(event:RenderEvent, x:Float, y:Float):Void
	{
		final matrix = event.objectMatrix;
		if (matrix.a != 1 || matrix.b != 0 || matrix.c != 0 || matrix.d != 1 || matrix.tx != x || matrix.ty != y)
			throw 'Unexpected cache callback matrix $matrix at $x,$y.';
	}
}
