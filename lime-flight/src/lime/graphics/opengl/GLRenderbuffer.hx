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
#end
