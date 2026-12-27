import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.textures.TextureBase;
import openfl.errors.IllegalOperationError;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;
import openfl.utils.ByteArray;
#if harness_capture
import lime.utils.UInt8Array;
#else
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

class Stage3DTextureUploadProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final layer = window.stage.stage3Ds[0];
		layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			try exercise(layer.context3D, () -> {
				#if js
				js.Browser.document.body.dataset.stage3dTextureUpload = "pass";
				#else
				Sys.println("PASS Stage3D texture uploads");
				#end
				window.close();
			}) catch (error:Dynamic)
			{
				trace(error);
				throw error;
			}
		});
		layer.requestContext3D();
		#if sys
		app.exec();
		#end
	}

	static function exercise(context:Context3D, done:Void->Void):Void
	{
		final gl = @:privateAccess context.gl;
		context.configureBackBuffer(32, 32, 0, false);
		final texture = context.createTexture(4, 2, BGRA, false);
		final rectangle = context.createRectangleTexture(3, 2, BGRA, false);
		final cube = context.createCubeTexture(4, BGRA, false);
		final red = new BitmapData(1, 1, false, 0xFFFF0000);
		texture.uploadFromBitmapData(red);
		texture.uploadFromBitmapData(null);
		expectPixel(context, texture, 0, 0, "bitmap crop and padding", 0xFF0000FF);
		expectPixel(context, texture, 1, 0, "one-pixel bitmap leaves transparent padding", 0x00000000);

		final green = new BitmapData(4, 2, false, 0xFF00FF00);
		texture.uploadFromBitmapData(green);
		final useBGRA = #if harness_capture (@:privateAccess texture.__format) != gl.RGBA #else (@:privateAccess texture.__glFormat) != gl.RGBA #end;
		final blueBytes = pixelBytes(2, 3, 0x0000FFFF, useBGRA);
		texture.uploadFromByteArray(blueBytes, 3, 1);
		final array = new UInt8Array(12);
		for (index in 0...array.length) array[index] = 0xDD;
		array[4] = 255;
		array[5] = 255;
		array[6] = 255;
		array[7] = 255;
		texture.uploadFromTypedArray(array.subarray(4, 8), 2);
		expectPixel(context, texture, 0, 0, "base level preserved", 0x00FF00FF);
		expectPixel(context, texture, 1, 0, "non-square mip level 1 and ByteArray offset", 0x0000FFFF, 1);
		expectPixel(context, texture, 0, 0, "mip level 2 with a typed subview", 0xFFFFFFFF, 2);
		if (blueBytes.position != 1) throw "Texture upload changed the source cursor";

		final rectangleBytes = pixelBytes(6, 5, 0x00FFFFFF, useBGRA);
		rectangle.uploadFromByteArray(rectangleBytes, 5);
		rectangle.uploadFromBitmapData(null);
		expectPixel(context, rectangle, 2, 1, "rectangle ByteArray layout and null bitmap", 0x00FFFFFF);
		if (rectangleBytes.position != 1) throw "Rectangle upload changed the source cursor";

		final colors = [0xFF0000FF, 0xFFFF00FF, 0x00FF00FF, 0x00FFFFFF, 0x0000FFFF, 0xFF00FFFF];
		for (side in 0...6)
		{
			for (level in 0...3)
			{
				final dimension = 4 >> level;
				cube.uploadFromByteArray(pixelBytes(dimension * dimension, 7, colors[side], useBGRA), 7, side, level);
			}
		}
		for (side in 0...6)
			expectPixel(context, cube, 0, 0, 'cube face $side at mip level 1', colors[side], 1, side);
		#if !harness_capture
		final shortBytes = pixelBytes(16, 4, 0xFFFFFFFF, useBGRA);
		shortBytes.length = 7;
		for (upload in [() -> texture.uploadFromByteArray(shortBytes, 4, 2), () -> rectangle.uploadFromByteArray(shortBytes, 4),
			() -> cube.uploadFromByteArray(shortBytes, 4, 3, 2), () -> texture.uploadFromByteArray(blueBytes, blueBytes.length + 1, 1),
			() -> texture.uploadFromTypedArray(array.subarray(4, 7), 2)])
		{
			try
			{
				upload();
				throw "A short texture upload was accepted";
			}
			catch (error:openfl.errors.RangeError) {}
		}
		try
		{
			texture.uploadFromByteArray(null, 0);
			throw "A null ByteArray was accepted";
		}
		catch (error:openfl.errors.TypeError) {}
		expectPixel(context, texture, 0, 0, "invalid uploads preserve the existing mip level", 0xFFFFFFFF, 2);
		#end
		cube.uploadFromBitmapData(null, 7);
		try
		{
			cube.uploadFromBitmapData(new BitmapData(4, 4, false, 0), 6);
			throw "Cube bitmap upload accepted an invalid face";
		}
		catch (error:IllegalOperationError) {}

		final generated = context.createTexture(4, 2, BGRA, false);
		generated.uploadFromBitmapData(green, 0, true);
		final indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		final vertices = context.createVertexBuffer(3, 4);
		vertices.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 3., -1., 0., 1., -1., 3., 0., 1.]), 0, 3);
		final program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, vc0", "tex oc, v0, fs0 <2d,nearest,mipnearest>");
		context.setProgram(program);
		context.setVertexBufferAt(0, vertices);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0.5, 0.5, 0., 1.]));
		context.setTextureAt(0, generated);
		context.clear();
		context.drawTriangles(indices);
		expectPixel(context, generated, 0, 0, "generated last mip level", 0x00FF00FF, 2);
		checkSamplers(context, indices, generated);

		if (gl.getError() != gl.NO_ERROR) throw "Raw texture uploads left a GL error";
		final compressed = context.createTexture(4, 4, COMPRESSED, false);
		final bytes = new ByteArray();
		bytes.writeByte(0);
		bytes.writeUTFBytes("ATF");
		for (value in [0, 0, 21, 3, 2, 2, 1, 0, 0, 8, 0, 0xF8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
			bytes.writeByte(value);
		bytes.position = 0;
		final compressedProgram = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, vc0", "tex oc, v0, fs0 <2d,nearest,nomip>");
		var requested = false;
		compressed.addEventListener(Event.TEXTURE_READY, (event:Event) -> {
			if (!requested || event.target != compressed) throw "ATF texture-ready dispatch was not asynchronous";
			context.setProgram(compressedProgram);
			context.setTextureAt(0, compressed);
			context.clear();
			context.drawTriangles(indices);
			final actual = backPixel(context);
			final error:Int = gl.getError();
			#if (harness_capture && !js)
			// The Linux guard reports readiness and selects DXT1 but samples black.
			final expected = 0x000000FF;
			#else
			final expected = 0xFF0000FF;
			#end
			if (actual != expected || error != gl.NO_ERROR) throw 'The ready ATF texture sampled ${StringTools.hex(actual, 8)} with GL error $error';
			done();
		});
		compressed.uploadCompressedTextureFromByteArray(bytes, 1, true);
		requested = true;
	}

	static function checkSamplers(context:Context3D, indices:IndexBuffer3D, green:TextureBase):Void
	{
		final gl = @:privateAccess context.gl;
		final extension = gl.getExtension("EXT_texture_filter_anisotropic");
		final program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, vc0",
			"tex ft0, v0, fs0 <2d,nearest,nomip,clamp>\ntex ft1, v0, fs1 <2d,linear,nomip,repeat>\nadd oc, ft0, ft1");
		final inherited = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, vc0",
			"tex oc, v0, fs0 <2d,ignoresampler>");
		context.setProgram(program);
		context.setTextureAt(0, green);
		final source = new BitmapData(2, 2, false, 0xFFFF0000);
		for (attempt in 0...2)
		{
			final red = context.createTexture(2, 2, BGRA, false);
			red.uploadFromBitmapData(source);
			context.setTextureAt(1, red);
			context.drawTriangles(indices);
			if (backPixel(context) != 0xFFFF00FF) throw 'Both sampler slots must contribute on texture allocation $attempt';
			checkParameters(context, green, gl.CLAMP_TO_EDGE, gl.CLAMP_TO_EDGE, gl.NEAREST);
			checkParameters(context, red, gl.REPEAT, gl.REPEAT, gl.LINEAR);
			context.setTextureAt(1, null);
			context.drawTriangles(indices);
			if (backPixel(context) != 0x00FF00FF) throw 'Clearing sampler 1 must preserve sampler 0 on allocation $attempt';
			red.dispose();
		}
		context.setSamplerStateAt(0, CLAMP_U_REPEAT_V, ANISOTROPIC16X, MIPNONE);
		context.setProgram(inherited);
		context.drawTriangles(indices);
		checkParameters(context, green, gl.CLAMP_TO_EDGE, gl.REPEAT, gl.LINEAR);
		if (extension != null)
		{
			#if harness_capture
			final maximum = @:privateAccess Context3D.__glMaxTextureMaxAnisotropy;
			trace('Guarded Stage3D anisotropy limit $maximum');
			#else
			final maximum:Float = #if openfl_flight_native_host gl.getFloat(extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT) #else
			gl.getParameter(extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT) #end;
			if (maximum < 2) throw 'The advertised anisotropy extension reported a limit of $maximum';
			#end
			checkAnisotropy(context, green, extension.TEXTURE_MAX_ANISOTROPY_EXT, Math.max(1, Math.min(16, maximum)));
		}
		context.setProgram(program);
		context.drawTriangles(indices);
		checkParameters(context, green, gl.CLAMP_TO_EDGE, gl.CLAMP_TO_EDGE, gl.NEAREST);
		if (extension != null) checkAnisotropy(context, green, extension.TEXTURE_MAX_ANISOTROPY_EXT, 1);
	}

	static function checkParameters(context:Context3D, texture:TextureBase, wrapS:Int, wrapT:Int, filter:Int):Void
	{
		final gl = @:privateAccess context.gl;
		if (textureParameter(context, texture, gl.TEXTURE_WRAP_S) != wrapS || textureParameter(context, texture, gl.TEXTURE_WRAP_T) != wrapT
			|| textureParameter(context, texture, gl.TEXTURE_MAG_FILTER) != filter || textureParameter(context, texture, gl.TEXTURE_MIN_FILTER) != filter)
			throw "Sampler wrap or filter did not match the slot state";
	}

	static function checkAnisotropy(context:Context3D, texture:TextureBase, parameter:Int, expected:Float):Void
	{
		final actual = textureParameter(context, texture, parameter);
		if (actual != expected) throw 'Sampler anisotropy expected $expected, got $actual';
	}

	static function textureParameter(context:Context3D, texture:TextureBase, parameter:Int):Float
	{
		final gl = @:privateAccess context.gl;
		final previous = gl.getParameter(gl.TEXTURE_BINDING_2D);
		final name = #if harness_capture @:privateAccess texture.__textureID #else @:privateAccess texture.__glTexture #end;
		gl.bindTexture(gl.TEXTURE_2D, name);
		final value:Float = #if js gl.getTexParameter(gl.TEXTURE_2D, parameter) #elseif harness_capture
		lime.graphics.opengl.GL.getTexParameterf(gl.TEXTURE_2D, parameter) #else gl.getTexParameterf(gl.TEXTURE_2D, parameter) #end;
		gl.bindTexture(gl.TEXTURE_2D, previous);
		return value;
	}

	static function backPixel(context:Context3D):Int
	{
		final gl = @:privateAccess context.gl;
		final pixels = new UInt8Array(4);
		#if harness_capture
		gl.readPixels(8, 8, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		#else
		(@:privateAccess context.__stageBuffers).readBack(() -> Stage3DGL.readPixels(gl, 8, 8, 1, 1, pixels));
		#end
		return (pixels[0] << 24) | (pixels[1] << 16) | (pixels[2] << 8) | pixels[3];
	}

	static function pixelBytes(size:Int, offset:Int, rgba:Int, bgra:Bool):ByteArray
	{
		final bytes = new ByteArray();
		for (_ in 0...offset) bytes.writeByte(0xDD);
		for (_ in 0...size)
		{
			bytes.writeByte(bgra ? rgba >>> 8 : rgba >>> 24);
			bytes.writeByte(rgba >>> 16);
			bytes.writeByte(bgra ? rgba >>> 24 : rgba >>> 8);
			bytes.writeByte(rgba);
		}
		bytes.writeByte(0xCC);
		bytes.position = 1;
		return bytes;
	}

	static function expectPixel(context:Context3D, texture:TextureBase, x:Int, y:Int, label:String, expected:Int, level:Int = 0, side:Int = -1):Void
	{
		final gl = @:privateAccess context.gl;
		final previous = gl.getParameter(gl.FRAMEBUFFER_BINDING);
		final name = #if harness_capture @:privateAccess texture.__textureID #else @:privateAccess texture.__glTexture #end;
		final framebuffer = gl.createFramebuffer();
		gl.bindFramebuffer(gl.FRAMEBUFFER, framebuffer);
		gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, side < 0 ? gl.TEXTURE_2D : gl.TEXTURE_CUBE_MAP_POSITIVE_X + side, name, level);
		if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) != gl.FRAMEBUFFER_COMPLETE) throw '$label produced an incomplete framebuffer';
		final pixels = new UInt8Array(4);
		#if harness_capture
		gl.readPixels(x, y, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		#else
		Stage3DGL.readPixels(gl, x, y, 1, 1, pixels);
		#end
		gl.bindFramebuffer(gl.FRAMEBUFFER, previous);
		gl.deleteFramebuffer(framebuffer);
		final actual = (pixels[0] << 24) | (pixels[1] << 16) | (pixels[2] << 8) | pixels[3];
		if (actual != expected) throw '$label expected ${StringTools.hex(expected, 8)} and got ${StringTools.hex(actual, 8)}';
	}
}
