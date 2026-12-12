import openfl.display.Application;
import openfl.display.Graphics;
import openfl.display.Shape;
import openfl.events.Event;

@:access(openfl.display.Graphics)
class NativeGraphicsConsumptionProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final app = new Application();
		final window = app.createWindow({title: "Graphics consumption", width: 96, height: 64
			#if !harness_capture , flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"), storageRoot: Sys.args()[0] #end});
		final stage = window.stage;
		final visible = new Shape();
		paint(visible.graphics);
		visible.x = 8.25;
		visible.y = 5.5;
		visible.scaleX = 1.5;
		visible.scaleY = 1.25;
		stage.addChild(visible);
		final detached = new Shape();
		paint(detached.graphics);

		var phase = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (phase++)
			{
				case 0:
					check("initial", visible.graphics, true);
				case 1:
					check("presented", visible.graphics, false);
					check("detached", detached.graphics, true);
					#if harness_capture
					if (visible.graphics.__width != 21 || visible.graphics.__height != 15)
						throw "Unexpected guarded Graphics cache dimensions.";
					#end
					visible.visible = false;
					visible.graphics.clear();
					paint(visible.graphics);
				case 2:
					check("hidden", visible.graphics, true);
					visible.visible = true;
				case 3:
					check("restored", visible.graphics, false);
					Sys.println("PASS native hardware Graphics consumption");
					window.close();
			}
		});
		app.exec();
	}

	static function paint(graphics:Graphics):Void
	{
		graphics.beginFill(0x335577);
		graphics.drawRect(2.25, 3.375, 13.25, 10.5);
		graphics.endFill();
	}

	static function check(phase:String, graphics:Graphics, dirty:Bool):Void
	{
		if (graphics.__dirty != dirty || graphics.__hardwareDirty != dirty || !graphics.__softwareDirty)
			throw 'Unexpected $phase Graphics state. Expected dirty and hardwareDirty $dirty, softwareDirty true.';
	}
}
