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
#end
