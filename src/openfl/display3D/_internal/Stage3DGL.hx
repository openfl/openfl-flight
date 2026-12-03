package openfl.display3D._internal;

#if (lime || (js && html5) || (openfl_flight_native_host && (hl || cpp)))
import openfl.display._internal.BitmapStorage.BitmapHandle;
#if (openfl_flight_native_host && (hl || cpp) && !lime)
import openfl.display._internal.BitmapStorage;
#elseif (js && flight_esm)
import flight.esm.Bitmap as FlightBitmap;
import js.lib.Uint8Array as FlightBitmapArray;
#else
import flight.Bitmap as FlightBitmap;
import flight._internal._UInt8ClampedArray as FlightBitmapArray;
#end
import openfl.errors.Error;
import openfl.utils.ByteArray;

#if (js && html5)
// WebGL constants are properties of the JavaScript context. Haxe declares
// them on its extern class, so the shared WebGL command layer uses the object directly.
typedef GLContext = Dynamic;
typedef GLContext2 = Dynamic;
typedef GLBuffer = js.html.webgl.Buffer;
typedef GLFramebuffer = js.html.webgl.Framebuffer;
typedef GLProgram = js.html.webgl.Program;
typedef GLRenderbuffer = js.html.webgl.Renderbuffer;
typedef GLShader = js.html.webgl.Shader;
typedef GLTexture = js.html.webgl.Texture;
typedef GLUniformLocation = js.html.webgl.UniformLocation;
typedef GLVertexArrayObject = js.html.webgl.VertexArrayObject;
typedef Float32Array = js.lib.Float32Array;
typedef Int32Array = js.lib.Int32Array;
typedef UInt16Array = js.lib.Uint16Array;
typedef UInt8Array = js.lib.Uint8Array;
#elseif (openfl_flight_native_host && (hl || cpp) && !lime)
typedef GLContext = NativeStage3DGL;
typedef GLContext2 = NativeStage3DGL;
typedef GLBuffer = Null<Int>;
typedef GLFramebuffer = Null<Int>;
typedef GLProgram = Null<Int>;
typedef GLRenderbuffer = Null<Int>;
typedef GLShader = Null<Int>;
typedef GLTexture = Null<Int>;
typedef GLUniformLocation = Int;
typedef GLVertexArrayObject = Null<Int>;
typedef Float32Array = haxe.io.Float32Array;
typedef Int32Array = Array<Int>;
typedef UInt16Array = haxe.io.UInt16Array;
typedef UInt8Array = haxe.io.UInt8Array;
#else
typedef GLContext = lime.graphics.WebGLRenderContext;
typedef GLContext2 = lime.graphics.WebGL2RenderContext;
typedef GLBuffer = lime.graphics.opengl.GLBuffer;
typedef GLFramebuffer = lime.graphics.opengl.GLFramebuffer;
typedef GLProgram = lime.graphics.opengl.GLProgram;
typedef GLRenderbuffer = lime.graphics.opengl.GLRenderbuffer;
typedef GLShader = lime.graphics.opengl.GLShader;
typedef GLTexture = lime.graphics.opengl.GLTexture;
typedef GLUniformLocation = lime.graphics.opengl.GLUniformLocation;
typedef GLVertexArrayObject = lime.graphics.opengl.GLVertexArrayObject;
typedef Float32Array = lime.utils.Float32Array;
typedef Int32Array = lime.utils.Int32Array;
typedef UInt16Array = lime.utils.UInt16Array;
typedef UInt8Array = lime.utils.UInt8Array;
#end

@:noCompletion
class Stage3DGL
{
	public static inline var DEPTH24_STENCIL8:Int = 0x88F0;

	public static function linkProgram(gl:GLContext, vertexSource:String, fragmentSource:String, bindAGALAttributes:Bool):GLProgram
	{
		var vertex:GLShader = null;
		var fragment:GLShader = null;
		var program:GLProgram = null;
		try
		{
			vertex = compileShader(gl, gl.VERTEX_SHADER, vertexSource);
			fragment = compileShader(gl, gl.FRAGMENT_SHADER, fragmentSource);
			program = gl.createProgram();
			if (program == null) throw new Error("Unable to create shader program");
			if (bindAGALAttributes)
			{
				var attributes:Int = gl.getParameter(gl.MAX_VERTEX_ATTRIBS);
				for (index in 0...attributes) gl.bindAttribLocation(program, index, "va" + index);
			}
			gl.attachShader(program, vertex);
			gl.attachShader(program, fragment);
			gl.linkProgram(program);
			if (gl.getProgramParameter(program, gl.LINK_STATUS) == 0)
				throw new Error("Error linking program: " + gl.getProgramInfoLog(program));
		}
		catch (error:Dynamic)
		{
			if (program != null) gl.deleteProgram(program);
			if (vertex != null) gl.deleteShader(vertex);
			if (fragment != null) gl.deleteShader(fragment);
			throw error;
		}
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		return program;
	}

	private static function compileShader(gl:GLContext, type:Int, source:String):GLShader
	{
		var shader = gl.createShader(type);
		if (shader == null) throw new Error("Unable to create shader");
		gl.shaderSource(shader, source);
		gl.compileShader(shader);
		if (gl.getShaderParameter(shader, gl.COMPILE_STATUS) == 0)
		{
			var message = gl.getShaderInfoLog(shader);
			gl.deleteShader(shader);
			throw new Error("Error compiling shader: " + message);
		}
		return shader;
	}

	public static function uploadBuffer(gl:GLContext, target:Int, binding:Int, buffer:GLBuffer,
			data:#if (openfl_flight_native_host && (hl || cpp) && !lime) haxe.io.ArrayBufferView #else openfl.utils._internal.ArrayBufferView #end,
			usage:Int):Void
	{
		var previous:GLBuffer = gl.getParameter(binding);
		gl.bindBuffer(target, buffer);
		try
		{
			#if (openfl_flight_native_host && (hl || cpp) && !lime)
			gl.bufferData(target, data.buffer, usage, data.byteOffset, data.byteLength);
			#else
			gl.bufferData(target, data, usage);
			#end
		}
		catch (error:Dynamic)
		{
			gl.bindBuffer(target, previous);
			throw error;
		}
		gl.bindBuffer(target, previous);
	}

	public static inline function byteBuffer(data:ByteArray):#if (js && html5) js.lib.ArrayBuffer #elseif lime lime.utils.ArrayBuffer #else haxe.io.Bytes #end
	{
		#if (js && html5)
		var bytes:haxe.io.Bytes = data;
		return bytes.getData();
		#elseif lime
		return data.toArrayBuffer();
		#else
		return data;
		#end
	}

	public static function bitmapPixels(bitmap:BitmapHandle, width:Int, height:Int, bgra:Bool):UInt8Array
	{
		final length = width * height * 4;
		final pixels = new UInt8Array(length);
		#if (openfl_flight_native_host && (hl || cpp) && !lime)
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				final rgba = BitmapStorage.read(bitmap, x, y);
				final offset = (y * width + x) * 4;
				final red = rgba >>> 24;
				final blue = rgba >>> 8 & 0xFF;
				pixels[offset] = bgra ? blue : red;
				pixels[offset + 1] = rgba >>> 16 & 0xFF;
				pixels[offset + 2] = bgra ? red : blue;
				pixels[offset + 3] = rgba & 0xFF;
			}
		}
		#else
		final rgba = new FlightBitmapArray(length);
		FlightBitmap.extractBitmapPixels(rgba, FlightBitmap.createBitmapRegion(bitmap, 0, 0, width, height));
		for (offset in 0...length)
		{
			final component = offset & 3;
			pixels[offset] = rgba[bgra && (component == 0 || component == 2) ? offset ^ 2 : offset];
		}
		#end
		return pixels;
	}

	public static function floatsFromBytes(data:ByteArray, offset:Int, count:Int):Float32Array
	{
		#if (js && html5)
		var bytes:haxe.io.Bytes = data;
		return new Float32Array(bytes.sub(offset, count * 4).getData());
		#else
		return Float32Array.fromBytes(data, offset, count);
		#end
	}

	public static function indicesFromBytes(data:ByteArray, offset:Int, count:Int):UInt16Array
	{
		#if (js && html5)
		var bytes:haxe.io.Bytes = data;
		return new UInt16Array(bytes.sub(offset, count * 2).getData());
		#else
		return UInt16Array.fromBytes(data, offset, count);
		#end
	}
}
#end
