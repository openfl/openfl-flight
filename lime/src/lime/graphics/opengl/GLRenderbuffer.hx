package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLRenderbuffer(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLRenderbuffer
	{
		return GL.__object(RENDERBUFFER, id);
	}
}
#elseif (js && html5)
typedef GLRenderbuffer = js.html.webgl.Renderbuffer;
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime.graphics.opengl.GL;

@:forward(id)
abstract GLRenderbuffer(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLRenderbuffer
	{
		return GLObject.fromInt(RENDERBUFFER, id);
	}
}
#elseif (lime_webgl && !doc_gen)
typedef GLRenderbuffer = js.html.webgl.Renderbuffer;
#else
typedef GLRenderbuffer = Dynamic;
#end
#end
#end
