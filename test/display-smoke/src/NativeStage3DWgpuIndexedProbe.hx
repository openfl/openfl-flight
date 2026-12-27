import haxe.io.Bytes;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D._internal.Stage3DWgpuProgram;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;

class NativeStage3DWgpuIndexedProbe
{
	private static inline var WIDTH = 64;
	private static inline var HEIGHT = 48;
	private static final vertices:Array<Float> = [
		0, 0.75, 0, 1, 0.5, 0, 0, 1,
		-0.375, -0.5, 0, 1, 0, 1, 0, 1,
		0.375, -0.5, 0, 1, 1, 1, 0, 1
	];
	private static final indices = [2, 0, 1];
	private static final offsets:Array<Float> = [-0.5, 0.5];

	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {width: WIDTH, height: HEIGHT, title: "Stage3D indexed draws",
			storageRoot: Sys.args()[0], flightBackend: backend});
		#if !(openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
		if (backend == "winit")
		{
			#if openfl_flight_desktop_stage3d_wgpu
			final frame = new openfl.display._internal.FlightDesktopFrame(@:privateAccess window.__desktopHost);
			try
			{
				for (textured in [false, true]) report(textured, renderWgpu(@:privateAccess frame.state, textured));
			}
			catch (error:haxe.Exception)
			{
				frame.close();
				throw error;
			}
			frame.close();
			Sys.println("PASS Winit indexed AGAL draws with distinct constants in one submission");
			window.close();
			#else
			throw "The packaged SDK must include WGPU indexed draws.";
			#end
			return;
		}
		#end
		final layer = window.stage.stage3Ds[0];
		layer.addEventListener(ErrorEvent.ERROR, (event:ErrorEvent) -> throw event.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			for (textured in [false, true]) report(textured, renderContext(layer.context3D, textured));
			layer.context3D.dispose(false);
			Sys.println('PASS $backend public indexed AGAL draws');
			window.close();
		});
		layer.requestContext3D();
		app.exec();
	}

	private static function program(textured:Bool)
	{
		final assembler = new AGALMiniAssembler();
		return {
			vertex: assembler.assemble("vertex", "add op, va2, vc1\nmov v0, va0"),
			fragment: assembler.assemble("fragment", textured ? "tex ft0, v0, fs0 <2d,clamp,nearest,mipnone>\nmul oc, ft0, fc0" : "mov oc, fc0")
		};
	}

	private static function color(index:Int, textured:Bool):Array<Float>
	{
		if (textured) return index == 0 ? [1., 0.5, 0.25, 1.] : [0.25, 1., 0.5, 1.];
		return index == 0 ? [1., 0., 0., 1.] : [0., 1., 0., 1.];
	}

	private static function renderContext(context:Context3D, textured:Bool):Bytes
	{
		context.configureBackBuffer(WIDTH, HEIGHT, 0, false);
		final shaders = program(textured);
		final linked = context.createProgram();
		linked.upload(shaders.vertex, shaders.fragment);
		context.setProgram(linked);
		final vb = context.createVertexBuffer(3, 8);
		vb.uploadFromVector(Vector.ofArray(vertices), 0, 3);
		context.setVertexBufferAt(2, vb, 0, FLOAT_4);
		context.setVertexBufferAt(0, vb, 4, FLOAT_4);
		final ib = context.createIndexBuffer(3);
		ib.uploadFromVector(Vector.ofArray(indices), 0, 3);
		if (textured)
		{
			final image = new BitmapData(2, 2, false, 0xFFC87850);
			final texture = context.createTexture(2, 2, BGRA, false);
			texture.uploadFromBitmapData(image);
			image.dispose();
			context.setTextureAt(0, texture);
		}
		context.clear(0, 0, 0, 1);
		for (index in 0...offsets.length)
		{
			context.setProgramConstantsFromVector(VERTEX, 1, Vector.ofArray([offsets[index], 0., 0., 0.]), 1);
			context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray(color(index, textured)), 1);
			context.drawTriangles(ib);
		}
		final bitmap = new BitmapData(WIDTH, HEIGHT, false, 0);
		context.drawToBitmapData(bitmap);
		final pixels = Bytes.alloc(WIDTH * HEIGHT * 4);
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
			{
				final argb = bitmap.getPixel32(x, y);
				final dst = (y * WIDTH + x) * 4;
				pixels.set(dst, argb >> 16);
				pixels.set(dst + 1, argb >> 8);
				pixels.set(dst + 2, argb);
				pixels.set(dst + 3, argb >>> 24);
			}
		bitmap.dispose();
		ib.dispose();
		vb.dispose();
		linked.dispose();
		return pixels;
	}

	#if openfl_flight_desktop_stage3d_wgpu
	private static function renderWgpu(state:flight.WgpuRenderState, textured:Bool):Bytes
	{
		final shaders = program(textured);
		final translated = Stage3DWgpuProgram.fromAGAL(shaders.vertex, shaders.fragment);
		final pixels = [for (value in [1, 2, 3, 4]) for (channel in [200, 120, 80, 255]) channel];
		return Stage3DWgpuProgram.drawIndexed(state, translated, {
			width: WIDTH, height: HEIGHT, attributes: [2, 0], vertices: vertices, indices: indices,
			images: textured ? [{width: 2, height: 2, pixels: pixels}] : [],
			draws: [for (index in 0...offsets.length) {
				vertex: {vcPositionScale: [1., 1., 1., 1.], vc1: [offsets[index], 0., 0., 0.]},
				fragment: {fc0: color(index, textured)}
			}]
		});
	}
	#end

	private static function report(textured:Bool, pixels:Bytes):Void
	{
		final expected = textured ? ["c83c14ff", "327828ff"] : ["ff0000ff", "00ff00ff"];
		for (index in 0...offsets.length)
		{
			final offset = (24 * WIDTH + (index == 0 ? 16 : 48)) * 4;
			final actual = pixels.sub(offset, 4).toHex();
			if (actual != expected[index]) throw 'Unexpected indexed draw $index: $actual, expected ${expected[index]}.';
		}
		if (pixels.sub((24 * WIDTH + 32) * 4, 4).toHex() != "000000ff") throw "The viewport gap was not preserved.";
		#if sys
		final mode = textured ? "textured" : "solid";
		sys.io.File.saveBytes(Sys.args()[0] + "/" + mode + ".rgba", pixels);
		Sys.println('$mode ${haxe.crypto.Sha256.make(pixels).toHex()}');
		#end
	}
}
