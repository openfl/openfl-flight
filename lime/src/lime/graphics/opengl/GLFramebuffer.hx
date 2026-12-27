package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLFramebuffer(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLFramebuffer
	{
		return GL.__object(FRAMEBUFFER, id);
	}
}
#elseif (js && html5)
typedef GLFramebuffer = js.html.webgl.Framebuffer;
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime.graphics.opengl.GL;

@:forward(id)
abstract GLFramebuffer(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLFramebuffer
	{
		return GLObject.fromInt(FRAMEBUFFER, id);
	}
}
#elseif (lime_webgl && !doc_gen)
typedef GLFramebuffer = js.html.webgl.Framebuffer;
#else
typedef GLFramebuffer = Dynamic;
#end
#end
#end
