import haxe.io.Bytes;
#if (js && html5)
import js.html.webgl.WebGL2RenderingContext as UploadContext;
#else
import lime.graphics.OpenGLRenderContext as UploadContext;
#end
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLBuffer;
import openfl.display.Application;
import openfl.display3D.Context3D;
import openfl.utils.ByteArray;
import openfl.utils.Endian;
import openfl.Vector;

class Stage3DBufferUploadProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#else
		final lime = new lime.app.Application();
		#end
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final render = #if harness_capture window.context #else lime.window.context #end;
		final gl:UploadContext = #if (js && html5) cast render.webgl2 #else render #end;
		check(gl != null, "Stage3D buffer readback requires a GL context");
		final context = @:privateAccess new Context3D(window.stage);
		#if (!harness_capture && openfl_flight_native_host)
		final native = @:privateAccess window.__openDesktopGl();
		@:privateAccess context.__attachGL(native, native);
		#elseif !harness_capture
		@:privateAccess context.__attachGL(gl, gl);
		#end
		final indices = context.createIndexBuffer(12, DYNAMIC_DRAW);
		final vertices = context.createVertexBuffer(10, 2, DYNAMIC_DRAW);
		final indexName:GLBuffer = @:privateAccess indices.__id;
		final vertexName:GLBuffer = @:privateAccess vertices.__id;
		final elements = new ByteArray();
		elements.endian = LITTLE_ENDIAN;
		for (value in [0x3333, 0x5555, 0x0123, 0xFEDC, 0x7777]) elements.writeShort(value);
		elements.position = 1;
		indices.uploadFromByteArray(elements, 2, 1, 2);
		check(snapshot(gl, indexName, GL.ELEMENT_ARRAY_BUFFER) == "2301dcfe" && elements.position == 1, "Index ByteArray offset, range, or cursor");
		final numbers = new ByteArray();
		numbers.endian = LITTLE_ENDIAN;
		for (value in [32.0, 16.0, 8.0, 1.5, -2.0, 8.0]) numbers.writeFloat(value);
		numbers.position = 1;
		vertices.uploadFromByteArray(numbers, 4, 1, 1);
		check(snapshot(gl, vertexName, GL.ARRAY_BUFFER) == "0000c03f000000c0" && numbers.position == 1, "Vertex ByteArray offset, stride, range, or cursor");

		#if (js && html5)
		final indexBytes:Bytes = elements;
		final vertexBytes:Bytes = numbers;
		final indexView = new js.lib.Uint16Array(indexBytes.getData(), 2, 3);
		final vertexView = new js.lib.Float32Array(vertexBytes.getData(), 8, 2);
		#elseif harness_capture
		final indexView = new lime.utils.UInt16Array(elements.toArrayBuffer(), 2, 3);
		final vertexView = new lime.utils.Float32Array(numbers.toArrayBuffer(), 8, 2);
		#else
		final indexView = haxe.io.UInt16Array.fromBytes(elements, 2, 3);
		final vertexView = haxe.io.Float32Array.fromBytes(numbers, 8, 2);
		#end
		indices.uploadFromTypedArray(indexView, 1);
		vertices.uploadFromTypedArray(vertexView, 1);
		check(snapshot(gl, indexName, GL.ELEMENT_ARRAY_BUFFER) == "55552301dcfe", "Index typed subview and ignored byteLength");
		check(snapshot(gl, vertexName, GL.ARRAY_BUFFER) == "000000410000c03f", "Vertex typed subview and ignored byteLength");

		indices.uploadFromVector(Vector.ofArray([333, 444, 0x6677, 0x1234]), 2, 2);
		check(snapshot(gl, indexName, GL.ELEMENT_ARRAY_BUFFER) == "77663412", "Index vector source offset");
		indices.uploadFromVector(Vector.ofArray([555, 0x1122]), 1, 1);
		check(snapshot(gl, indexName, GL.ELEMENT_ARRAY_BUFFER) == "22113412", "Shorter index upload retains the reusable array tail");
		vertices.uploadFromVector(Vector.ofArray([16., 8., 2., 4., 1., 32.]), 1, 2);
		check(snapshot(gl, vertexName, GL.ARRAY_BUFFER) == "00000040000080400000803f00000042", "Vertex vector source offset and stride");
		vertices.uploadFromVector(Vector.ofArray([9., 8., 7., 6.]), 1, 1);
		check(snapshot(gl, vertexName, GL.ARRAY_BUFFER) == "0000e0400000c0400000803f00000042", "Shorter vertex upload retains the reusable array tail");
		indices.uploadFromVector(null, 0, 1);
		indices.uploadFromTypedArray(null);
		vertices.uploadFromVector(null, 0, 1);
		vertices.uploadFromTypedArray(null);
		checkRejected(() -> indices.uploadFromByteArray(null, 0, 0, 1), openfl.errors.TypeError);
		checkRejected(() -> vertices.uploadFromByteArray(null, 0, 0, 1), openfl.errors.TypeError);
		for (offset in [-2, 1, 10])
			checkRejected(() -> indices.uploadFromByteArray(elements, offset, 0, 1), openfl.errors.RangeError);
		for (offset in [-4, 1, 20])
			checkRejected(() -> vertices.uploadFromByteArray(numbers, offset, 0, 1), openfl.errors.RangeError);
		#if !harness_capture
		checkRejected(() -> indices.uploadFromByteArray(elements, 0, 0x40000000, 1), openfl.errors.RangeError);
		checkRejected(() -> vertices.uploadFromByteArray(numbers, 0, 0, 0x40000000), openfl.errors.RangeError);
		#end
		check(snapshot(gl, indexName, GL.ELEMENT_ARRAY_BUFFER) == "22113412", "Null index data preserves the current upload");
		check(snapshot(gl, vertexName, GL.ARRAY_BUFFER) == "0000e0400000c0400000803f00000042", "Null vertex data preserves the current upload");
		check(gl.getError() == GL.NO_ERROR, "Stage3D buffer updates must succeed");
		indices.dispose();
		vertices.dispose();
		#if js
		js.Browser.document.body.dataset.stage3dUploads = "pass";
		#else
		Sys.println("PASS Stage3D buffer uploads");
		#end
		window.close();
	}

	static function snapshot(gl:UploadContext, name:GLBuffer, target:Int):String
	{
		gl.bindBuffer(target, name);
		#if (js && html5)
		final size:Int = gl.getBufferParameter(target, GL.BUFFER_SIZE);
		final bytes = Bytes.ofData(new js.lib.ArrayBuffer(size));
		gl.getBufferSubData(target, 0, new js.lib.Uint8Array(bytes.getData()));
		check(gl.getBufferParameter(target, GL.BUFFER_USAGE) == GL.DYNAMIC_DRAW, "Buffer usage");
		#else
		final size = gl.getBufferParameteri(target, GL.BUFFER_SIZE);
		final bytes = Bytes.alloc(size);
		gl.getBufferSubData(target, 0, size, bytes);
		check(gl.getBufferParameteri(target, GL.BUFFER_USAGE) == GL.DYNAMIC_DRAW, "Buffer usage");
		#end
		return bytes.toHex();
	}

	static function check(value:Bool, description:String):Void
	{
		if (!value) throw description;
	}

	static function checkRejected(upload:Void->Void, expectedError:Class<Dynamic>):Void
	{
		try upload() catch (error:Dynamic)
		{
			#if !harness_capture
			check(Std.isOfType(error, expectedError), 'Expected ${Type.getClassName(expectedError)}, got $error');
			#end
			return;
		}
		throw 'The invalid upload did not throw ${Type.getClassName(expectedError)}.';
	}
}
