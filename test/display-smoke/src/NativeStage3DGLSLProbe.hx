import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.geom.Matrix3D;

class NativeStage3DGLSLProbe
{
	static function main():Void
	{
		final app = new Application();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final window = app.createWindow(cast {width: 64, height: 48, storageRoot: Sys.args()[0], flightBackend: backend});
		final layer = window.stage.stage3Ds[0];
		var finished = false;
		layer.addEventListener(ErrorEvent.ERROR, (event:ErrorEvent) -> throw event.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			exercise(layer.context3D);
			finished = true;
			window.close();
		});
		layer.requestContext3D();
		if (app.exec() != 0 || !finished) throw "The authored Stage3D GLSL probe did not finish.";
		Sys.println("PASS authored Stage3D GLSL reflection, replacement and pixels on " + backend);
	}

	static function exercise(context:Context3D):Void
	{
		final vertex = "attribute vec4 unused;
			attribute vec4 openfl_Position;
			attribute vec4 paint;
			uniform vec4 offset[2];
			uniform mat4 transform;
			uniform vec4 gone;
			varying vec4 color;
			void ignored() { gl_Position = gone + unused; }
			void main() { gl_Position = transform * openfl_Position + offset[1]; color = paint; }";
		final fragment = "varying vec4 color;
			uniform vec4 tint;
			uniform sampler2D image;
			void main() { gl_FragColor = color * texture2D(image, vec2(0.5)) + tint; }";
		final program = context.createProgram(GLSL);
		final pixels = new BitmapData(32, 32, true, 0);
		context.configureBackBuffer(32, 32, 0, false);
		final vertices = context.createVertexBuffer(3, 8);
		vertices.uploadFromVector(Vector.ofArray([
			-1., -1., 0., 1., 1., 0., 0.5, 1.,
			3., -1., 0., 1., 1., 0., 0.5, 1.,
			-1., 3., 0., 1., 1., 0., 0.5, 1.
		]), 0, 3);
		final indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		final texture = context.createTexture(1, 1, BGRA, false);
		final white = new BitmapData(1, 1, false, 0xFFFFFF);
		texture.uploadFromBitmapData(white);
		white.dispose();
		context.setTextureAt(0, texture);
		function paint(position:Int, color:Int):Void
		{
			context.clear(0, 1, 0);
			context.setProgram(program);
			final transform = program.getConstantIndex("transform");
			if (transform >= 0) context.setProgramConstantsFromMatrix(VERTEX, transform, new Matrix3D());
			context.setVertexBufferAt(position, vertices);
			context.setVertexBufferAt(color, vertices, 4);
			context.drawTriangles(indices);
			context.drawToBitmapData(pixels);
			if (pixels.getPixel32(16, 16) != 0xFFFF0080) throw "The linked GLSL program did not produce the expected color.";
		}
		function reject(source:String):Void
		{
			var rejected = false;
			try program.uploadSources(vertex, source) catch (_:Dynamic) rejected = true;
			if (!rejected) throw "An invalid GLSL replacement linked.";
		}
		program.uploadSources(vertex, fragment);
		final position = program.getAttributeIndex("openfl_Position");
		final color = program.getAttributeIndex("paint");
		final offset = program.getConstantIndex("offset");
		if (position != 0 || color <= 0 || program.getAttributeIndex("unused") != -1 || offset < 0 || program.getConstantIndex("tint") < 0
			|| program.getConstantIndex("transform") < 0
			|| program.getConstantIndex("gone") != -1 || program.getConstantIndex("image") != -1 || program.getConstantIndex("offset[1]") != -1)
			throw "Unexpected legacy GLSL reflection.";
		reject("invalid shader");
		reject("varying vec3 color; void main() { gl_FragColor = vec4(color, 1.0); }");
		reject("varying vec4 color; uniform int offset; void main() { gl_FragColor = color + vec4(float(offset)); }");
		if (program.getConstantIndex("offset") != offset) throw "A failed replacement overwrote the linked reflection.";
		paint(position, color);

		program.uploadSources("#version 330 core
			layout(location = 5) in vec4 position;
			layout(location = 3) in vec4 paint;
			out vec4 color;
			void main() { gl_Position = position; color = paint; }", "#version 330 core
			in vec4 color;
			layout(location = 0) out vec4 outputColor;
			void main() { outputColor = color; }");
		if (program.getAttributeIndex("position") != 5 || program.getAttributeIndex("paint") != 3 || program.getConstantIndex("offset") != -1)
			throw "Modern GLSL reflection did not replace the old program or preserve explicit locations.";
		paint(5, 3);
		program.dispose();
		program.dispose();
		if (program.getAttributeIndex("position") != -1) throw "Disposed GLSL retained reflection.";
		pixels.dispose();
		texture.dispose();
		indices.dispose();
		vertices.dispose();
	}
}
