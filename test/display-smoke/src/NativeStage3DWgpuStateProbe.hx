import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DBlendFactor;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.Context3DCompareMode;
import openfl.display3D.Context3DStencilAction;
import openfl.display3D.Context3DTextureFormat;
import openfl.display3D.Context3DTriangleFace;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;

/**
	Stage3D state through the public Context3D: blend factors outside the alpha presets, a partial colour
	write mask, a stencil test written by a colour-masked draw, and rendering to a texture that a later
	draw samples. On Winit this runs the WGPU Stage3D lane, on SDL the GL one; both must agree.
**/
class NativeStage3DWgpuStateProbe
{
	private static inline var WIDTH = 64;
	private static inline var HEIGHT = 48;

	private static var context:Context3D;
	private static var solid:Program3D;
	private static var textured:Program3D;
	private static var full:VertexBuffer3D;
	private static var left:VertexBuffer3D;
	private static var quad:IndexBuffer3D;

	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {width: WIDTH, height: HEIGHT, title: "Stage3D state", storageRoot: Sys.args()[0], flightBackend: backend});
		final layer = window.stage.stage3Ds[0];
		layer.addEventListener(ErrorEvent.ERROR, (event:ErrorEvent) -> throw event.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			context = layer.context3D;
			prepare();
			checkBlend();
			checkColorMask();
			checkStencil();
			checkRenderToTexture();
			context.dispose(false);
			Sys.println('PASS $backend Stage3D blend factors, colour mask, stencil and render to texture');
			window.close();
		});
		layer.requestContext3D();
		app.exec();
	}

	private static function prepare():Void
	{
		context.configureBackBuffer(WIDTH, HEIGHT, 0, true);
		final assembler = new AGALMiniAssembler();
		solid = context.createProgram();
		solid.upload(assembler.assemble("vertex", "mov op, va0"), assembler.assemble("fragment", "mov oc, fc0"));
		textured = context.createProgram();
		textured.upload(assembler.assemble("vertex", "mov op, va0\nmov v0, va1"),
			assembler.assemble("fragment", "tex ft0, v0, fs0 <2d,clamp,nearest,mipnone>\nmov oc, ft0"));
		full = buffer(-1, 1);
		left = buffer(-1, 0);
		quad = context.createIndexBuffer(6);
		quad.uploadFromVector(Vector.ofArray([0, 1, 2, 0, 2, 3]), 0, 6);
		context.setCulling(Context3DTriangleFace.NONE);
	}

	/** A quad from x = `from` to `to` over the full height, with position (x, y, 0, 1) and uv. **/
	private static function buffer(from:Float, to:Float):VertexBuffer3D
	{
		final vertices = context.createVertexBuffer(4, 6);
		vertices.uploadFromVector(Vector.ofArray([
			from, -1., 0., 1., 0., 1.,
			to, -1., 0., 1., 1., 1.,
			to, 1., 0., 1., 1., 0.,
			from, 1., 0., 1., 0., 0.
		]), 0, 4);
		return vertices;
	}

	private static function draw(program:Program3D, vertices:VertexBuffer3D, color:Array<Float>):Void
	{
		context.setProgram(program);
		context.setVertexBufferAt(0, vertices, 0, FLOAT_4);
		context.setVertexBufferAt(1, program == textured ? vertices : null, 4, FLOAT_2);
		if (program == solid) context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray(color), 1);
		context.drawTriangles(quad);
	}

	private static function reset():Void
	{
		context.setBlendFactors(Context3DBlendFactor.ONE, Context3DBlendFactor.ZERO);
		context.setColorMask(true, true, true, true);
		context.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK, Context3DCompareMode.ALWAYS);
		context.setStencilReferenceValue(0);
		context.setDepthTest(false, Context3DCompareMode.ALWAYS);
		context.setTextureAt(0, null);
	}

	private static function checkBlend():Void
	{
		reset();
		context.clear(0.25, 0, 0, 1);
		// Additive: neither replace, premultiplied nor straight alpha.
		context.setBlendFactors(Context3DBlendFactor.ONE, Context3DBlendFactor.ONE);
		draw(solid, full, [0.5, 0.25, 0, 1]);
		expect("additive blend", 32, [191, 64, 0]);
		context.clear(0.5, 0.5, 0.5, 1);
		// Multiply: destination colour times source.
		context.setBlendFactors(Context3DBlendFactor.DESTINATION_COLOR, Context3DBlendFactor.ZERO);
		draw(solid, full, [1, 0.5, 0, 1]);
		expect("multiply blend", 32, [128, 64, 0]);
	}

	private static function checkColorMask():Void
	{
		reset();
		context.clear(0, 0, 0, 1);
		context.setColorMask(false, true, false, true);
		draw(solid, full, [1, 1, 1, 1]);
		expect("green-only colour mask", 32, [0, 255, 0]);
	}

	private static function checkStencil():Void
	{
		reset();
		context.clear(0, 0, 1, 1, 1, 0, Context3DClearMask.ALL);
		// Write 1 into the stencil of the left half without touching colour.
		context.setColorMask(false, false, false, false);
		context.setStencilReferenceValue(1);
		context.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK, Context3DCompareMode.ALWAYS, Context3DStencilAction.SET);
		draw(solid, left, [1, 1, 1, 1]);
		// Draw red where the stencil equals 1 only.
		context.setColorMask(true, true, true, true);
		context.setStencilActions(Context3DTriangleFace.FRONT_AND_BACK, Context3DCompareMode.EQUAL);
		draw(solid, full, [1, 0, 0, 1]);
		expect("stencil-passing half", 16, [255, 0, 0]);
		expect("stencil-failing half", 48, [0, 0, 255]);
		// A stencil clear resets the test.
		context.clear(0, 0, 0, 1, 1, 0, Context3DClearMask.STENCIL | Context3DClearMask.COLOR);
		draw(solid, full, [1, 0, 0, 1]);
		expect("cleared stencil", 16, [0, 0, 0]);
	}

	private static function checkRenderToTexture():Void
	{
		reset();
		final texture = context.createTexture(16, 16, Context3DTextureFormat.BGRA, true);
		context.setRenderToTexture(texture, false);
		context.clear(0, 1, 0, 1);
		draw(solid, left, [1, 0, 1, 1]);
		context.setRenderToBackBuffer();
		context.clear(0, 0, 0, 1);
		context.setTextureAt(0, texture);
		draw(textured, full, null);
		context.setTextureAt(0, null);
		// The texture's left half is magenta and its right half green; uv 0 is the texture's first row.
		expect("rendered texture, left", 16, [255, 0, 255]);
		expect("rendered texture, right", 48, [0, 255, 0]);
		texture.dispose();
	}

	private static function expect(name:String, x:Int, rgb:Array<Int>):Void
	{
		final bitmap = new BitmapData(WIDTH, HEIGHT, false, 0);
		context.drawToBitmapData(bitmap);
		final pixel = bitmap.getPixel32(x, HEIGHT >> 1);
		bitmap.dispose();
		final actual = [(pixel >> 16) & 0xff, (pixel >> 8) & 0xff, pixel & 0xff];
		for (channel in 0...3)
			if (Math.abs(actual[channel] - rgb[channel]) > 2) throw 'Unexpected $name pixel at $x: $actual, expected $rgb.';
	}
}
