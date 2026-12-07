package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.opengl.GL.GLObject;

@:forward(id)
abstract GLTexture(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLTexture
	{
		return GL.__object(TEXTURE, id);
	}
}
#elseif (js && html5)
typedef GLTexture = js.html.webgl.Texture;
#end
