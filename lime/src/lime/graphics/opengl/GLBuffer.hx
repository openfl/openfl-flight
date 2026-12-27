package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLBuffer(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLBuffer
	{
		return GL.__object(BUFFER, id);
	}
}
#elseif (js && html5)
typedef GLBuffer = js.html.webgl.Buffer;
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime.graphics.opengl.GL;

@:forward(id)
abstract GLBuffer(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLBuffer
	{
		return GLObject.fromInt(BUFFER, id);
	}
}
#elseif (lime_webgl && !doc_gen)
typedef GLBuffer = js.html.webgl.Buffer;
#else
typedef GLBuffer = Dynamic;
#end
#end
#end
