import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.GraphicsShader;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.geom.Rectangle;

class StageShaderQuadAtlasProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL shader quad atlas",
			width: 64,
			height: 40,
			context: {hardware: true, background: 0x111111}
			#if !harness_capture
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final atlas = new BitmapData(24, 8, true, 0xFFCC0000);
		atlas.fillRect(new Rectangle(8, 0, 8, 8), 0xFF00CC00);
		atlas.fillRect(new Rectangle(16, 0, 8, 8), 0xFF0000CC);
		atlas.fillRect(new Rectangle(16, 0, 2, 8), 0);
		atlas.fillRect(new Rectangle(20, 0, 2, 8), 0x800000CC);
		final shader = new QuadAtlasShader();
		shader.bitmap.input = atlas;
		shader.useCoverage.value = [true];
		shader.coverage.value = [1, 1, 1, 1, 0, 0, 0, 0, 0.5, 0.5, 0.5, 0.5];
		final shape = new Shape();
		shape.graphics.beginShaderFill(shader);
		shape.graphics.drawQuads(Vector.ofArray([8., 0., 8., 8., 16., 0., 8., 8.]), Vector.ofArray([0, -1, 1]),
			Vector.ofArray([8., 8., 24., 8., 32., 8.]));
		shape.graphics.endFill();
		window.stage.addChild(shape);
		final single = new QuadAtlasShader();
		single.bitmap.input = atlas;
		single.useCoverage.value = [true];
		single.coverage.value = [1, 1, 1, 1];
		final atSourceOrigin = new Shape();
		atSourceOrigin.x = 42;
		atSourceOrigin.y = 16;
		atSourceOrigin.graphics.beginShaderFill(single);
		atSourceOrigin.graphics.drawQuads(Vector.ofArray([8., 0., 8., 8.]));
		atSourceOrigin.graphics.endFill();
		window.stage.addChild(atSourceOrigin);

		final outlinedShader = new QuadAtlasShader();
		outlinedShader.bitmap.input = new BitmapData(2, 2, false, 0xFF663366);
		final outlined = new Shape();
		outlined.graphics.beginShaderFill(outlinedShader);
		outlined.graphics.lineStyle(2, 0xFFCC00);
		outlined.graphics.drawRect(8, 24, 12, 10);
		outlined.graphics.endFill();
		window.stage.addChild(outlined);

		var frames = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frames == 3) Sys.println("OPENFL_SHADER_QUAD_ATLAS_READY");
		});
		app.exec();
	}
}

private class QuadAtlasShader extends GraphicsShader
{
	@:glVertexHeader("
		attribute float coverage;
		uniform bool useCoverage;
		varying float atlasCoverage;
	", true)
	@:glVertexBody("atlasCoverage = useCoverage ? coverage : 1.0;", true)
	@:glFragmentHeader("varying float atlasCoverage;", true)
	@:glFragmentSource("#pragma header
		void main() {
			gl_FragColor = texture2D(bitmap, openfl_TextureCoordv).bgra * atlasCoverage;
		}
	", true)
	public function new()
	{
		super();
	}
}
