package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLQuery(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLQuery
	{
		return GL.__object(QUERY, id);
	}
}
#elseif (js && html5 && !doc_gen)
@:native("WebGLQuery")
extern class GLQuery {}
#else
typedef GLQuery = Dynamic;
#end
