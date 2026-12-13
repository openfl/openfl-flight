import haxe.Timer;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.events.Event;
import openfl.geom.Matrix3D;
import openfl.utils.AGALMiniAssembler;

private typedef TimingStats = {hits:Int, misses:Int, submissions:Int};

@:access(NativeStarlingStage3DStartupProbe)
class NativeStage3DPerformanceProbe
{
	private static inline var WARMUP = 30;
	private static inline var SAMPLES = 96;
	private static inline var PHASE = WARMUP + SAMPLES;

	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final scene = Sys.getEnv("OPENFL_STAGE3D_TIMING_SCENE");
		if (scene != "starling" && scene != "quads") throw "Select the starling or quads timing scene.";
		final starling = scene == "starling";
		final width = starling ? 64 : 256;
		final height = starling ? 48 : 160;
		final app = new Application();
		final window = app.createWindow({width: width, height: height, frameRate: 60,
			title: "Stage3D timing", storageRoot: Sys.args()[0], flightBackend: backend});
		final bitmap = new BitmapData(width, height, true, 0);
		final layer = window.stage.stage3Ds[0];
		var context:Context3D = null;
		var paint:Void->Void = null;
		var frame = 0;
		var inFrame = false;
		var finished = false;
		var frameStart = 0.0;
		var setupMs = 0.0;
		var firstMs = 0.0;
		final drawMs = new Array<Float>();
		final frameMs = new Array<Float>();
		final readMs = new Array<Float>();
		var coldStats:TimingStats = null;
		var warmStart:TimingStats = null;
		var warmEnd:TimingStats = null;
		var finalStats:TimingStats = null;
		NativeStarlingStage3DStartupProbe.requestContext(layer, ready -> {
			context = ready;
			final start = Timer.stamp();
			context.configureBackBuffer(width, height, 0, true);
			context.setRenderToBackBuffer();
			context.setStencilReferenceValue(127);
			context.setBlendFactors(ONE, ONE_MINUS_SOURCE_ALPHA);
			context.setDepthTest(false, ALWAYS);
			context.setCulling(NONE);
			paint = starling ? prepareStarling(context, width, height) : prepareQuads(context, width, height);
			setupMs = elapsed(start);
		});
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (paint == null || inFrame) return;
			if (frame == WARMUP) warmStart = stats(context);
			inFrame = true;
			frameStart = Timer.stamp();
			context.clear(16 / 255, 32 / 255, 48 / 255, 1, 1, 127);
			paint();
			if (frame >= PHASE)
			{
				final beforeRead = Timer.stamp();
				context.drawToBitmapData(bitmap);
				if (frame >= PHASE + WARMUP) readMs.push(elapsed(beforeRead));
			}
			context.present();
			if (frame == 0) firstMs = elapsed(frameStart);
			if (frame >= WARMUP && frame < PHASE) drawMs.push(elapsed(frameStart));
		});
		@:privateAccess window.__sharedWindow.render.subscribe(_ -> {
			if (!inFrame) return;
			inFrame = false;
			if (frame >= WARMUP && frame < PHASE) frameMs.push(elapsed(frameStart));
			if (frame == 0) coldStats = stats(context);
			if (frame == PHASE - 1) warmEnd = stats(context);
			if (++frame != PHASE * 2) return;
			finalStats = stats(context);
			final pixels = new haxe.io.BytesBuffer();
			for (y in 0...height)
				for (x in 0...width)
				{
					final color = bitmap.getPixel32(x, y);
					pixels.addByte((color >>> 16) & 0xff);
					pixels.addByte((color >>> 8) & 0xff);
					pixels.addByte(color & 0xff);
					pixels.addByte(color >>> 24);
				}
			if (bitmap.getPixel(15, 12) != (starling ? 0x283078 : 0xC86432)) throw "The timing frame did not draw the expected artwork.";
			Sys.println(haxe.Json.stringify({backend: backend, scene: scene, setupMs: setupMs, firstMs: firstMs,
				drawMs: drawMs, frameMs: frameMs, readMs: readMs, rgba: haxe.crypto.Sha256.make(pixels.getBytes()).toHex(),
				coldStats: coldStats, warmStats: difference(warmStart, warmEnd), readStats: difference(warmEnd, finalStats)}));
			finished = true;
			window.close();
		});
		if (app.exec() != 0 || !finished) throw "The Stage3D timing probe did not finish.";
	}

	private static function prepareStarling(context:Context3D, width:Int, height:Int):Void->Void
	{
		final indices = context.createIndexBuffer(6);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2, 1, 3, 2]), 0, 6);
		final projection = new Matrix3D(Vector.ofArray([2. / width, 0., 0., 0., 0., -2. / height, 0., 0., 0., 0., 1., 0., -1., 1., 0., 1.]));
		final meshTexture = NativeStarlingStage3DStartupProbe.texture(context, 0xFF4080C0);
		final filterTexture = NativeStarlingStage3DStartupProbe.texture(context, 0xFFE0A020);
		final mesh = NativeStarlingStage3DStartupProbe.prepareEffect(context, projection, indices, meshTexture, true);
		final filter = NativeStarlingStage3DStartupProbe.prepareEffect(context, projection, indices, filterTexture, false);
		return () -> {
			mesh.draw();
			filter.draw();
		};
	}

	private static function prepareQuads(context:Context3D, width:Int, height:Int):Void->Void
	{
		final vertices = new Array<Float>();
		final indices = new Array<UInt>();
		for (row in 0...20)
			for (column in 0...25)
			{
				final start = Std.int(vertices.length / 6);
				for (y in 0...2)
					for (x in 0...2)
					{
						vertices.push(2. * (3 + column * 10 + x * 8) / width - 1.);
						vertices.push(1. - 2. * (1 + row * 8 + y * 7) / height);
						vertices.push(0);
						vertices.push(1);
						vertices.push(x);
						vertices.push(y);
					}
				for (offset in [0, 1, 2, 1, 3, 2]) indices.push(start + offset);
			}
		final verticesBuffer = context.createVertexBuffer(2000, 6);
		verticesBuffer.uploadFromVector(Vector.ofArray(vertices), 0, 2000);
		final indicesBuffer = context.createIndexBuffer(3000);
		indicesBuffer.uploadFromVector(Vector.ofArray(indices), 0, 3000);
		final texture = NativeStarlingStage3DStartupProbe.texture(context, 0xFFC86432);
		final program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, va1", "tex oc, v0, fs0 <2d,nearest,mipnone>");
		return () -> {
			context.setProgram(program);
			context.setVertexBufferAt(0, verticesBuffer, 0, FLOAT_4);
			context.setVertexBufferAt(1, verticesBuffer, 4, FLOAT_2);
			context.setTextureAt(0, texture);
			context.drawTriangles(indicesBuffer, 0, 1000);
		};
	}

	private static inline function elapsed(start:Float):Float return (Timer.stamp() - start) * 1000;

	private static function stats(context:Context3D):TimingStats
	{
		return #if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview)
			(@:privateAccess context.__wgpu)?.commandStats();
		#else null; #end
	}

	private static function difference(start:TimingStats, end:TimingStats):TimingStats
	{
		return end == null ? null : {hits: end.hits - start.hits, misses: end.misses - start.misses, submissions: end.submissions - start.submissions};
	}
}
