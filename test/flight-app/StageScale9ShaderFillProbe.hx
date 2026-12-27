import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.GraphicsShader;
import openfl.display.Shape;
import openfl.display3D.Context3DTextureFilter;
import openfl.display3D.Context3DWrapMode;
import openfl.events.Event;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

#if js
import js.Browser;
#end

class StageScale9ShaderFillProbe
{
	static function main():Void
	{
		#if harness_capture
		final source = harness.CaptureProvenance.requireReference();
		#if js trace(source); #else Sys.println(source); #end
		#end
		#if js
		final canvas = Browser.location.search.indexOf("canvas") >= 0;
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "Stage scale9 shader fills",
			width: 96,
			height: 140,
			#if js element: Browser.document.body, #end
			context: {
				background: 0x000000,
				hardware: #if js !canvas #elseif harness_capture Sys.args().contains("gl") #else false #end
				#if js , type: cast(canvas ? "canvas" : "webgl") #end
			}
			#if (!harness_capture && !js) , flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"), storageRoot: Sys.args()[0] #end
		});
		#if js
		if ((window.context.type : String) != (canvas ? "canvas" : "webgl")) throw "Unexpected browser render context.";
		#else
		Sys.println("CONTEXT " + (window.context.type : String));
		#end
		final stage = window.stage;
		stage.color = 0;
		stage.addChild(drawShaderFill(8, Context3DWrapMode.REPEAT));
		stage.addChild(drawShaderFill(40, Context3DWrapMode.CLAMP));
		stage.addChild(drawShaderFill(72, Context3DWrapMode.REPEAT, true));
		stage.addChild(drawShaderFill(104, null));

		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frames != 3) return;
			#if js
			Browser.document.body.dataset.shaderFill = "ready";
			#else
			Scale9PaintCheck.requireComplete(stage);
			Sys.println("OPENFL_SHADER_FILL_READY");
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
	}

	private static function drawShaderFill(y:Float, wrap:Context3DWrapMode, copy:Bool = false):Shape
	{
		final source = new Shape();
		final graphics = source.graphics;
		graphics.beginFill(0x182030);
		graphics.drawRect(0, 0, 32, 20);
		graphics.endFill();
		if (wrap == null)
		{
			graphics.beginShaderFill(new SolidProbeShader());
		}
		else
		{
			final bitmap = new BitmapData(16, 12, false, 0xFFEC301C);
			bitmap.fillRect(new Rectangle(4, 0, 4, 8), 0xFF40CC68);
			bitmap.fillRect(new Rectangle(8, 0, 8, 8), 0xFF2340EC);
			bitmap.fillRect(new Rectangle(0, 8, 16, 4), 0xFFF0C038);
			final shader = new PaletteProbeShader();
			shader.bitmap.input = bitmap;
			shader.bitmap.wrap = wrap;
			shader.bitmap.filter = Context3DTextureFilter.NEAREST;
			shader.overlay.input = new BitmapData(2, 2, false, 0xFF002100);
			graphics.beginShaderFill(shader, new Matrix(1.5, 0, 0, 2, 7, 2));
		}
		if (copy)
			graphics.drawTriangles(Vector.ofArray([4.0, 4, 28, 4, 4, 16, 28, 16]),
				Vector.ofArray([0, 1, 2, 2, 1, 3]), Vector.ofArray([0.0, 0, 2, 0, 0, 1.5, 2, 1.5]));
		else
			graphics.drawRect(4, 4, 24, 12);
		graphics.endFill();

		final shape = if (copy) new Shape() else source;
		if (copy)
		{
			shape.graphics.copyFrom(graphics);
			graphics.clear();
		}
		shape.x = 12;
		shape.y = y;
		shape.scaleX = 2;
		shape.scaleY = 1.5;
		shape.scale9Grid = new Rectangle(8, 6, 16, 8);
		shape.cacheAsBitmap = copy;
		return shape;
	}
}

private class PaletteProbeShader extends GraphicsShader
{
	@:glFragmentSource("#pragma header
		uniform sampler2D overlay;
		void main() {
			vec4 color = texture2D(bitmap, openfl_TextureCoordv).bgra;
			gl_FragColor = vec4(color.rgb + texture2D(overlay, vec2(0.5)).rgb, color.a);
		}")
	public function new()
	{
		super();
	}
}

private class SolidProbeShader extends GraphicsShader
{
	@:glFragmentSource("precision mediump float;
		void main() {
			gl_FragColor = vec4(0.75, 0.0, 0.5, 1.0);
		}")
	public function new()
	{
		super();
	}
}
