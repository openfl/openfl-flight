import openfl.display.Application;
import openfl.display.DisplayObject;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;

@:access(openfl.display.DisplayObject)
class NativeCairoRenderDirtyProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final app = new Application();
		final window = app.createWindow(cast {title: "Cairo render dirtiness", width: 64, height: 48, context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		final parent = new Sprite();
		final shape = rectangle();
		parent.addChild(shape);
		stage.addChild(parent);
		final sibling = rectangle();
		sibling.y = 22;
		stage.addChild(sibling);
		var frame = 0;
		var drewMovedShape = false;
		var drewSibling = false;
		var renders = 0;
		var drewCallbackEdit = false;
		stage.addEventListener(Event.RENDER, _ -> renders++);
		shape.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			switch (frame)
			{
				case 2:
					if (!parent.__renderDirty || shape.__renderDirty)
						throw "Cairo consumed the parent before drawing the moved child.";
					drewMovedShape = true;
				case 3:
					if (event.objectMatrix.tx != 9) throw "The sibling callback's edit did not reach the next Cairo draw.";
					drewCallbackEdit = true;
				default:
			}
		});
		sibling.addEventListener(RenderEvent.RENDER_CAIRO, _ -> {
			if (frame != 2) return;
			if (!drewMovedShape || parent.__renderDirty) throw "Cairo did not consume the previous sibling subtree.";
			drewSibling = true;
			#if !harness_capture
			shape.x = 9;
			stage.invalidate();
			#end
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (++frame)
			{
				case 2:
					shape.x = 4;
					if (!parent.__renderDirty || shape.__renderDirty) throw "Unexpected initial dirtiness for a moved shape.";
				case 3:
					if (!drewMovedShape || !drewSibling) throw "The Stage skipped Cairo callbacks.";
					#if harness_capture
					if (parent.__renderDirty) throw "Cairo left the drawn parent dirty.";
					Sys.println("PASS Cairo consumes display dirtiness in drawing order");
					window.close();
					#end
				case 4:
					if (!drewCallbackEdit || renders != 1 || parent.__renderDirty)
						throw "Cairo lost the pending edit or retained the consumed dirtiness.";
					Sys.println("PASS Cairo consumes display dirtiness in drawing order");
					window.close();
				default:
			}
		});
		app.exec();
	}

	private static function rectangle():Shape
	{
		final shape = new Shape();
		shape.graphics.beginFill(0x208060);
		shape.graphics.drawRect(2, 2, 12, 10);
		shape.graphics.endFill();
		return shape;
	}
}
