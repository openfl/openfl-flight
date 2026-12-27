/*
 * Starling 2.8, da49e0d9a31d6820c3e60479efd8a0b46029ac61.
 * Source paths are relative to starling/src/starling in the archive pinned by
 * test/harness/starling-2.8-source.json.
 * core/Starling.as:266-293, 317-335 and 499-505 set startup defaults, request the context,
 * and configure the viewport. utils/RenderUtil.as:213-279 supplies the ordered profile retries.
 * rendering/Painter.as:217-244 forwards configureBackBuffer, 720-756 prepares draw state,
 * clears and presents, 758-778 sets culling and depth, and 782-800 selects the back
 * buffer and stencil reference.
 * utils/RenderUtil.as:39-47 supplies the clear arguments and 109-133 the sampler state.
 * rendering/MeshEffect.as:32-35, 69-93 and 109-125 give the tinted mesh shaders and inputs.
 * rendering/FilterEffect.as:32-42, 66-77, 91-114 and 123-127 give the filter shaders and inputs.
 * utils/RenderUtil.as:158-193 supplies the exact BGRA, premultiplied-alpha tex instruction.
 * rendering/Program.as:63-88 assembles AGAL 1, uploads both programs and binds the result.
 * rendering/Effect.as:100-103 and 227-261 supply position, transposed MVP, draw and unbind order.
 * rendering/VertexDataFormat.as:166-174 and 178-207 derive attribute offsets from the format.
 * rendering/VertexData.as:162 and 908-929 supply little-endian upload and vertex stride.
 * rendering/IndexData.as:404-415 and 438-458 supply the quad indices and ByteArray upload.
 * display/BlendMode.as:106-107 and 136-138 select the normal premultiplied-alpha blend.
 *
 * Simplified BSD License
 * ======================
 *
 * Copyright 2011-2021 Gamua GmbH. All rights reserved.
 *
 * Redistribution and use in source and binary forms, with or without modification,
 * are permitted provided that the following conditions are met:
 *
 *    1. Redistributions of source code must retain the above copyright notice, this list of
 *       conditions and the following disclaimer.
 *
 *    2. Redistributions in binary form must reproduce the above copyright notice, this list
 *       of conditions and the following disclaimer in the documentation and/or other materials
 *       provided with the distribution.
 *
 * THIS SOFTWARE IS PROVIDED BY GAMUA "AS IS" AND ANY EXPRESS OR IMPLIED
 * WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND
 * FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL GAMUA OR
 * CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
 * CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
 * SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
 * ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
 * NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
 * ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 *
 * The views and conclusions contained in the software and documentation are those of the
 * authors and should not be interpreted as representing official policies, either expressed
 * or implied, of Gamua.
 */
import haxe.Timer;
import haxe.io.Bytes;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.Stage3D;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DProfile;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.textures.Texture;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.geom.Matrix3D;
import openfl.utils.AGALMiniAssembler;
import openfl.utils.ByteArray;

class NativeStarlingStage3DStartupProbe
{
	private static inline var WIDTH = 64;
	private static inline var HEIGHT = 48;
	private static inline var MESH_VERTEX = "m44 op, va0, vc0 \nmov v0, va1      \nmul v1, va2, vc4 \n";
	private static inline var MESH_FRAGMENT = "tex ft0, v0, fs0 <2d, rgba>\nmul oc, ft0, v1  \n";
	private static inline var FILTER_VERTEX = "m44 op, va0, vc0 \nmov v0, va1";
	private static inline var FILTER_FRAGMENT = "tex oc, v0, fs0 <2d, rgba>\n";

	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {width: WIDTH, height: HEIGHT, title: "Starling 2.8 Stage3D startup",
			storageRoot: Sys.args()[0], flightBackend: backend});
		final capture = @:privateAccess window.__desktopHost.captureOperations();
		capture?.enable();
		var backBuffer:Bytes = null;
		var captured = false;
		@:privateAccess window.__sharedWindow.render.subscribe(_ -> {
			if (backBuffer == null || captured) return;
			final pixels = Bytes.alloc(WIDTH * HEIGHT * 4);
			if (capture != null)
			{
				if (!capture.read(0, 0, WIDTH, HEIGHT, pixels)) throw "The presented Winit frame could not be read.";
			}
			else
			{
				final gl = window.context.gl;
				final inverted = Bytes.alloc(pixels.length);
				gl.readPixels(0, 0, WIDTH, HEIGHT, gl.RGBA, gl.UNSIGNED_BYTE, inverted, 0);
				for (y in 0...HEIGHT) pixels.blit(y * WIDTH * 4, inverted, (HEIGHT - y - 1) * WIDTH * 4, WIDTH * 4);
			}
			if (pixels.compare(backBuffer) != 0)
			{
				sys.io.File.saveBytes(haxe.io.Path.join([Sys.args()[0], "back-buffer.rgba"]), backBuffer);
				sys.io.File.saveBytes(haxe.io.Path.join([Sys.args()[0], "presented.rgba"]), pixels);
				throw "The presented frame differs from the Starling back buffer.";
			}
			sys.io.File.saveBytes(haxe.io.Path.join([Sys.args()[0], "startup.rgba"]), pixels);
			Sys.println("startup " + haxe.crypto.Sha256.make(pixels).toHex());
			captured = true;
			window.close();
		});
		requestContext(window.stage.stage3Ds[0], context -> {
			final profile:String = context.profile;
			Sys.println('profile $profile');
			backBuffer = render(context);
		});
		if (app.exec() != 0 || !captured) throw "The Starling startup probe did not render a frame.";
		Sys.println('PASS Starling 2.8 Stage3D startup on $backend');
	}

	private static function requestContext(layer:Stage3D, ready:Context3D->Void):Void
	{
		final profiles = ["enhanced", "standardExtended", "standard", "standardConstrained", "baselineExtended", "baseline", "baselineConstrained"];
		var onCreated:Event->Void = null;
		var onError:ErrorEvent->Void = null;
		function next():Void
		{
			final name = profiles.shift();
			// OpenFL's native enum omits the AIR enhanced entry. Pass its reserved value.
			final profile:Context3DProfile = name == "enhanced" ? cast 6 : name;
			try layer.requestContext3D(AUTO, profile) catch (error:Dynamic)
			{
				if (profiles.length > 0) Timer.delay(next, 1);
				else throw error;
			}
		}
		onCreated = event -> {
			final context = layer.context3D;
			if (profiles.length > 0 && context.driverInfo.indexOf("Software") != -1)
			{
				event.stopImmediatePropagation();
				Timer.delay(next, 1);
				return;
			}
			layer.removeEventListener(Event.CONTEXT3D_CREATE, onCreated);
			layer.removeEventListener(ErrorEvent.ERROR, onError);
			ready(context);
		};
		onError = error -> {
			if (profiles.length == 0) throw error.text;
			error.stopImmediatePropagation();
			Timer.delay(next, 1);
		};
		layer.addEventListener(Event.CONTEXT3D_CREATE, onCreated, false, 100);
		layer.addEventListener(ErrorEvent.ERROR, onError, false, 100);
		next();
	}

	private static function render(context:Context3D):Bytes
	{
		if (context.profile == BASELINE_CONSTRAINED) context.configureBackBuffer(32, 32, 0, true);
		context.configureBackBuffer(WIDTH, HEIGHT, 0, true, false, false);
		context.setRenderToBackBuffer();
		context.setStencilReferenceValue(127);
		context.clear(16 / 255, 32 / 255, 48 / 255, 1, 1, 127);
		context.setBlendFactors(ONE, ONE_MINUS_SOURCE_ALPHA);
		context.setDepthTest(false, ALWAYS);
		context.setCulling(NONE);

		final indices = new ByteArray();
		indices.endian = LITTLE_ENDIAN;
		for (index in [0, 1, 2, 1, 3, 2]) indices.writeShort(index);
		final indexBuffer = context.createIndexBuffer(6);
		indexBuffer.uploadFromByteArray(indices, 0, 0, 6);

		final projection = new Matrix3D(Vector.ofArray([
			2.0 / WIDTH, 0., 0., 0.,
			0., -2.0 / HEIGHT, 0., 0.,
			0., 0., 1., 0.,
			-1., 1., 0., 1.
		]));
		final meshTexture = texture(context, 0xFF4080C0);
		final filterTexture = texture(context, 0xFFE0A020);
		drawEffect(context, projection, indexBuffer, meshTexture, true);
		drawEffect(context, projection, indexBuffer, filterTexture, false);

		final frame = new BitmapData(WIDTH, HEIGHT, true, 0);
		context.drawToBitmapData(frame);
		context.present();

		final pixels = Bytes.alloc(WIDTH * HEIGHT * 4);
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
			{
				final color = frame.getPixel32(x, y);
				final offset = (y * WIDTH + x) * 4;
				pixels.set(offset, color >>> 16);
				pixels.set(offset + 1, color >>> 8);
				pixels.set(offset + 2, color);
				pixels.set(offset + 3, color >>> 24);
			}
		assertPixel(pixels, 3, 8, "102030ff");
		assertPixel(pixels, 16, 16, "283078ff");
		assertPixel(pixels, 34, 16, "e0a020ff");
		assertPixel(pixels, 56, 38, "e0a020ff");
		assertPixel(pixels, 57, 38, "102030ff");
		frame.dispose();
		meshTexture.dispose();
		filterTexture.dispose();
		indexBuffer.dispose();
		return pixels;
	}

	private static function texture(context:Context3D, color:UInt):Texture
	{
		final bitmap = new BitmapData(4, 4, false, color);
		final result = context.createTexture(4, 4, BGRA, false);
		result.uploadFromBitmapData(bitmap);
		bitmap.dispose();
		return result;
	}

	private static function drawEffect(context:Context3D, projection:Matrix3D, index:IndexBuffer3D, texture:Texture, mesh:Bool):Void
	{
		final effect = prepareEffect(context, projection, index, texture, mesh);
		effect.draw();
		effect.close();
	}

	private static function prepareEffect(context:Context3D, projection:Matrix3D, index:IndexBuffer3D, texture:Texture, mesh:Bool)
			:{draw:Void->Void, close:Void->Void}
	{
		final left = mesh ? 7 : 30;
		final right = mesh ? 36 : 57;
		final vertices = new ByteArray();
		vertices.endian = LITTLE_ENDIAN;
		for (y in [8, 40])
			for (x in [left, right])
			{
				vertices.writeFloat(x);
				vertices.writeFloat(y);
				vertices.writeFloat(x == left ? 0 : 1);
				vertices.writeFloat(y == 8 ? 0 : 1);
				if (mesh) vertices.writeUnsignedInt(0xFFFF80FF);
			}
		final buffer = context.createVertexBuffer(4, mesh ? 5 : 4);
		buffer.uploadFromByteArray(vertices, 0, 0, 4);
		final assembler = new AGALMiniAssembler();
		final program = context.createProgram();
		program.upload(assembler.assemble("vertex", mesh ? MESH_VERTEX : FILTER_VERTEX, 1),
			assembler.assemble("fragment", mesh ? MESH_FRAGMENT : FILTER_FRAGMENT, 1));

		final tint = Vector.ofArray([0.5, 0.5, 0.5, 0.5]);
		return {draw: () -> {
			context.setProgram(program);
			context.setVertexBufferAt(0, buffer, 0, FLOAT_2);
			context.setProgramConstantsFromMatrix(VERTEX, 0, projection, true);
			context.setSamplerStateAt(0, CLAMP, LINEAR, MIPNONE);
			context.setTextureAt(0, texture);
			context.setVertexBufferAt(1, buffer, 2, FLOAT_2);
			if (mesh)
			{
				context.setProgramConstantsFromVector(VERTEX, 4, tint);
				context.setVertexBufferAt(2, buffer, 4, BYTES_4);
			}
			context.drawTriangles(index, 0, 2);
			if (mesh) context.setVertexBufferAt(2, null);
			context.setTextureAt(0, null);
			context.setVertexBufferAt(1, null);
			context.setVertexBufferAt(0, null);
		}, close: () ->
		{
			buffer.dispose();
			program.dispose();
		}};
	}

	private static function assertPixel(pixels:Bytes, x:Int, y:Int, expected:String):Void
	{
		final actual = pixels.sub((y * WIDTH + x) * 4, 4).toHex();
		if (actual != expected) throw 'Unexpected Starling pixel at $x,$y: $actual, expected $expected.';
	}
}
