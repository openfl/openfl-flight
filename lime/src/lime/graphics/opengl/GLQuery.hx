package lime.graphics.opengl;

#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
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
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime.graphics.opengl.GL;

@:forward(id)
abstract GLQuery(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLQuery
	{
		return GLObject.fromInt(QUERY, id);
	}
}
#elseif (lime_webgl && !doc_gen)
@:native("WebGLQuery")
extern class GLQuery {}
#else
typedef GLQuery = Dynamic;
#end
#end
#end
