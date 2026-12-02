import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
import openfl.Vector;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.geom.Matrix3D;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;
import openfl.utils.ByteArray;

class Stage3DTriangleProbe #if !js extends lime.app.Application #end {
	#if js
	static function main():Void {
		var canvas = js.Browser.document.createCanvasElement();
		canvas.width = canvas.height = 64;
		js.Browser.document.body.appendChild(canvas);
		try {
			draw(cast canvas.getContextWebGL());
			js.Browser.document.body.setAttribute("data-result", "pass");
		} catch (error:Dynamic) {
			js.Browser.document.body.setAttribute("data-result", Std.string(error));
			throw error;
		}
	}
	#else
	public override function render(context:lime.graphics.RenderContext):Void {
		draw(context.webgl);
		Sys.exit(0);
	}
	#end

	public static function draw(gl:GLContext):Void {
		if (gl == null) throw "GL context unavailable";
		var context = @:privateAccess new Context3D(null);
		@:privateAccess context.__attachGL(gl);
		context.configureBackBuffer(64, 64, 0, false);
		context.setColorMask(false, false, false, false);
		context.clear(0, 0, 0, 1);
		var writeMask:Array<Bool> = gl.getParameter(gl.COLOR_WRITEMASK);
		if (writeMask[0] || writeMask[1] || writeMask[2] || writeMask[3]) throw "Clear changed the write mask";
		context.setColorMask(true, true, true, true);
		context.setBlendFactors(ONE, ZERO);
		context.setDepthTest(false, ALWAYS);
		context.setCulling(BACK);
		context.setScissorRectangle(new Rectangle(16, 16, 32, 32));

		var assembler = new AGALMiniAssembler();
		var program = assembler.assemble2(context, 1, "m44 op, va0, vc0\nmov v0, va1", "mul oc, v0, fc0");
		context.setProgramConstantsFromMatrix(VERTEX, 0, new Matrix3D());
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1.0, 0.0, 0.0, 1.0]));
		context.setProgram(program);
		var vertices = context.createVertexBuffer(3, 8);
		vertices.uploadFromVector(Vector.ofArray([
			-0.7, -0.7, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0,
			0.7, -0.7, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0,
			0.0, 0.7, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0
		]), 0, 3);
		context.setVertexBufferAt(0, vertices, 0);
		context.setVertexBufferAt(1, vertices, 4);
		var indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		context.drawTriangles(indices);
		context.present();

		var pixel = new UInt8Array(4);
		gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] < 250 || pixel[1] > 5 || pixel[2] > 5 || pixel[3] < 250)
			throw 'Expected a red triangle, read [${pixel[0]}, ${pixel[1]}, ${pixel[2]}, ${pixel[3]}]';
		gl.readPixels(1, 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if ((pixel[0] | pixel[1] | pixel[2]) > 5)
			throw "Expected a black pixel outside the triangle";

		var textured = assembler.assemble2(context, 1, "m44 op, va0, vc0\nmov v0, va1", "tex oc, v0, fs3 <2d,nearest,nomip>");
		context.setProgram(textured);
		var texture = context.createTexture(2, 2, BGRA, false);
		var bitmap = new BitmapData(2, 2, true, 0xFF0000FF);
		texture.uploadFromBitmapData(bitmap);
		context.setTextureAt(3, texture);
		context.setSamplerStateAt(3, CLAMP, NEAREST, MIPNONE);
		context.drawTriangles(indices);
		gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] > 5 || pixel[1] > 5 || pixel[2] < 250) throw "Expected a blue BitmapData texture";

		var rectangle = context.createRectangleTexture(1, 1, BGRA, false);
		var data = new ByteArray();
		data.writeByte(7);
		data.writeByte(0);
		data.writeByte(255);
		data.writeByte(0);
		data.writeByte(255);
		rectangle.uploadFromByteArray(data, 1);
		context.setTextureAt(3, rectangle);
		context.drawTriangles(indices);
		gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] > 5 || pixel[1] < 250 || pixel[2] > 5) throw "Expected a green ByteArray texture";

		var cubeProgram = assembler.assemble2(context, 1, "m44 op, va0, vc0\nmov v0, va1", "tex oc, v0, fs3 <cube,nearest,nomip>");
		context.setProgram(cubeProgram);
		var cube = context.createCubeTexture(1, BGRA, false);
		var facePixels = new UInt8Array(4);
		facePixels[0] = facePixels[2] = facePixels[3] = 255;
		for (face in 0...6) cube.uploadFromTypedArray(facePixels, face);
		context.setTextureAt(3, cube);
		context.drawTriangles(indices);
		gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] < 250 || pixel[1] > 5 || pixel[2] < 250) throw "Expected a magenta cube texture";

		context.setScissorRectangle(null);
		context.setCulling(NONE);
		var renderTexture = context.createTexture(16, 16, BGRA, true);
		context.setRenderToTexture(renderTexture, true);
		context.clear(1, 1, 0, 1);
		context.drawTriangles(indices);
		context.setRenderToBackBuffer();
		vertices.uploadFromVector(Vector.ofArray([
			-0.7, -0.7, 0.0, 1.0, 0.5, 0.5, 1.0, 1.0,
			0.7, -0.7, 0.0, 1.0, 0.5, 0.5, 1.0, 1.0,
			0.0, 0.7, 0.0, 1.0, 0.5, 0.5, 1.0, 1.0
		]), 0, 3);
		context.clear(0, 0, 0, 1);
		context.setProgram(textured);
		context.setTextureAt(3, renderTexture);
		context.drawTriangles(indices);
		var captured = new BitmapData(3, 3, true, 0);
		context.drawToBitmapData(captured, new Rectangle(32, 31, 1, 1), new Point(1, 1));
		if (captured.getPixel32(1, 1) != 0xFFFF00FF || captured.getPixel32(0, 0) != 0)
			throw "Expected the rendered texture in the requested readback rectangle";

		var atf = context.createTexture(4, 4, COMPRESSED, false);
		atf.uploadCompressedTextureFromByteArray(redATF(false), 1);
		var cubeATF = context.createCubeTexture(4, COMPRESSED, false);
		cubeATF.uploadCompressedTextureFromByteArray(redATF(true), 1);
		if (gl.getExtension(#if js "WEBGL_compressed_texture_s3tc" #else "EXT_texture_compression_s3tc" #end) != null)
		{
			context.setTextureAt(3, atf);
			context.drawTriangles(indices);
			gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			if (pixel[0] < 250 || pixel[1] > 5 || pixel[2] > 5) throw "Expected a red ATF texture";
			context.setProgram(cubeProgram);
			context.setTextureAt(3, cubeATF);
			context.drawTriangles(indices);
			gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			if (pixel[0] < 250 || pixel[1] > 5 || pixel[2] > 5) throw "Expected a red ATF cube texture";
			trace("DXT1 ATF texture and cube map rendered");
		}

		var glsl = context.createProgram(GLSL);
		var version = #if js "#version 100\n" #else "#version 120\n" #end;
		var vertexSource = version + "attribute vec4 position;\nvoid main() { gl_Position = position; }";
		var fragmentSource = version + "uniform float bias;\nvoid main() { gl_FragColor = vec4(bias, 0.25, 1.0, 1.0); }";
		glsl.uploadSources(vertexSource, fragmentSource);
		var handle = @:privateAccess glsl.__glProgram;
		glsl.uploadSources(vertexSource, fragmentSource);
		if ((@:privateAccess glsl.__glProgram) != handle) throw "Identical GLSL upload relinked the program";
		var location = glsl.getAttributeIndex("position");
		if (location < 0 || glsl.getAttributeIndex("missing") != -1 || glsl.getConstantIndex("bias") == -1 || glsl.getConstantIndex("missing") != -1)
			throw "GLSL binding lookup did not match the linked shader";
		context.setProgram(glsl);
		context.setVertexBufferAt(location, vertices);
		context.drawTriangles(indices);
		gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] > 5 || pixel[1] < 60 || pixel[1] > 68 || pixel[2] < 250) throw "Expected the GLSL shader color";
		context.setVertexBufferAt(location, null);
		trace("GLSL program linked and rendered");
		if (gl.getError() != gl.NO_ERROR) throw "Context3D reported a GL error";

		context.setTextureAt(3, null);
		context.setScissorRectangle(null);
		context.setCulling(NONE);
		context.setVertexBufferAt(0, null);
		context.setVertexBufferAt(1, null);
		context.setProgram(null);
		indices.dispose();
		vertices.dispose();
		program.dispose();
		glsl.dispose();
		textured.dispose();
		cubeProgram.dispose();
		texture.dispose();
		rectangle.dispose();
		cube.dispose();
		renderTexture.dispose();
		captured.dispose();
		atf.dispose();
		cubeATF.dispose();
		bitmap.dispose();
		context.dispose();
		trace("AGAL Context3D triangle rendered");
	}

	private static function redATF(cube:Bool):ByteArray
	{
		var bytes = new ByteArray();
		var faces = cube ? 6 : 1;
		bytes.writeByte(0);
		bytes.writeUTFBytes("ATF");
		for (value in [0, 0, 4 + faces * 17, cube ? 0x83 : 3, 2, 2, 1]) bytes.writeByte(value);
		for (face in 0...faces)
		{
			// An eight-byte DXT1 block followed by empty PVRTC and ETC1 blocks.
			for (value in [0, 0, 8, 0x00, 0xF8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) bytes.writeByte(value);
		}
		return bytes;
	}
}
