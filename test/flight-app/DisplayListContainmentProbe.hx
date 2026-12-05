import openfl.display.Application;
import openfl.display.Sprite;
import openfl.errors.ArgumentError;
import openfl.events.Event;
import openfl.geom.Point;

class DisplayListContainmentProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final attributes:Dynamic = {width: 200, height: 100, title: "Display list containment"};
		#if js
		final canvas = js.Browser.document.createCanvasElement();
		js.Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		#elseif !harness_capture
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		final stage = window.stage;
		var ran = false;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ran) return;
			ran = true;
			final source = new Sprite();
			final moving = new Sprite();
			final destination = new Sprite();
			moving.x = 15;
			destination.x = 22;
			stage.addChild(source);
			stage.addChild(destination);
			source.addChild(moving);
			expectCycle(() -> moving.addChild(moving));
			moving.addChild(destination);
			try
			{
				destination.addChildAt(moving, -1);
				throw "Expected the index check to reject the call.";
			}
			catch (error:Dynamic)
			{
				if (error != "Invalid index position -1") throw error;
			}
			#if !harness_capture
			expectCycle(() -> destination.addChild(moving));
			#end
			stage.addChild(destination);
			final events:Array<String> = [];
			moving.addEventListener(Event.REMOVED, event -> {
				if (event.target != moving) return;
				events.push("removed");
				moving.addChild(destination);
			});
			moving.addEventListener(Event.ADDED, event -> {
				if (event.target == moving) events.push("added");
			});
			#if harness_capture
			// Observe the legal mutations performed by the removal listener in 9.5.2.
			source.removeChild(moving);
			#else
			expectCycle(() -> destination.addChild(moving));
			#end
			if (events.join(",") != "removed" || source.numChildren != 0 || moving.parent != null || moving.stage != null
				|| destination.parent != moving || destination.stage != null)
				throw "A removal listener left inconsistent display-list state.";
			stage.addChild(moving);
			final point = destination.localToGlobal(new Point());
			if (events.join(",") != "removed,added" || destination.stage != stage || point.x != 37 || point.y != 0)
				throw "The moved subtree could not be attached again.";
			trace("PASS display list containment");
			#if js
			js.Browser.document.body.dataset.displayListContainment = "pass";
			#else
			haxe.Timer.delay(window.close, 0);
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
	}

	private static function expectCycle(action:Void->Void):Void
	{
		try action() catch (error:ArgumentError)
		{
			if (error.errorID == 2024) return;
			throw error;
		}
		throw "Expected ArgumentError #2024.";
	}
}
