package harness.scenarios;

import openfl.display.SimpleButton;

class SimpleButtonReflectionScenario {
	public static function main():Void {
		var button = new SimpleButton();
		assertFields(button, true, true);

		button.enabled = false;
		assertFields(button, false, true);
		button.useHandCursor = false;
		assertFields(button, false, false);

		Reflect.setField(button, "enabled", true);
		assertFields(button, true, false);
		Reflect.setField(button, "useHandCursor", true);
		assertFields(button, true, true);
	}

	private static function assertFields(button:SimpleButton, enabled:Bool, useHandCursor:Bool):Void {
		if (button.enabled != enabled || Reflect.field(button, "enabled") != enabled)
			throw "Unexpected typed or reflected SimpleButton.enabled";
		if (button.useHandCursor != useHandCursor || Reflect.field(button, "useHandCursor") != useHandCursor)
			throw "Unexpected typed or reflected SimpleButton.useHandCursor";
	}
}
