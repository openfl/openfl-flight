package harness.scenarios;

import openfl.system.Capabilities;

class CapabilitiesDefaultsScenario
{
	public static function run():Dynamic
	{
		#if harness_capture
		SystemScenario.prepareCaptureDisplay();
		#end

		return {
			language: Capabilities.language,
			screenDPI: Capabilities.screenDPI,
			screenResolutionX: Capabilities.screenResolutionX,
			screenResolutionY: Capabilities.screenResolutionY,
			pixelAspectRatio: Capabilities.pixelAspectRatio
		};
	}
}
