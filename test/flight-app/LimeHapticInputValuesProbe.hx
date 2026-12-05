import lime.ui.GamepadAxis;
import lime.ui.GamepadButton;
import lime.ui.Haptic;
import lime.ui.JoystickHatPosition;
import openfl.display.Application;
import openfl.events.Event;

class LimeHapticInputValuesProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final values = checkControllerValues();
		#if js
		final patterns = checkBrowserHaptics();
		js.Browser.document.body.dataset.limeHapticInputValues = haxe.Json.stringify({values: values, patterns: patterns});
		#else
		final app = new Application();
		final attributes:Dynamic = {title: "Lime haptics and input values", width: 160, height: 100};
		#if !harness_capture
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		var ran = false;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ran) return;
			ran = true;
			Haptic.vibrate(0, 25);
			Haptic.vibrate(7, 16);
			Haptic.vibrate(0, 0);
			Sys.println(haxe.Json.stringify(values));
			haxe.Timer.delay(window.close, 0);
		});
		app.exec();
		#end
	}

	private static function checkControllerValues():Array<String>
	{
		final axes:Array<GamepadAxis> = [LEFT_X, LEFT_Y, RIGHT_X, RIGHT_Y, TRIGGER_LEFT, TRIGGER_RIGHT, -1];
		final buttons:Array<GamepadButton> = [A, B, X, Y, BACK, GUIDE, START, LEFT_STICK, RIGHT_STICK, LEFT_SHOULDER, RIGHT_SHOULDER,
			DPAD_UP, DPAD_DOWN, DPAD_LEFT, DPAD_RIGHT, 99];
		final axisValues = [for (axis in axes) '${(axis : Int)}=${axis.toString()}'].join(",");
		final buttonValues = [for (button in buttons) '${(button : Int)}=${button.toString()}'].join(",");
		var hat = JoystickHatPosition.UP_LEFT;
		if (!hat.up || !hat.left || hat.center || hat.down || hat.right) throw "Incorrect diagonal hat flags.";
		hat.left = false;
		hat.right = true;
		if (hat != JoystickHatPosition.UP_RIGHT) throw "Incorrect mutable hat flags.";
		hat.center = true;
		if (!hat.center || hat.up || hat.right) throw "The center flag did not clear the directions.";
		final hats = [JoystickHatPosition.CENTER, JoystickHatPosition.UP, JoystickHatPosition.RIGHT, JoystickHatPosition.DOWN,
			JoystickHatPosition.LEFT, JoystickHatPosition.UP_LEFT, JoystickHatPosition.UP_RIGHT, JoystickHatPosition.DOWN_LEFT,
			JoystickHatPosition.DOWN_RIGHT];
		final hatValues = [for (position in hats) (position : Int)].join(",");
		if (axisValues != "0=LEFT_X,1=LEFT_Y,2=RIGHT_X,3=RIGHT_Y,4=TRIGGER_LEFT,5=TRIGGER_RIGHT,-1=UNKNOWN (-1)"
			|| buttonValues != "0=A,1=B,2=X,3=Y,4=BACK,5=GUIDE,6=START,7=LEFT_STICK,8=RIGHT_STICK,9=LEFT_SHOULDER,10=RIGHT_SHOULDER,11=DPAD_UP,12=DPAD_DOWN,13=DPAD_LEFT,14=DPAD_RIGHT,99=UNKNOWN (99)"
			|| hatValues != "0,1,2,4,8,9,3,12,6") throw "Incorrect controller input values.";
		return [axisValues, buttonValues, hatValues];
	}

	#if js
	private static function checkBrowserHaptics():Array<Array<Int>>
	{
		final patterns:Array<Array<Int>> = [];
		final navigator = js.Browser.navigator;
		function observe(pattern:Array<Int>):Bool
		{
			patterns.push(pattern);
			if (pattern[0] == 25) throw "Unavailable vibration device.";
			return false;
		}
		js.Syntax.code("Object.defineProperty({0}, 'vibrate', {configurable: true, value: {1}})", navigator, observe);
		Haptic.vibrate(0, 25);
		Haptic.vibrate(7, 16);
		Haptic.vibrate(40, 95);
		Haptic.vibrate(0, 0);
		js.Syntax.code("Object.defineProperty({0}, 'vibrate', {configurable: true, value: undefined})", navigator);
		Haptic.vibrate(0, 10);
		js.Syntax.code("delete {0}.vibrate", navigator);
		if (haxe.Json.stringify(patterns) != "[[25],[0,4,4,4,4,4],[0,20,20,20,20,20],[0]]") throw 'Unexpected haptic patterns $patterns.';
		return patterns;
	}
	#end
}
