package lime.graphics.opengl;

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
