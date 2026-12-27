import openfl.display.Application;
import openfl.display.OpenGLRenderer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.StageQuality;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;

class NativeRenderEventProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL native render event",
			width: 96,
			height: 64,
			parameters: {},
			context: {hardware: true}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: "sdl"
			#end
		});
		final stage = window.stage;
		stage.color = 0x14283C;
		stage.quality = StageQuality.LOW;
		final group = new Sprite();
		group.x = 10;
		group.y = 7;
		group.transform.colorTransform = new ColorTransform(1, 1, 1, 1, 9);
		stage.addChild(group);

		final target = new Sprite();
		target.x = 6;
		target.y = 5;
		target.scaleX = 2;
		target.transform.colorTransform = new ColorTransform(1, 1, 1, 1, 4);
		group.addChild(target);
		target.addChild(rect(9, 6, 12, 12, 0x10C040));
		final foreground = rect(46, 26, 30, 16, 0xE0B020);
		stage.addChild(foreground);

		var frame = 0;
		var calls = 0;
		final listener = (event:RenderEvent) -> {
			if (event.type != RenderEvent.RENDER_OPENGL || event.target != target || event.currentTarget != target
				|| !(event.renderer is OpenGLRenderer) || event.allowSmoothing)
				throw "Unexpected SDL render event metadata.";
			final matrix = event.objectMatrix;
			if (matrix.a != 2 || matrix.b != 0 || matrix.c != 0 || matrix.d != 1 || matrix.tx != 16 || matrix.ty != 12
				|| event.objectColorTransform.redOffset != 13)
				throw 'Unexpected render transform $matrix or color transform ${event.objectColorTransform}.';
			final gl = cast(event.renderer, OpenGLRenderer).gl;
			gl.enable(gl.SCISSOR_TEST);
			gl.scissor(24, 64 - 20 - 18, 34, 18);
			gl.clearColor(192.0 / 255, 32.0 / 255, 96.0 / 255, 1.0);
			gl.clear(gl.COLOR_BUFFER_BIT);
			#if harness_capture
			gl.disable(gl.SCISSOR_TEST);
			#end
			calls++;
		};
		target.addEventListener(RenderEvent.RENDER_OPENGL, listener);
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (++frame)
			{
				case 2:
					if (calls != 1) throw 'Expected the first render callback, got $calls.';
					group.visible = false;
				case 3:
					if (calls != 1) throw "A hidden ancestor still rendered its child.";
					group.visible = true;
					target.removeEventListener(RenderEvent.RENDER_OPENGL, listener);
				case 4:
					if (calls != 1) throw "The removed listener still rendered.";
					target.addEventListener(RenderEvent.RENDER_OPENGL, listener);
					foreground.y++;
				case 5:
					if (calls != 2) throw "The reattached listener did not render.";
					Sys.println("OPENFL_RENDER_EVENT_READY");
				default:
			}
		});
		app.exec();
	}

	private static function rect(x:Float, y:Float, width:Float, height:Float, color:UInt):Shape
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, width, height);
		shape.graphics.endFill();
		return shape;
	}
}
