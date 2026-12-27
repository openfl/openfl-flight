import hxtelemetry.HxTelemetry;
import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.profiler.Telemetry;

class NativeStageTelemetryProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final mode = Sys.args()[0];
		final app = new Application();
		app.meta.set("name", "Stage telemetry probe");
		if (mode == "overrides")
		{
			app.meta.set("hxtelemetry-allocations", "false");
			app.meta.set("hxtelemetry-host", "profiler.example");
		}
		final window = app.createWindow(cast {
			width: 128,
			height: 96,
			parameters: {},
			context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (!Telemetry.connected || HxTelemetry.calls.length != 1) throw "Stage did not initialize the telemetry backend.";
		final stage = window.stage;
		final shape = new Shape();
		shape.graphics.beginFill(0x2456A0);
		shape.graphics.drawRect(0, 0, 30, 20);
		shape.graphics.endFill();
		stage.addChild(shape);
		stage.invalidate();
		stage.addEventListener(Event.RENDER, _ -> HxTelemetry.calls.push("render event"));
		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			HxTelemetry.calls.push("enter frame");
			if (++frames != 2) return;
			final sequence = HxTelemetry.calls.slice(1).join(", ");
			if (sequence != "advance, enter frame, render event, unwind, start .render, end .render, rewind stack marker, advance, enter frame")
				throw 'Unexpected Stage telemetry sequence $sequence';
			Sys.println(HxTelemetry.calls[0]);
			Sys.println(sequence);
			NativeApplication.nativeApplication.exit(0);
		});
		if (app.exec() != 0 || frames != 2) throw "Stage telemetry probe did not complete.";
	}
}
