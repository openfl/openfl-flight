import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DProgramType;
import openfl.display3D.Context3DVertexBufferFormat;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;
#if (openfl_flight_stage3d_wgpu_stock && hl)
import openfl.display3D._internal.Stage3DWgpuStock as Stock;
#end

/**
	Stage3D WGPU cost: N indexed draws per frame with per-draw constants, on whichever lane the
	build selects (overlay, or `-D openfl_flight_stage3d_wgpu_stock`). Prints the mean Stage3D CPU
	time (clear, draws, present) and the mean frame interval for each N, after warm-up frames.
	Usage: app <storage> [draws,...] [frames] [static|varying] [sync]
**/
class NativeStage3DWgpuBenchProbe
{
	private static inline var SIZE = 256;
	private static inline var WARMUP = 10;

	static function main():Void
	{
		final args = Sys.args();
		final counts = (args.length > 1 ? args[1] : "1,100,1000").split(",").map(Std.parseInt);
		final frames = args.length > 2 ? Std.parseInt(args[2]) : 120;
		// "static" keeps every draw's constants equal, so a lane that caches per-draw resources reuses them.
		final varying = args.length <= 3 || args[3] != "static";
		// "sync" reads one pixel back after each present, so the Stage3D time includes the GPU finishing the frame's draws.
		final sync = args.length > 4 && args[4] == "sync";
		final syncPixel = new BitmapData(1, 1, true, 0);
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		#if (openfl_flight_stage3d_wgpu_stock && hl && openfl_flight_stage3d_wgpu_stock_timing)
		// The bare cost of one HashLink call into a Flight C function that returns at once (freeing NULL).
		final calls = 1000000;
		final start = haxe.Timer.stamp();
		for (_ in 0...calls) flight.nativeapi.NativeFree.freeWgpuBuffer(null);
		Sys.println('extern_call_ns ${round3((haxe.Timer.stamp() - start) * 1e9 / calls)}');
		#end
		final window = app.createWindow(cast {width: SIZE, height: SIZE, title: "Stage3D WGPU bench", storageRoot: args[0], flightBackend: backend});
		final layer = window.stage.stage3Ds[0];
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = layer.context3D;
			context.configureBackBuffer(SIZE, SIZE, 0, true);
			final assembler = new AGALMiniAssembler();
			final program = context.createProgram();
			program.upload(assembler.assemble("vertex", "add op, va0, vc0"), assembler.assemble("fragment", "mov oc, fc0"));
			final vertices = context.createVertexBuffer(4, 2);
			vertices.uploadFromVector(Vector.ofArray([-0.02, -0.02, 0.02, -0.02, 0.02, 0.02, -0.02, 0.02]), 0, 4);
			final indices = context.createIndexBuffer(6);
			indices.uploadFromVector(Vector.ofArray([0, 1, 2, 0, 2, 3]), 0, 6);
			var round = 0;
			var frame = 0;
			var stage3D = 0.0;
			var intervals = 0.0;
			var last = 0.0;
			final offset = new Vector<Float>(4);
			final color = new Vector<Float>(4);
			final results = [];
			window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
				if (round >= counts.length) return;
				final draws = counts[round];
				final start = haxe.Timer.stamp();
				if (frame > WARMUP) intervals += start - last;
				last = start;
				context.clear(0, 0, 0, 1);
				context.setProgram(program);
				context.setVertexBufferAt(0, vertices, 0, Context3DVertexBufferFormat.FLOAT_2);
				for (index in 0...draws)
				{
					final index = varying ? index : 0;
					offset[0] = (index % 40) / 20 - 0.975;
					offset[1] = Std.int(index / 40) % 40 / 20 - 0.975;
					color[0] = (index & 7) / 7;
					color[1] = ((index >> 3) & 7) / 7;
					color[2] = 1;
					color[3] = 1;
					context.setProgramConstantsFromVector(Context3DProgramType.VERTEX, 0, offset, 1);
					context.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 0, color, 1);
					context.drawTriangles(indices);
				}
				context.present();
				if (sync) context.drawToBitmapData(syncPixel);
				if (frame >= WARMUP) stage3D += haxe.Timer.stamp() - start;
				frame++;
				if (frame == WARMUP + frames)
				{
					// Settle the GPU so the round's work is complete before the next starts.
					final settle = new BitmapData(1, 1, true, 0);
					context.drawToBitmapData(settle);
					settle.dispose();
					final line = '${varying ? "" : "static "}${sync ? "sync " : ""}draws $draws stage3d_ms ${round3(stage3D * 1000 / frames)} frame_ms ${round3(intervals * 1000 / (frames - 1))}'
						+ counters(frames);
					Sys.println(line);
					results.push(line);
					round++;
					frame = 0;
					stage3D = intervals = 0;
					#if (openfl_flight_stage3d_wgpu_stock && hl)
					openfl.display3D._internal.Stage3DWgpuStock.draws = 0;
					openfl.display3D._internal.Stage3DWgpuStock.customDraws = 0;
					openfl.display3D._internal.Stage3DWgpuStock.passes = 0;
					openfl.display3D._internal.Stage3DWgpuStock.pipelines = 0;
					#end
					if (round == counts.length)
					{
						Sys.println('PASS Stage3D WGPU bench ${#if (openfl_flight_stage3d_wgpu_stock && hl) "stock" #else "overlay" #end} $backend');
						window.close();
					}
				}
			});
		});
		layer.requestContext3D();
		app.exec();
	}

	private static function counters(frames:Int):String
	{
		#if (openfl_flight_stage3d_wgpu_stock && hl)
		final total = frames + WARMUP;
		var line = ' stage3d_draws/frame ${round3(Stock.draws / total)} passes/frame ${round3(Stock.passes / total)}'
			+ ' custom_draws/frame ${round3(Stock.customDraws / total)} pipelines ${Stock.pipelines}';
		#if openfl_flight_stage3d_wgpu_stock_timing
		for (index in 0...Stock.stages.length)
		{
			line += ' ${Stock.STAGE_NAMES[index]}_ms ${round3(Stock.stages[index] * 1000 / total)}';
			Stock.stages[index] = 0;
		}
		#end
		return line;
		#else
		return "";
		#end
	}

	private static function round3(value:Float):Float return Math.round(value * 1000) / 1000;
}
