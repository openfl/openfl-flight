package harness.scenarios;

import openfl.ui.Keyboard;
import openfl.ui.KeyLocation;
import openfl.ui.MouseCursor;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;

class UiDefaultsScenario
{
	public static function run():Dynamic
	{
		var originalMode = Multitouch.inputMode;
		Multitouch.inputMode = MultitouchInputMode.NONE;
		var none = Std.string(Multitouch.inputMode);
		Multitouch.inputMode = MultitouchInputMode.GESTURE;
		var gesture = Std.string(Multitouch.inputMode);
		Multitouch.inputMode = originalMode;

		return {
			keyCodes: [Keyboard.A, Keyboard.Z, Keyboard.F1, Keyboard.F15, Keyboard.NUMPAD_0, Keyboard.ESCAPE],
			keyLocations: [KeyLocation.STANDARD, KeyLocation.LEFT, KeyLocation.RIGHT, KeyLocation.NUM_PAD],
			cursors: [Std.string(MouseCursor.AUTO), Std.string(MouseCursor.ARROW), Std.string(MouseCursor.BUTTON), Std.string(MouseCursor.HAND), Std.string(MouseCursor.IBEAM)],
			touch: {
				initialMode: Std.string(originalMode),
				none: none,
				gesture: gesture,
				maxTouchPoints: Multitouch.maxTouchPoints,
				supportedGestures: Multitouch.supportedGestures,
				supportsGestureEvents: Multitouch.supportsGestureEvents,
				supportsTouchEvents: Multitouch.supportsTouchEvents
			}
		};
	}
}
