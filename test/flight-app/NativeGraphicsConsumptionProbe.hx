import openfl.display.Application;
import openfl.display.Graphics;
import openfl.display.GradientType;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.geom.Matrix;

@:access(openfl.display.Graphics)
class NativeGraphicsConsumptionProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final app = new Application();
		final window = app.createWindow(cast {title: "Graphics consumption", width: 96, height: 64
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
		final raster = new Shape();
		paintRaster(raster.graphics);
		raster.x = 44.25;
		raster.y = 5.5;
		stage.addChild(raster);
		final tinyRaster = new Shape();
		paintRaster(tinyRaster.graphics);
		tinyRaster.x = 44.25;
		tinyRaster.y = 25.5;
		tinyRaster.scaleX = 0.05;
		stage.addChild(tinyRaster);
		final detachedRaster = new Shape();
		paintRaster(detachedRaster.graphics);
		final reportsRaster = #if (harness_capture || openfl_flight_desktop_graphics_render_paths) true #else false #end;

		var phase = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (phase++)
			{
				case 0:
					check("initial", visible.graphics, true);
					check("initial raster", raster.graphics, true);
					check("initial subpixel raster", tinyRaster.graphics, true);
				case 1:
					check("presented", visible.graphics, false);
					check("detached", detached.graphics, true);
					check("presented raster", raster.graphics, !reportsRaster, !reportsRaster);
					check("consumed subpixel raster", tinyRaster.graphics, !reportsRaster, !reportsRaster);
					check("detached raster", detachedRaster.graphics, true);
					#if harness_capture
					if (visible.graphics.__width != 21 || visible.graphics.__height != 15)
						throw "Unexpected guarded Graphics cache dimensions.";
					#end
					visible.visible = false;
					visible.graphics.clear();
					paint(visible.graphics);
					raster.visible = false;
					raster.graphics.clear();
					paintRaster(raster.graphics);
				case 2:
					check("hidden", visible.graphics, true);
					check("hidden raster", raster.graphics, true);
					visible.visible = true;
					raster.visible = true;
				case 3:
					check("restored", visible.graphics, false);
					check("restored raster", raster.graphics, !reportsRaster, !reportsRaster);
					Sys.println("PASS native hardware Graphics consumption");
					if (reportsRaster) Sys.println("PASS native raster Graphics consumption");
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

	static function paintRaster(graphics:Graphics):Void
	{
		final matrix = new Matrix();
		matrix.createGradientBox(13.25, 10.5, 0, 2.25, 3.375);
		graphics.beginGradientFill(GradientType.LINEAR, [0x335577, 0xDD7722], [1, 1], [0, 255], matrix);
		graphics.drawRect(2.25, 3.375, 13.25, 10.5);
		graphics.endFill();
	}

	static function check(phase:String, graphics:Graphics, dirty:Bool, softwareDirty:Bool = true):Void
	{
		if (graphics.__dirty != dirty || graphics.__hardwareDirty != dirty || graphics.__softwareDirty != softwareDirty)
			throw 'Unexpected $phase Graphics state. Expected dirty and hardwareDirty $dirty, softwareDirty $softwareDirty.';
	}
}
