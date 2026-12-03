package openfl.display3D._internal;

#if (lime || (js && html5) || (openfl_flight_native_host && (hl || cpp)))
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
