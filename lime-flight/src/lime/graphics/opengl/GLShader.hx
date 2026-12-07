package lime.graphics.opengl;

#if (js && html5)
import lime.graphics.WebGLRenderContext;

@:forward()
abstract GLShader(js.html.webgl.Shader) from js.html.webgl.Shader to js.html.webgl.Shader
{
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
