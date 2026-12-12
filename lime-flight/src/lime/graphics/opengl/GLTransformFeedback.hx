package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLTransformFeedback(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLTransformFeedback
	{
		return GL.__object(TRANSFORM_FEEDBACK, id);
	}
}
#elseif (js && html5 && !doc_gen)
@:native("WebGLTransformFeedback")
extern class GLTransformFeedback {}
#else
typedef GLTransformFeedback = Dynamic;
#end
