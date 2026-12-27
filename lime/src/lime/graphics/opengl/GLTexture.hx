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
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime.graphics.opengl.GL;

@:forward(id)
abstract GLTexture(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLTexture
	{
		return GLObject.fromInt(TEXTURE, id);
	}
}
#elseif (lime_webgl && !doc_gen)
typedef GLTexture = js.html.webgl.Texture;
#else
typedef GLTexture = Dynamic;
#end
#end
#end
