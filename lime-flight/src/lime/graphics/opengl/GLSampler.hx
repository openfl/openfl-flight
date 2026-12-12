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
#else
typedef GLSampler = Dynamic;
#end
