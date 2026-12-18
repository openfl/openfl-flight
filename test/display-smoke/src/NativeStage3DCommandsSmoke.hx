import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.FlightDesktopHost;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D._internal.AGALConverter;
import openfl.display3D._internal.AGALProgramBindings;
import openfl.display3D._internal.Stage3DBuffers;
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.GLProgram;
import openfl.display3D._internal.Stage3DGL.NativeArrayBufferView;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
import openfl.geom.Matrix3D;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;
import openfl.utils.ByteArray;
import openfl.Vector;

@:access(openfl.display._internal.FlightDesktopHost)
class NativeStage3DCommandsSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length != 1) throw "Supply an absolute SDL service storage directory.";
		final host = new FlightDesktopHost("OpenFL native Stage3D commands", 32, 32, true, args[0], "openfl-stage3d-commands");
		final root = flight.Scene2D.createSprite();
		try
		{
			final gl = host.renderContext.gl;
			final version:String = gl.getParameter(gl.VERSION);
			final viewport:Array<Int> = gl.getParameter(gl.MAX_VIEWPORT_DIMS);
			if (version.length == 0 || viewport[0] < 32 || viewport[1] < 32 || gl.getParameter(gl.MAX_TEXTURE_SIZE) < 2048)
				throw "Native Stage3D did not report its GL driver or limits.";
			final context = @:privateAccess new Context3D(null);
			@:privateAccess context.__attachGL(gl, gl);
			if (Context3D.supportsVideoTexture) throw "The native Context3D advertised VideoTexture support.";
			var videoError:String = null;
			try context.createVideoTexture() catch (error:openfl.errors.Error) videoError = error.message;
			if (videoError != "Video textures are not supported on this platform")
				throw "Native VideoTexture creation did not reject the unsupported target.";
			final driver = 'OpenGL Vendor=${gl.getParameter(gl.VENDOR)} Version=$version Renderer=${gl.getParameter(gl.RENDERER)} GLSL=${gl.getParameter(gl.SHADING_LANGUAGE_VERSION)}';
			if (context.driverInfo != driver) throw "Native Context3D did not report the queried GL driver strings.";
			if (gl.getExtension("NVX_gpu_memory_info") == null && context.totalGPUMemory != 0)
				throw "Native Context3D reported GPU memory without the NVX extension.";
			checkCubeTargets(context, gl);
			context.dispose(false);
			context.dispose(false);
			if (context.driverInfo != driver + " (Disposed) (Disposed)") throw "Native Context3D did not append the disposal suffix for each call.";
			if (!host.drawGlScene(root, () -> drawTriangle(gl))) throw "Could not render the Flight SDL frame.";
			if (!host.drawGlScene(root, () -> drawMipmappedTriangle(gl))) throw "Could not render the Flight SDL texture frame.";
			checkCompressedATF(gl);

			final buffers = new Stage3DBuffers(gl, 16, 16, 4, true);
			if ((@:privateAccess buffers.back.sampleCount) <= 1) throw "Expected a multisampled native Stage3D back buffer.";
			buffers.draw(() -> {
				gl.colorMask(true, true, true, true);
				gl.depthMask(true);
				gl.stencilMask(0xFF);
				gl.clearDepth(1);
				gl.clearStencil(0);
				gl.clearColor(1, 0, 0, 1);
				gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT | gl.STENCIL_BUFFER_BIT);
			});
			buffers.readBack(() -> checkBitmapReadback(gl));
			buffers.present();
			buffers.draw(() -> {
				gl.clearColor(0, 0, 1, 1);
				gl.clear(0x4000);
			});
			NativeBitmapSceneContent.addBitmap(root, 12, 12, 8, 8, 0x00FF00);
			function compose():Void
			{
				gl.clearColor(0, 0, 0, 1);
				gl.clear(0x4000);
				buffers.composite(6, 6, 20, 20);
			}
			if (!host.drawGlScene(root, compose)) throw "Could not composite the SDL Stage3D front buffer.";
			checkPixel(gl, 1, 1, "000000ff");
			checkPixel(gl, 8, 8, "ff0000ff");
			checkPixel(gl, 16, 16, "00ff00ff");
			buffers.present();
			if (!host.drawGlScene(root, compose)) throw "Could not composite the next SDL Stage3D front buffer.";
			checkPixel(gl, 8, 8, "0000ffff");
			checkPixel(gl, 16, 16, "00ff00ff");
			if (gl.getError() != 0) throw "The Stage3D GL composition reported an error.";
			buffers.dispose();
			if (!host.window.presentGl()) throw "Could not present the Stage3D draw.";
		}
		catch (error:Dynamic)
		{
			root.free();
			host.close();
			throw error;
		}
		root.free();
		host.close();
		Sys.println("PASS Flight SDL native AGAL shaders, indexed draw, camera matrix, mipmapped texture, cube render targets, and multisample composition");
	}

	private static function checkCubeTargets(context:Context3D, gl:GLContext):Void
	{
		final buffers = new Stage3DBuffers(gl, 8, 8, 0, true);
		@:privateAccess context.__stageBuffers = buffers;
		@:privateAccess context.__depthStencil = true;
		context.clear(0, 1, 0, 1);
		final program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0", "mov oc, fc0");
		final vertices = context.createVertexBuffer(3, 4);
		vertices.uploadFromVector(Vector.ofArray([-1.0, -1.0, 0.0, 1.0, 1.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0]), 0, 3);
		final indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		context.setProgram(program);
		context.setVertexBufferAt(0, vertices);
		final cube = context.createCubeTexture(4, BGRA, true);
		context.setRenderToTexture(cube, false, 4, 0);
		context.setDepthTest(false, NEVER);
		context.setStencilActions(FRONT_AND_BACK, NEVER);
		checkRegisterUploads(context, gl, indices);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1.0, 1.0, 1.0, 1.0]));
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "ffffffff"));
		context.setColorMask(true, false, false, false);
		context.clear(1, 0, 0, 1);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "ff0000ff"));
		context.setRenderToTexture(cube, true, 0, 4);
		context.setColorMask(false, true, false, false);
		context.clear(0, 0, 1, 1);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 1, 1, "0000ffff"));
		context.setDepthTest(false, ALWAYS);
		context.setStencilActions(FRONT_AND_BACK, ALWAYS);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "00ffffff"));
		context.setRenderToTexture(cube, true, 4, 0);
		context.setDepthTest(false, NEVER);
		context.setColorMask(true, true, true, true);
		context.setStencilActions(FRONT_AND_BACK, ALWAYS);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "ff0000ff"));
		context.setDepthTest(false, ALWAYS);
		context.setStencilActions(FRONT_AND_BACK, NEVER);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> {
			checkPixel(gl, 2, 2, "ff0000ff");
			if (gl.getParameter(gl.SAMPLES) != 0) throw "Cube render targets should remain single-sampled.";
		});
		context.setStencilActions(FRONT_AND_BACK, ALWAYS);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "ffffffff"));
		context.setRenderToBackBuffer();
		buffers.readBack(() -> checkPixel(gl, 1, 1, "00ff00ff"));
		cube.dispose();
		vertices.dispose();
		vertices.dispose();
		// The context still has this vertex slot bound. Closing it should disable the slot on the next draw.
		context.drawTriangles(indices);
		indices.dispose();
		indices.dispose();
		program.dispose();
		context.present();
		context.clear(0, 0, 1, 1);
		context.present();
		context.clear(0, 0, 0, 0, 1, 0, Context3DClearMask.DEPTH);
		context.present();
		// Read the presented image through the back buffer without another Context3D clear.
		buffers.present();
		buffers.readBack(() -> checkPixel(gl, 1, 1, "00000000"));
		if (gl.getError() != 0) throw "The Context3D render targets reported a GL error.";
	}

	private static function checkCompressedATF(gl:GLContext):Void
	{
		if (gl.getExtension("EXT_texture_compression_s3tc") == null) return;

		final context = @:privateAccess new Context3D(null);
		@:privateAccess context.__attachGL(gl, gl);
		final buffers = new Stage3DBuffers(gl, 8, 8, 0, false);
		@:privateAccess context.__stageBuffers = buffers;
		context.setCulling(NONE);
		context.setColorMask(true, true, true, true);
		final vertices = context.createVertexBuffer(3, 4);
		vertices.uploadFromVector(Vector.ofArray([-1.0, -1.0, 0.0, 1.0, 3.0, -1.0, 0.0, 1.0, -1.0, 3.0, 0.0, 1.0]), 0, 3);
		final indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		final assembler = new AGALMiniAssembler();
		final vertexSource = "mov op, va0\nmov v0, vc0";
		final textureProgram = assembler.assemble2(context, 1, vertexSource, "tex oc, v0, fs0 <2d,nearest,nomip>");
		final cubeProgram = assembler.assemble2(context, 1, vertexSource, "tex oc, v0, fs0 <cube,nearest,nomip>");
		final texture = context.createTexture(4, 4, COMPRESSED, false);
		final cube = context.createCubeTexture(4, COMPRESSED, false);
		context.setVertexBufferAt(0, vertices);
		context.setSamplerStateAt(0, CLAMP, NEAREST, MIPNONE);
		function sample(direction:Array<Float>, expected:String):Void
		{
			context.clear(0, 0, 0, 1);
			context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray(direction));
			context.drawTriangles(indices);
			final drawError = gl.getError();
			if (drawError != gl.NO_ERROR) throw 'Sampling ATF direction $direction raised GL error $drawError.';
			buffers.readBack(() -> checkPixel(gl, 4, 4, expected));
		}

		texture.uploadCompressedTextureFromByteArray(compressedATF([0xF800]), 1);
		var uploadError = gl.getError();
		if (uploadError != gl.NO_ERROR) throw 'Uploading 2D ATF raised GL error $uploadError.';
		if (!(@:privateAccess texture.__compressed)) throw "The 2D texture did not load its DXT1 block.";
		context.setProgram(textureProgram);
		context.setTextureAt(0, texture);
		sample([0.5, 0.5, 0, 1], "ff0000ff");

		cube.uploadCompressedTextureFromByteArray(compressedATF([0xF800, 0x07E0, 0x001F, 0x07FF, 0xF81F, 0xFFE0]), 1);
		uploadError = gl.getError();
		if (uploadError != gl.NO_ERROR) throw 'Uploading cube ATF raised GL error $uploadError.';
		if (!(@:privateAccess cube.__compressed) || (@:privateAccess cube.__baseFaces) != 0x3F) throw "The cube texture did not load every DXT1 face.";
		context.setProgram(cubeProgram);
		context.setTextureAt(0, cube);
		sample([1, 0, 0, 1], "ff0000ff");
		sample([-1, 0, 0, 1], "00ff00ff");
		sample([0, 1, 0, 1], "0000ffff");
		sample([0, -1, 0, 1], "00ffffff");
		sample([0, 0, 1, 1], "ff00ffff");
		sample([0, 0, -1, 1], "ffff00ff");

		context.setTextureAt(0, null);
		cube.dispose();
		texture.dispose();
		cubeProgram.dispose();
		textureProgram.dispose();
		indices.dispose();
		vertices.dispose();
		context.dispose(false);
		if (gl.getError() != gl.NO_ERROR) throw "The Stage3D ATF upload reported a GL error.";
		Sys.println("PASS Flight SDL DXT1 ATF texture and six cube faces");
	}

	private static function compressedATF(colors:Array<Int>):ByteArray
	{
		final bytes = new ByteArray();
		bytes.writeByte(0);
		bytes.writeUTFBytes("ATF");
		for (value in [0, 0, 4 + colors.length * 17, colors.length == 6 ? 0x83 : 3, 2, 2, 1])
			bytes.writeByte(value);
		for (color in colors)
		{
			// A single DXT1 block per face. The remaining PVRTC and ETC1 blocks are empty.
			for (value in [0, 0, 8, color & 0xFF, color >> 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
				bytes.writeByte(value);
		}
		return bytes;
	}

	private static function checkRegisterUploads(context:Context3D, gl:GLContext, indices:IndexBuffer3D):Void
	{
		final bytes = ByteArray.fromBytes(floats([1, 0, 0, 1, 0, 0, 1, 1]));
		bytes.position = 3;
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0.0, 1.0, 0.0, 1.0]));
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, 0, bytes, 16);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "00ff00ff"));
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, -1, bytes, 16);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "00ff00ff"));
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, 1, bytes, 17);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "0000ffff"));
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, -1, bytes, 0);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "ff0000ff"));
		if (bytes.position != 3) throw "Register uploads changed the ByteArray cursor.";
		final matrix = new Matrix3D(Vector.ofArray([0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0]));
		context.setProgramConstantsFromMatrix(FRAGMENT, 0, matrix, false);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "00ff00ff"));
		context.setProgramConstantsFromMatrix(FRAGMENT, 0, matrix, true);
		context.drawTriangles(indices);
		@:privateAccess context.__withDrawTarget(() -> checkPixel(gl, 2, 2, "0000ffff"));
	}

	private static function drawTriangle(gl:GLContext):Void
	{
		final program = link(gl,
			"a001000000a1000000000000000f03000000e4000000000000000000000000", // mov op, va0
			"a001000000a1010000000000000f03000000e4010000000000000000000000"); // mov oc, fc0
		gl.useProgram(program);
		gl.uniform4f(gl.getUniformLocation(program, "vcPositionScale"), 1, 1, 1, 1);
		new AGALProgramBindings(gl, program).flush(gl, [], [1, 0, 0, 1]);
		final attribute = gl.getActiveAttrib(program, 0);
		if (attribute == null || attribute.name != "va0" || gl.getAttribLocation(program, attribute.name) != 0)
			throw "Native Stage3D did not report the linked vertex attribute.";
		var fragmentUniform = false;
		for (index in 0...gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS))
		{
			final uniform = gl.getActiveUniform(program, index);
			if (uniform.name == "fc0" && uniform.type == 0x8B52 && uniform.size == 1) fragmentUniform = true;
		}
		if (!fragmentUniform) throw "Native Stage3D did not report the linked fragment register.";
		drawIndexed(gl, false, () -> {
			checkPixel(gl, 16, 16, "ff0000ff");
			checkPixel(gl, 1, 1, "000000ff");
		});
		gl.useProgram(0);
		gl.deleteProgram(program);
	}

	private static function drawMipmappedTriangle(gl:GLContext):Void
	{
		final program = link(gl,
			"a001000000a1001800000000000f03000000e400000000000000e4010000000000000000000f04010000e4000000000000000000000000", // m44 op, va0, vc0; mov v0, va1
			"a001000000a1012800000000000f03000000e4040000000000000005001012"); // tex oc, v0, fs0 <2d,repeat,linear,miplinear>
		gl.useProgram(program);
		final camera:Array<Null<Float>> = [0.25, 0.0, 0.0, 0.5, 0.0, 0.25, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0];
		final matrix = gl.getUniformLocation(program, "vc0");
		if (matrix < 0) throw "The native program omitted the camera matrix uniform.";
		final bindings = new AGALProgramBindings(gl, program);
		bindings.flush(gl, camera, []);
		gl.uniform4f(gl.getUniformLocation(program, "vcPositionScale"), 1, 1, 1, 1);
		if (bindings.samplers.length != 1 || bindings.samplers[0].slot != 0 || bindings.samplers[0].target != gl.TEXTURE_2D)
			throw "The shared AGAL bindings did not report the mipmap sampler.";
		gl.uniform1i(bindings.samplers[0].location, 0);
		final texture = gl.createTexture();
		final texture2D = 0x0DE1;
		gl.activeTexture(0x84C0);
		gl.bindTexture(texture2D, texture);
		final size = 64;
		final bitmap = new BitmapData(size, size, true, 0xff00ff00);
		bitmap.setPixel32(0, 0, 0x80804020);
		final rgba = Stage3DGL.bitmapPixels(bitmap, size, size, false);
		final rgbaView:NativeArrayBufferView = #if lime rgba #else rgba.view #end;
		final bgra = Stage3DGL.bitmapPixels(bitmap, 1, 1, true);
		final bgraView:NativeArrayBufferView = #if lime bgra #else bgra.view #end;
		if (rgbaView.buffer.sub(0, 4).toHex() != "40201080" || bgraView.buffer.toHex() != "10204080")
			throw "The shared Stage3D texture upload changed the premultiplied channels.";
		bitmap.dispose();
		gl.texImage2D(texture2D, 0, 0x1908, size, size, 0, 0x1908, 0x1401, rgbaView.buffer);
		gl.texParameteri(texture2D, 0x2801, 0x2703);
		gl.texParameteri(texture2D, 0x2800, 0x2601);
		gl.generateMipmap(texture2D);
		drawIndexed(gl, true, () -> {
			checkPixel(gl, 24, 16, "00ff00ff");
			checkPixel(gl, 16, 16, "000000ff");
		});
		gl.bindTexture(texture2D, 0);
		gl.deleteTexture(texture);
		gl.useProgram(0);
		gl.deleteProgram(program);
	}

	private static function drawIndexed(gl:GLContext, textured:Bool, check:Void->Void):Void
	{
		final previousVertexArray = gl.getInteger(0x85B5);
		final previousArrayBuffer = gl.getInteger(0x8894);
		final vertexArray = gl.createVertexArray();
		final vertexBuffer = gl.createBuffer();
		final indexBuffer = gl.createBuffer();
		gl.bindVertexArray(vertexArray);
		final positions = [-0.75, -0.75, 0.0, 1.0, 0.75, -0.75, 0.0, 1.0, 0.0, 0.75, 0.0, 1.0];
		final vertices = UInt8Array.fromBytes(floats(positions));
		Stage3DGL.uploadBuffer(gl, gl.ARRAY_BUFFER, gl.ARRAY_BUFFER_BINDING, vertexBuffer, #if lime vertices #else vertices.view #end, gl.STATIC_DRAW);
		gl.bindBuffer(gl.ARRAY_BUFFER, vertexBuffer);
		gl.vertexAttribPointer(0, 4, 0x1406, false, 16, 0);
		gl.enableVertexAttribArray(0);
		final uvBuffer = textured ? gl.createBuffer() : 0;
		if (textured)
		{
			gl.bindBuffer(0x8892, uvBuffer);
			gl.bufferData(0x8892, floats([0, 0, 1, 0, 0.5, 1]), 0x88E4);
			gl.vertexAttribPointer(1, 2, 0x1406, false, 8, 0);
			gl.enableVertexAttribArray(1);
		}
		final indices = UInt8Array.fromBytes(Bytes.ofHex("ffff000001000200ffff"), 2, 6);
		Stage3DGL.uploadBuffer(gl, gl.ELEMENT_ARRAY_BUFFER, gl.ELEMENT_ARRAY_BUFFER_BINDING, indexBuffer, #if lime indices #else indices.view #end, gl.STATIC_DRAW);
		gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indexBuffer);

		gl.viewport(0, 0, 32, 32);
		gl.clearColor(0, 0, 0, 1);
		gl.clear(0x4000);
		gl.drawElements(0x0004, 3, 0x1403, 0);
		check();
		if (gl.getError() != 0) throw "The Stage3D GL commands reported an error.";
		gl.bindVertexArray(previousVertexArray);
		gl.bindBuffer(0x8892, previousArrayBuffer);
		gl.deleteBuffer(indexBuffer);
		gl.deleteBuffer(vertexBuffer);
		if (uvBuffer != 0) gl.deleteBuffer(uvBuffer);
		gl.deleteVertexArray(vertexArray);
	}

	private static function floats(values:Array<Float>):Bytes
	{
		final bytes = Bytes.alloc(values.length * 4);
		for (i in 0...values.length) bytes.setFloat(i * 4, values[i]);
		return bytes;
	}

	private static function link(gl:GLContext, vertexBytecode:String, fragmentBytecode:String):GLProgram
	{
		@:privateAccess AGALConverter.limitedProfile = false;
		final vertex = AGALConverter.convertToGLSL(ByteArray.fromBytes(Bytes.ofHex(vertexBytecode)), null);
		final fragment = AGALConverter.convertToGLSL(ByteArray.fromBytes(Bytes.ofHex(fragmentBytecode)), null);
		return Stage3DGL.linkProgram(gl, vertex, fragment, true);
	}

	private static function checkPixel(gl:GLContext, x:Int, y:Int, expected:String):Void
	{
		final rgba = Bytes.alloc(4);
		gl.readPixels(x, y, 1, 1, 0x1908, 0x1401, rgba);
		if (rgba.toHex() != expected) throw 'Expected $expected at ($x, $y), read ${rgba.toHex()}.';
	}

	private static function checkBitmapReadback(gl:GLContext):Void
	{
		final bytes = Bytes.ofHex("ab00000000cd");
		final pixels = UInt8Array.fromBytes(bytes, 1, 4);
		Stage3DGL.readPixels(gl, 8, 8, 1, 1, pixels);
		if (bytes.get(0) != 0xAB || bytes.get(5) != 0xCD) throw "Stage3D readback wrote outside the destination view.";
		final bitmap = BitmapStorage.createPremultiplied(2, 1, 0);
		Stage3DGL.writeBitmapPixels(bitmap, pixels, new Rectangle(1, 0, 1, 1), false, false);
		final actual = BitmapStorage.read(bitmap, 1, 0);
		final untouched = BitmapStorage.read(bitmap, 0, 0);
		BitmapStorage.dispose(bitmap);
		if (actual != 0xFF0000FF || untouched != 0) throw "Stage3D readback changed the destination layout or channels.";
	}
}
