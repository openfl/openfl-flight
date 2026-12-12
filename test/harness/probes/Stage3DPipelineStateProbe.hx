import openfl.Vector;
import openfl.display.Application;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.Context3DCompareMode;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.textures.TextureBase;
import openfl.errors.IllegalOperationError;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;
#if harness_capture
import lime.utils.UInt8Array;
#else
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

class Stage3DPipelineStateProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow({width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final layer = window.stage.stage3Ds[0];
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
			Sys.println("PASS Stage3D pipeline state");
			#end
			window.close();
		});
		layer.requestContext3D();
		#if sys
		app.exec();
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
	}

	static function expectInvalid(draw:Void->Void, label:String):Void
	{
		try draw() catch (error:IllegalOperationError) return;
		throw 'Drawing accepted an invalid $label.';
	}

	static function expectPixel(context:Context3D, texture:TextureBase, label:String, expected:Array<Int>, tolerance:Int = 0):Void
	{
		final gl = @:privateAccess context.gl;
		final pixels = new UInt8Array(4);
		#if harness_capture
		gl.readPixels(8, 8, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		#else
		final read = () -> Stage3DGL.readPixels(gl, 8, 8, 1, 1, pixels);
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
		final actual:Array<Int> = [pixels[0], pixels[1], pixels[2], pixels[3]];
		for (index in 0...4)
			if (Math.abs(actual[index] - expected[index]) > tolerance) throw '$label expected $expected, got $actual.';
	}
}
