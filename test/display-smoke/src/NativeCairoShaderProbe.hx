import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectShader;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.Matrix;

class NativeCairoShaderProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo shader", width: 96, height: 42, context: {hardware: false}, parameters: {},
			#if openfl_flight_native_host
			storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = 0x182A3C;
		final root = new Sprite();
		stage.addChild(root);

		final shader = new ReplacementShader();
		final direct = rectangle(5, 8, 0x315891);
		root.addChild(direct);
		final group = new Sprite();
		group.x = 27;
		group.y = 8;
		group.addChild(rectangle(0, 0, 0x285C92));
		root.addChild(group);
		final swap = new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		]);
		group.filters = [swap];
		final atlas = new BitmapData(8, 8, false, 0xFF4A8468);
		final map = new Tilemap(20, 18, new Tileset(atlas, [atlas.rect]), false);
		map.x = 50;
		map.y = 8;
		final tileGroup = new TileContainer(1, 1);
		final tile = new Tile(0, 2, 2);
		map.addTile(tileGroup);
		tileGroup.addTile(tile);
		root.addChild(map);

		final overlay = new Sprite();
		overlay.x = 73;
		overlay.y = 8;
		root.addChild(overlay);
		var submitted = 0;
		var drawn = 0;
		overlay.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(event.objectMatrix);
			renderer.cairo.setSourceRGB(0.75, 0.25, 0.125);
			renderer.cairo.rectangle(0, 0, 15, 12);
			renderer.cairo.fill();
			drawn = submitted;
		});
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (frame % 2 == 1 && drawn != submitted) throw 'The software Stage skipped Cairo callbacks during case $submitted.';
			switch (frame)
			{
				case 2: direct.shader = shader;
				case 4: group.filters = [new ShaderFilter(shader), swap];
				case 6:
					tileGroup.shader = shader;
					tile.shader = shader;
				case 8:
					group.shader = shader;
					direct.x += 2;
				case 9:
					drawn = -1;
					checkBitmap(root);
					if (drawn != submitted) throw "BitmapData.draw skipped the Cairo callback beside shader-bearing objects.";
					Sys.println("OPENFL_CAIRO_SHADER_READY");
				default: return;
			}
			if (frame < 9)
			{
				++submitted;
				stage.invalidate();
			}
		});
		app.exec();
	}

	private static function checkBitmap(root:Sprite):Void
	{
		final image = new BitmapData(96, 42, false, 0xFF182A3C);
		image.draw(root, new Matrix(1, 0, 0, 1, 2, 3));
		final pixels = [image.getPixel(10, 12), image.getPixel(31, 12), image.getPixel(56, 15), image.getPixel(76, 12), image.getPixel(8, 12)];
		image.dispose();
		final expected = [0x315891, 0x925C28, 0x4A8468, 0xBF4020, 0x182A3C];
		if (pixels.join(",") != expected.join(",")) throw 'Unexpected shader-bearing BitmapData.draw pixels $pixels.';
	}

	private static function rectangle(x:Float, y:Float, color:Int):Shape
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, 15, 12);
		shape.graphics.endFill();
		return shape;
	}
}

private class ReplacementShader extends DisplayObjectShader
{
	@:glFragmentSource("#pragma header
		void main() {
			gl_FragColor = vec4(1.0, 0.0, 1.0, 1.0);
		}")
	public function new()
	{
		super();
	}
}
