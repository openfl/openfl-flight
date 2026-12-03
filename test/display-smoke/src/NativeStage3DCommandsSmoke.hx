import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopHost;
import openfl.display3D._internal.AGALConverter;
import openfl.display3D._internal.Stage3DBuffers;
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.utils.ByteArray;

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
			final gl = new GLContext(host);
			final version:String = gl.getParameter(gl.VERSION);
			final viewport:Array<Int> = gl.getParameter(gl.MAX_VIEWPORT_DIMS);
			if (version.length == 0 || viewport[0] < 32 || viewport[1] < 32) throw "Native Stage3D did not report its GL driver or limits.";
			if (!host.drawGlScene(root, () -> drawTriangle(gl))) throw "Could not render the Flight SDL frame.";
			if (!host.drawGlScene(root, () -> drawMipmappedTriangle(gl))) throw "Could not render the Flight SDL texture frame.";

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
			buffers.readBack(() -> checkPixel(gl, 8, 8, "ff0000ff"));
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
			if (!flight.HostSdl.presentSdlHostGl(host.sdlWindow)) throw "Could not present the Stage3D draw.";
		}
		catch (error:Dynamic)
		{
			root.free();
			host.close();
			throw error;
		}
		root.free();
		host.close();
		Sys.println("PASS Flight SDL native AGAL shaders, indexed draw, camera matrix, mipmapped texture, and multisample composition");
	}

	private static function drawTriangle(gl:GLContext):Void
	{
		final program = link(gl,
			"a001000000a1000000000000000f03000000e4000000000000000000000000", // mov op, va0
			"a001000000a1010000000000000f03000000e4010000000000000000000000"); // mov oc, fc0
		gl.useProgram(program);
		gl.uniform4f(gl.getUniformLocation(program, "vcPositionScale"), 1, 1, 1, 1);
		gl.uniform4fv(gl.getUniformLocation(program, "fc0"), floats([1, 0, 0, 1]));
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
		final camera = [0.25, 0.0, 0.0, 0.5, 0.0, 0.25, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0];
		final matrix = gl.getUniformLocation(program, "vc0");
		if (matrix < 0) throw "The native program omitted the camera matrix uniform.";
		gl.uniformMatrix4fv(matrix, false, floats(camera));
		gl.uniform4f(gl.getUniformLocation(program, "vcPositionScale"), 1, 1, 1, 1);
		gl.uniform1i(gl.getUniformLocation(program, "sampler0"), 0);
		final texture = gl.createTexture();
		final texture2D = 0x0DE1;
		gl.activeTexture(0x84C0);
		gl.bindTexture(texture2D, texture);
		final size = 64;
		final pixels = Bytes.alloc(size * size * 4);
		for (i in 0...(size * size)) pixels.setInt32(i * 4, 0xff00ff00);
		gl.texImage2D(texture2D, 0, 0x1908, size, size, 0, 0x1908, 0x1401, pixels);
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
		gl.bindBuffer(0x8892, vertexBuffer);
		final positions = [-0.75, -0.75, 0.0, 1.0, 0.75, -0.75, 0.0, 1.0, 0.0, 0.75, 0.0, 1.0];
		gl.bufferData(0x8892, floats(positions), 0x88E4);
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
		gl.bindBuffer(0x8893, indexBuffer);
		gl.bufferData(0x8893, Bytes.ofHex("000001000200"), 0x88E4);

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

	private static function link(gl:GLContext, vertexBytecode:String, fragmentBytecode:String):Int
	{
		final vertex = compile(gl, 0x8B31, vertexBytecode);
		final fragment = compile(gl, 0x8B30, fragmentBytecode);
		final program = gl.createProgram();
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		gl.bindAttribLocation(program, 0, "va0");
		gl.bindAttribLocation(program, 1, "va1");
		gl.linkProgram(program);
		if (gl.getProgramParameter(program, 0x8B82) == 0) throw gl.getProgramInfoLog(program);
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		return program;
	}

	private static function compile(gl:GLContext, type:Int, agal:String):Int
	{
		final shader = gl.createShader(type);
		final source = AGALConverter.convertToGLSL(ByteArray.fromBytes(Bytes.ofHex(agal)), null, false);
		gl.shaderSource(shader, source);
		gl.compileShader(shader);
		if (gl.getShaderParameter(shader, 0x8B81) == 0) throw gl.getShaderInfoLog(shader);
		return shader;
	}

	private static function checkPixel(gl:GLContext, x:Int, y:Int, expected:String):Void
	{
		final rgba = Bytes.alloc(4);
		gl.readPixels(x, y, 1, 1, 0x1908, 0x1401, rgba);
		if (rgba.toHex() != expected) throw 'Expected $expected at ($x, $y), read ${rgba.toHex()}.';
	}
}
