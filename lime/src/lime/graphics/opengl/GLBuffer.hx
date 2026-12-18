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
#end
