package lime.graphics.opengl;

#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
import lime.graphics.WebGLRenderContext;
#if openfl_flight_native_host
import lime.graphics.opengl.GL.GLObject;
#end

#if (openfl_flight_native_host && (hl || cpp))
@:forward(id, refs)
abstract GLProgram(GLObject) from GLObject to GLObject
{
	@:from private static function fromInt(id:Int):GLProgram
	{
		return GL.__object(PROGRAM, id);
	}
#else
@:forward()
abstract GLProgram(js.html.webgl.Program) from js.html.webgl.Program to js.html.webgl.Program
{
#end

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
