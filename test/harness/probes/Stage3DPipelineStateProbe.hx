import openfl.Vector;
import openfl.display.Application;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.Context3DCompareMode;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D.textures.TextureBase;
import openfl.errors.ArgumentError;
import openfl.errors.Error;
import openfl.errors.IllegalOperationError;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;
#if harness_capture
import lime.utils.UInt8Array;
#else
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

class Stage3DPipelineStateProbe
{
	#if sys
	private static final captured = new haxe.io.BytesBuffer();
	#end

	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		#if (!harness_capture && sys)
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") ?? "sdl";
		#end
		final window = app.createWindow(cast {width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: backend #end});
		final layer = window.stage.stage3Ds[0];
		var finished = false;
		layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			try exercise(layer.context3D) catch (error:Dynamic)
			{
				trace(error);
				throw error;
			}
			#if js
			js.Browser.document.body.dataset.stage3dPipeline = "pass";
			#else
			final pixels = captured.getBytes();
			#if !harness_capture
			sys.io.File.saveBytes(haxe.io.Path.join([Sys.args()[0], "pipeline.rgba"]), pixels);
			#end
			Sys.println("pipeline " + haxe.crypto.Sha256.make(pixels).toHex());
			Sys.println("PASS Stage3D pipeline state");
			#end
			finished = true;
			window.close();
		});
		layer.requestContext3D();
		#if sys
		if (app.exec() != 0 || !finished) throw "Stage3D pipeline state did not finish.";
		#end
	}

	static function exercise(context:Context3D):Void
	{
		context.configureBackBuffer(32, 32, 0, true);
		final program = new AGALMiniAssembler().assemble2(context, 1, "add op, va0, vc0", "mov oc, fc0");
		final vertices = context.createVertexBuffer(3, 4);
		vertices.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 3., -1., 0., 1., -1., 3., 0., 1.]), 0, 3);
		final front = context.createIndexBuffer(3);
		front.uploadFromVector(Vector.ofArray([0, 2, 1]), 0, 3);
		final back = context.createIndexBuffer(3);
		back.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		context.setProgram(program);
		context.setVertexBufferAt(0, vertices);

		function paint(buffer:IndexBuffer3D, red:Float, green:Float, blue:Float, alpha:Float = 1, z:Float = 0):Void
		{
			context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([red, green, blue, alpha]));
			context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0., 0., z, 0.]));
			context.drawTriangles(buffer);
		}

		final texture = context.createRectangleTexture(32, 32, BGRA, true);
		for (target in [null, texture])
		{
			if (target == null) context.setRenderToBackBuffer();
			else context.setRenderToTexture(target, true);
			final name = target == null ? "back buffer" : "texture";
			function expect(label:String, red:Int, green:Int, blue:Int, alpha:Int = 255, tolerance:Int = 0):Void
			{
				expectPixel(context, target, name + " " + label, [red, green, blue, alpha], tolerance);
			}

			context.setDepthTest(false, ALWAYS);
			context.setStencilActions(FRONT_AND_BACK, ALWAYS);
			context.setStencilReferenceValue(0);
			context.setCulling(NONE);
			context.clear(0, 0, 1);
			context.setBlendFactors(ZERO, ONE);
			context.setBlendFactors(SOURCE_ALPHA, ONE_MINUS_SOURCE_ALPHA);
			paint(front, 1, 0, 0, 0.5);
			expect("source alpha factors", 128, 0, 128, 191, 1);
			context.setBlendFactors(ONE, ZERO);
			paint(front, 0, 1, 0);
			expect("blend state changed", 0, 255, 0);

			context.clear();
			context.setCulling(FRONT);
			paint(front, 1, 0, 0);
			expect("front culled", 0, 0, 0);
			paint(back, 0, 1, 0);
			expect("back drawn", 0, 255, 0);
			context.setCulling(BACK);
			paint(back, 1, 0, 0);
			expect("back culled", 0, 255, 0);
			paint(front, 0, 0, 1);
			expect("front drawn", 0, 0, 255);
			context.setCulling(FRONT_AND_BACK);
			paint(front, 1, 0, 0);
			paint(back, 1, 0, 0);
			expect("both culled", 0, 0, 255);
			context.setCulling(NONE);

			final modes:Array<Context3DCompareMode> = [ALWAYS, EQUAL, GREATER, GREATER_EQUAL, LESS, LESS_EQUAL, NEVER, NOT_EQUAL];
			final passMasks = [7, 2, 4, 6, 1, 3, 0, 5];
			final depths = [-0.5, 0., 0.5];
			for (index in 0...modes.length)
			{
				context.clear(0, 0, 0, 1, 0.5);
				context.setDepthTest(false, modes[index]);
				for (depth in 0...depths.length)
				{
					paint(front, 1, 0, 0, 1, depths[depth]);
					expect('depth mode ${modes[index]} with Z ${depths[depth]}', passMasks[index] & (1 << depth) != 0 ? 255 : 0, 0, 0);
					context.clear(0, 0, 0, 1, 0.5, 0, Context3DClearMask.COLOR);
				}
			}
			context.clear();
			context.setDepthTest(true, LESS);
			paint(front, 0, 1, 0, 1, -0.5);
			paint(front, 1, 0, 0, 1, 0.5);
			expect("first depth write preserved", 0, 255, 0);
			context.setDepthTest(false, LESS);
			paint(front, 0, 0, 1, 1, -0.75);
			paint(front, 1, 0, 0, 1, -0.6);
			expect("second depth write disabled", 255, 0, 0);

			context.clear();
			context.setDepthTest(false, ALWAYS);
			context.setStencilReferenceValue(0xA5, 0xFF, 0x0F);
			context.setStencilActions(FRONT, ALWAYS, SET);
			paint(back, 1, 0, 0);
			context.setStencilReferenceValue(0x35, 0x0F, 0);
			context.setStencilActions(FRONT_AND_BACK, EQUAL, KEEP);
			paint(front, 0, 1, 0);
			expect("back left stencil untouched", 255, 0, 0);
			context.setStencilReferenceValue(0xA5, 0xFF, 0x0F);
			context.setStencilActions(FRONT, ALWAYS, SET);
			paint(front, 1, 0, 0);
			context.setStencilReferenceValue(0x35, 0x0F, 0);
			context.setStencilActions(FRONT_AND_BACK, EQUAL, KEEP);
			paint(back, 0, 1, 0);
			expect("front wrote low stencil bits", 0, 255, 0);
			context.setStencilReferenceValue(0x35, 0xF0, 0);
			paint(back, 0, 0, 1);
			expect("masked high stencil bits reject draw", 0, 255, 0);

			context.setStencilReferenceValue(0xC0, 0xF0, 0xF0);
			context.setStencilActions(BACK, NEVER, KEEP, KEEP, SET);
			paint(back, 0, 0, 1);
			expect("stencil-fail action did not write color", 0, 255, 0);
			context.setStencilReferenceValue(0xC5);
			context.setStencilActions(FRONT_AND_BACK, EQUAL, KEEP);
			paint(front, 0, 0, 1);
			expect("back stencil-fail action wrote high bits", 0, 0, 255);

			context.setDepthTest(false, NEVER);
			context.setStencilReferenceValue(0x25);
			context.setStencilActions(BACK, ALWAYS, KEEP, SET);
			paint(back, 1, 0, 0);
			expect("depth-fail action did not write color", 0, 0, 255);
			context.setDepthTest(false, ALWAYS);
			context.setStencilActions(FRONT_AND_BACK, EQUAL, KEEP);
			paint(front, 1, 0, 0);
			expect("back depth-fail action wrote stencil", 255, 0, 0);
		}

		context.setRenderToTexture(texture, false);
		context.setDepthTest(true, NEVER);
		context.setStencilActions(FRONT_AND_BACK, NEVER);
		paint(front, 0, 1, 0);
		expectPixel(context, texture, "disabled texture depth and stencil", [0, 255, 0, 255]);
		context.setRenderToBackBuffer();
		paint(front, 0, 1, 0);
		expectPixel(context, null, "back-buffer depth and stencil restored", [255, 0, 0, 255]);

		context.setDepthTest(false, ALWAYS);
		context.setStencilActions(FRONT_AND_BACK, ALWAYS);
		context.setBlendFactors(cast 88, ZERO);
		context.clear();
		expectInvalid(() -> paint(front, 1, 1, 1), "blend factor");
		context.setBlendFactors(ONE, ZERO);
		context.setCulling(cast 88);
		context.clear();
		expectInvalid(() -> paint(front, 1, 1, 1), "triangle face");
		context.setCulling(FRONT_AND_BACK);
		paint(front, 1, 1, 1);
		context.setCulling(NONE);
		context.setDepthTest(false, cast 88);
		context.clear();
		expectInvalid(() -> paint(front, 1, 1, 1), "depth compare mode");
		context.setDepthTest(false, ALWAYS);
		paint(front, 1, 1, 1);
		expectPixel(context, null, "draw recovered after invalid state", [255, 255, 255, 255]);
		texture.dispose();
		#if !harness_capture
		exerciseTargets(context, program, vertices, front);
		#end
	}

	#if !harness_capture
	static function exerciseTargets(context:Context3D, program:Program3D, vertices:VertexBuffer3D, front:IndexBuffer3D):Void
	{
		context.setRenderToBackBuffer();
		context.setProgram(program);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0., 0., 0., 0.]));
		context.setDepthTest(false, EQUAL);
		context.setStencilActions(FRONT_AND_BACK, EQUAL);
		context.setStencilReferenceValue(0x41);
		context.clear(1, 0, 0, 1, 0.25, 0x41);
		context.clear(0, 0, 0, 0, 0.5, 0x99, Context3DClearMask.DEPTH);
		expectPixel(context, null, "depth-only clear preserves color", [255, 0, 0, 255]);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0., 1., 0., 1.]));
		context.drawTriangles(front);
		expectPixel(context, null, "depth-only clear preserves stencil", [0, 255, 0, 255]);
		context.clear(0, 0, 0, 0, 0.75, 0x51, Context3DClearMask.STENCIL);
		expectPixel(context, null, "stencil-only clear preserves color", [0, 255, 0, 255]);
		context.setStencilReferenceValue(0x51);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0., 0., 1., 1.]));
		context.drawTriangles(front);
		expectPixel(context, null, "stencil-only clear preserves depth", [0, 0, 255, 255]);
		context.setDepthTest(false, ALWAYS);
		context.setStencilActions(FRONT_AND_BACK, ALWAYS);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1., 1., 0., 0.]));
		context.setColorMask(true, false, true, false);
		final clip = new Rectangle(-3, 3, 7, 4);
		context.setScissorRectangle(clip);
		clip.setTo(0, 0, 32, 32);
		context.clear(0, 0.5, 1, 1);
		context.drawTriangles(front);
		expectPixel(context, null, "scissor and mask inside", [255, 128, 0, 255], 0, 0, 3);
		expectPixel(context, null, "negative scissor clips both edges", [255, 128, 0, 255], 0, 3, 6);
		expectPixel(context, null, "clipped right edge", [0, 128, 255, 255], 0, 4, 5);
		expectPixel(context, null, "clipped top edge", [0, 128, 255, 255], 0, 0, 2);
		context.setScissorRectangle(new Rectangle(50, 50, 4, 4));
		context.drawTriangles(front);
		expectPixel(context, null, "fully clipped draw", [0, 128, 255, 255]);
		context.setScissorRectangle(null);
		context.setColorMask(true, true, true, true);
		context.configureBackBuffer(32, 32, 4, true);
		context.clear();
		vertices.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 1., -1., 0., 1., -1., 1., 0., 1.]), 0, 3);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1., 1., 1., 1.]));
		context.drawTriangles(front);
		expectPixel(context, null, "multisample triangle interior", [255, 255, 255, 255], 0, 7, 8);
		expectPixel(context, null, "multisample triangle exterior", [0, 0, 0, 255], 0, 8, 7);
		final edge = readPixel(context, null, 8, 8, 0);
		if (edge[0] <= 0 || edge[0] >= 255 || edge[0] != edge[1] || edge[0] != edge[2] || edge[3] != 255)
			throw 'Expected partial coverage from a multisampled edge, got $edge.';
		#if sys
		Sys.println('multisample edge $edge');
		#end

		context.configureBackBuffer(32, 32, 0, false);
		context.clear(1, 0, 1, 1);
		final cube = context.createCubeTexture(8, BGRA, true);
		for (side in 0...6)
		{
			final color = side + 1;
			context.setRenderToTexture(cube, side % 2 == 0, 4, side);
			context.clear(color & 1, (color >> 1) & 1, (color >> 2) & 1, 1);
		}
		context.setRenderToTexture(cube, false, 4, 5);
		var rejected = false;
		try context.setRenderToTexture(cube, false, 0, 6) catch (_:ArgumentError) rejected = true;
		if (!rejected) throw "The cube accepted a seventh render face.";
		context.clear(0, 1, 1, 1);
		expectPixel(context, null, "cube switches preserve back buffer", [255, 0, 255, 255]);

		context.setRenderToTexture(null);
		final sample = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, vc0", "tex oc, v0, fs0 <cube,nearest,mipnone>");
		vertices.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 3., -1., 0., 1., -1., 3., 0., 1.]), 0, 3);
		context.setProgram(sample);
		context.setTextureAt(0, cube);
		final directions = [[1., 0., 0., 1.], [-1., 0., 0., 1.], [0., 1., 0., 1.], [0., -1., 0., 1.], [0., 0., 1., 1.], [0., 0., -1., 1.]];
		for (side in 0...6)
		{
			context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray(directions[side]));
			context.drawTriangles(front);
			final color = side + 1;
			expectPixel(context, null, 'sample from rendered cube face $side',
				[(color & 1) * 255, ((color >> 1) & 1) * 255, ((color >> 2) & 1) * 255, 255]);
		}

		context.setRenderToTexture(cube);
		cube.dispose();
		rejected = false;
		try context.clear() catch (_:Error) rejected = true;
		if (!rejected) throw "A disposed cube face was still a draw target.";
		context.setRenderToBackBuffer();
		sample.dispose();
		program.dispose();
		vertices.dispose();
		front.dispose();
	}
	#end

	static function expectInvalid(draw:Void->Void, label:String):Void
	{
		try draw() catch (error:IllegalOperationError) return;
		throw 'Drawing accepted an invalid $label.';
	}

	static function expectPixel(context:Context3D, texture:TextureBase, label:String, expected:Array<Int>, tolerance:Int = 0, x:Int = 8, y:Int = 8):Void
	{
		final actual = readPixel(context, texture, x, y, 0);
		for (index in 0...4)
			if (Math.abs(actual[index] - expected[index]) > tolerance) throw '$label expected $expected, got $actual.';
		#if sys
		if (tolerance == 0) for (value in actual) captured.addByte(value);
		#end
	}

	static function readPixel(context:Context3D, texture:TextureBase, x:Int, y:Int, side:Int):Array<Int>
	{
		#if (openfl_flight_desktop_stage3d_wgpu_state && openfl_flight_stage3d_wgpu_preview)
		final wgpu = @:privateAccess context.__wgpu;
		if (wgpu != null)
		{
			final pixel = texture == null ? wgpu.readRegion(x, y, 1, 1)
				: (@:privateAccess texture.__wgpuTexture).renderLayer(side, @:privateAccess context.__renderTextureDepthStencil).readPixels(x, y, 1, 1
					#if openfl_flight_desktop_stage3d_wgpu_batch , @:privateAccess wgpu.batch #end);
			return [for (index in 0...4) pixel.get(index)];
		}
		#end
		final gl = @:privateAccess context.gl;
		final pixels = new UInt8Array(4);
		#if harness_capture
		gl.readPixels(x, y, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		#else
		final read = () -> Stage3DGL.readPixels(gl, x, y, 1, 1, pixels);
		if (texture == null)
		{
			(@:privateAccess context.__stageBuffers).readBack(read);
		}
		else
		{
			final framebuffer = gl.getParameter(gl.FRAMEBUFFER_BINDING);
			gl.bindFramebuffer(gl.FRAMEBUFFER, @:privateAccess texture.__framebuffer);
			read();
			gl.bindFramebuffer(gl.FRAMEBUFFER, framebuffer);
		}
		#end
		return [pixels[0], pixels[1], pixels[2], pixels[3]];
	}
}
