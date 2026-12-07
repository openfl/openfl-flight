package lime.graphics.opengl;

#if (js && html5)
import lime.graphics.WebGLRenderContext;

@:forward()
abstract GLProgram(js.html.webgl.Program) from js.html.webgl.Program to js.html.webgl.Program
{
	public static function fromSources(gl:WebGLRenderContext, vertexSource:String, fragmentSource:String):GLProgram
	{
		var vertexShader = GLShader.fromSource(gl, vertexSource, gl.VERTEX_SHADER);
		var fragmentShader = GLShader.fromSource(gl, fragmentSource, gl.FRAGMENT_SHADER);

		var program = gl.createProgram();
		gl.attachShader(program, vertexShader);
		gl.attachShader(program, fragmentShader);
		gl.linkProgram(program);

		if (gl.getProgramParameter(program, GL.LINK_STATUS) == 0)
		{
			var message = "Unable to initialize the shader program";
			message += "\n" + gl.getProgramInfoLog(program);
			trace(message);
		}

		return program;
	}
}
#end
