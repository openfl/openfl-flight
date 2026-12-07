package lime.graphics.opengl;

#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
import lime.graphics.WebGLRenderContext;
#if openfl_flight_native_host
import lime.graphics.opengl.GL.GLObject;
#end

#if (openfl_flight_native_host && (hl || cpp))
@:forward(id)
abstract GLShader(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLShader
	{
		return GL.__object(SHADER, id);
	}
#else
@:forward()
abstract GLShader(js.html.webgl.Shader) from js.html.webgl.Shader to js.html.webgl.Shader
{
#end

	public static function fromSource(gl:WebGLRenderContext, source:String, type:Int):GLShader
	{
		var shader = gl.createShader(type);
		gl.shaderSource(shader, source);
		gl.compileShader(shader);
		var shaderInfoLog = gl.getShaderInfoLog(shader);
		var compileStatus = gl.getShaderParameter(shader, gl.COMPILE_STATUS);

		if (compileStatus == 0 || (shaderInfoLog != null && shaderInfoLog != ""))
		{
			var message;

			if (compileStatus == 0) message = "Error ";
			else
				message = "Info ";

			if (type == gl.VERTEX_SHADER) message = "compiling vertex shader";
			else if (type == gl.FRAGMENT_SHADER) message = "compiling fragment shader";
			else
				message = "compiling unknown shader type";

			message += "\n" + shaderInfoLog;

			if (compileStatus == 0) trace(message);
			else if (shaderInfoLog != null) trace(message);
		}

		return shader;
	}
}
#end
