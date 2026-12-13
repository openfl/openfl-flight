import js.Browser;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.GraphicsShader;
import openfl.display.Shape;
import openfl.display3D.Context3DWrapMode;
import openfl.events.Event;
import openfl.geom.Rectangle;

class StageShaderTriangleProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({
			title: "Shader fill triangles",
			width: 128,
			height: 96,
			element: Browser.document.body,
			context: {hardware: true, type: cast "webgl", background: 0x182030}
		});
		final texture = new BitmapData(4, 4, false, 0xFF00CC00);
		texture.fillRect(new Rectangle(0, 0, 2, 4), 0xFFCC0000);
		final shader = new TriangleShader();
		shader.bitmap.input = texture;
		shader.bitmap.wrap = Context3DWrapMode.REPEAT;
		shader.coverage.value = [1.0, 1.0, 1.0, 1.0, 0.5];

		final shape = new Shape();
		final graphics = shape.graphics;
		graphics.beginShaderFill(shader);
		// Skip vertex zero and use a perspective weight on the right edge.
		graphics.drawTriangles(Vector.ofArray([0.0, 0.0, 8, 8, 56, 8, 8, 48, 56, 48]), Vector.ofArray([1, 2, 3, 2, 4, 3]),
			Vector.ofArray([0.0, 0.0, 1, 0.25, 0.25, 1, 1.25, 0.25, 2, 0.25, 0.75, 1, 1.25, 0.75, 2]));
		graphics.endFill();

		shader.coverage.value = [1.0, 1.0, 1.0];
		graphics.beginShaderFill(shader);
		graphics.drawTriangles(Vector.ofArray([72.0, 8.0, 112, 8, 72, 48]), null,
			Vector.ofArray([1.25, 0.25, 1.25, 0.5, 1.25, 0.75]));
		graphics.endFill();

		shape.x = 4;
		shape.y = 10;
		window.stage.addChild(shape);
		var frames = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frames == 3) Browser.document.body.dataset.shaderTriangles = "ready";
		});
	}
}

private class TriangleShader extends GraphicsShader
{
	@:glVertexHeader("attribute float coverage; varying float vertexCoverage;", true)
	@:glVertexBody("vertexCoverage = coverage;", true)
	@:glFragmentHeader("varying float vertexCoverage;", true)
	@:glFragmentSource("#pragma header
		void main() { gl_FragColor = texture2D(bitmap, openfl_TextureCoordv) * vertexCoverage; }", true)
	public function new()
	{
		super();
	}
}
