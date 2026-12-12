import js.Browser;
import lime.system.System;

@:access(lime.system.System)
class LimeEmbedProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final element = Browser.document.createDivElement();
		element.id = "lime-embed-probe";
		Browser.document.body.appendChild(element);
		var captured:Dynamic = null;
		System.embed("before-registration", element);
		System.__registerEntryPoint("embed-probe", config -> captured = config);
		System.embed("unknown-project", element);
		System.embed("embed-probe", "missing-element");
		if (captured != null) throw "The callback ran without a matching project and element.";

		final config:Dynamic = {background: "#abc123", parameters: {label: "probe"}};
		#if flight_esm
		System.embed("embed-probe", "lime-embed-probe", 320, 240, config);
		#else
		js.Syntax.code("window.lime.embed('embed-probe', 'lime-embed-probe', 320, 240, {0})", config);
		#end
		if (captured != config || captured.element != element || captured.width != 320 || captured.height != 240
			|| captured.background != 0xABC123 || captured.parameters.label != "probe")
			throw "Unexpected Lime embed configuration.";

		captured = null;
		System.embed("embed-probe", null, null, null, {background: "0xFF9911"});
		if (captured == null || captured.element.tagName != "DIV" || captured.element.parentNode != null || captured.width != 0
			|| captured.height != 0 || captured.background != 0xFF9911)
			throw "Unexpected Lime embed defaults.";
		Browser.document.body.dataset.flightApp = "pass";
	}
}
