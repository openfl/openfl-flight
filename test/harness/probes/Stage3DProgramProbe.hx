#if (js && html5)
import js.html.webgl.WebGL2RenderingContext as RenderGL;
#else
import lime.graphics.OpenGLRenderContext as RenderGL;
#end
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLProgram;
import openfl.display.Application;
import openfl.display3D.Context3D;

class Stage3DProgramProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		lime.utils.Log.throwErrors = true;
		#else
		final lime = new lime.app.Application();
		#end
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final render = #if harness_capture window.context #else lime.window.context #end;
		final gl:RenderGL = #if (js && html5) cast render.webgl2 #else render #end;
		final context = @:privateAccess new Context3D(window.stage);
		#if (!harness_capture && openfl_flight_native_host)
		final native = @:privateAccess window.__openDesktopGl();
		@:privateAccess context.__attachGL(native, native);
		#elseif !harness_capture
		@:privateAccess context.__attachGL(gl, gl);
		#end
		final program = context.createProgram(GLSL);
		check((@:privateAccess program.__glProgram) == null && program.getAttributeIndex("openfl_Position") == -1
			&& program.getConstantIndex("offset") == -1, "An unuploaded program must have no GL name or reflection.");
		final vertex = #if !harness_capture "attribute vec2 unused;\n" + #end "attribute vec2 other;
			attribute vec2 openfl_Position;
			uniform vec4 offset[2];
			uniform vec2 gone;
			varying vec2 v;
			void main() {
				v = other;
				gl_Position = vec4(openfl_Position, 0.0, 1.0) + offset[0] + offset[1];
			}";
		final fragment = "varying vec2 v;
			uniform sampler2D tex;
			uniform vec4 color;
			void main() {
				gl_FragColor = color + texture2D(tex, v) * 0.5;
			}";
		program.uploadSources(vertex, fragment);
		final id:GLProgram = @:privateAccess program.__glProgram;
		check(id != null && gl.isProgram(id), "Expected a linked shader program.");
		check(program.getAttributeIndex("openfl_Position") == 0 && program.getAttributeIndex("other") == gl.getAttribLocation(id, "other")
			&& program.getAttributeIndex("unused") == -1, "Attribute reflection must preserve the reserved position slot and active inputs.");
		final offset:Dynamic = program.getConstantIndex("offset");
		#if js
		check(offset != null && offset != -1 && (program.getConstantIndex("gone") : Dynamic) == null,
			"WebGL must reflect a live uniform location and a null optimized-out location.");
		#else
		check(offset == gl.getUniformLocation(id, "offset") && program.getConstantIndex("gone") == -1,
			"Native GL must reflect the driver location and the missing-location sentinel.");
		#end
		check(program.getConstantIndex("absent") == -1 && program.getConstantIndex("tex") == -1 && program.getConstantIndex("offset[0]") == -1,
			"Constant lookup must use declared names and exclude samplers.");
		#if !harness_capture
		check(gl.getAttachedShaders(id).length == 0, "A linked program must release its temporary shaders.");
		#end
		var linkRejected = false;
		try program.uploadSources(vertex, "varying vec3 v; void main() {gl_FragColor = vec4(v, 1.0);}") catch (_:Dynamic) linkRejected = true;
		check(linkRejected, "The driver must reject incompatible varyings.");
		#if !harness_capture
		check((@:privateAccess program.__glProgram) == id && gl.isProgram(id) && program.getAttributeIndex("openfl_Position") == 0,
			"A failed replacement must preserve the working program and its reflection.");
		var compileRejected = false;
		try program.uploadSources(vertex, "invalid shader") catch (_:Dynamic) compileRejected = true;
		check(compileRejected && (@:privateAccess program.__glProgram) == id, "A failed compile must preserve the working program.");
		#end
		program.dispose();
		program.dispose();
		#if !harness_capture
		check(!gl.isProgram(id) && program.getAttributeIndex("openfl_Position") == -1 && gl.getError() == GL.NO_ERROR,
			"Repeated disposal must release the program and clear its reflection without a GL error.");
		#end
		#if js
		js.Browser.document.body.dataset.stage3dProgram = "pass";
		#else
		Sys.println("PASS Stage3D program reflection and lifetime");
		#end
		window.close();
	}

	static function check(value:Bool, message:String):Void
	{
		if (!value) throw message;
	}
}
