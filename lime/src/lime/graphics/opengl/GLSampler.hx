package lime.graphics.opengl;

#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLSampler(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLSampler
	{
		return GL.__object(SAMPLER, id);
	}
}
#elseif (js && html5 && !doc_gen)
@:native("WebGLSampler")
extern class GLSampler {}
#else
typedef GLSampler = Dynamic;
#end
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime.graphics.opengl.GL;

@:forward(id)
abstract GLSampler(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLSampler
	{
		return GLObject.fromInt(SAMPLER, id);
	}
}
#elseif (lime_webgl && !doc_gen)
@:native("WebGLSampler")
extern class GLSampler {}
#else
typedef GLSampler = Dynamic;
#end
#end
#end
