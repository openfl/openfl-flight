package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLVertexArrayObject(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLVertexArrayObject
	{
		return GL.__object(VERTEX_ARRAY_OBJECT, id);
	}
}
#elseif (js && html5 && !doc_gen)
@:native("WebGLVertexArrayObject")
extern class GLVertexArrayObject {}
#else
typedef GLVertexArrayObject = Dynamic;
#end
