import haxe.io.Bytes;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectShader;
import openfl.display.OpenGLRenderer;
import openfl.display.Sprite;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;
import openfl.geom.Rectangle;

class NativeRenderShaderProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL native render shader",
			width: 96,
			height: 64,
			parameters: {},
			context: {hardware: true}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: "sdl"
			#end
		});
		window.stage.color = 0x14283C;
		final group = new Sprite();
		group.x = 13;
		group.y = 7;
		group.transform.colorTransform = new ColorTransform(1, 1, 1, 1, 13);
		window.stage.addChild(group);
		final target = new Sprite();
		target.x = 5;
		target.y = 9;
		group.addChild(target);
		final shader = new NativeRenderTintShader();
		shader.data.tint.value = [1.0, 0.5, 0.25];
		final bitmap = new BitmapData(4, 4, false, 0x2060C0);
		bitmap.fillRect(new Rectangle(2, 0, 2, 4), 0x80A030);
		var draws = 0;
		target.addEventListener(RenderEvent.RENDER_OPENGL, event -> {
			final renderer = cast(event.renderer, OpenGLRenderer);
			final gl = renderer.gl;
			gl.viewport(0, 0, 8, 8);
			renderer.setViewport();
			#if harness_capture
			final vao = lime.graphics.opengl.GL.createVertexArray();
			lime.graphics.opengl.GL.bindVertexArray(vao);
			#else
			final vao = gl.createVertexArray();
			gl.bindVertexArray(vao);
			#end
			renderer.setShader(shader);
			renderer.applyAlpha(0.5);
			renderer.applyColorTransform(event.objectColorTransform);
			renderer.applyBitmapData(bitmap, false, true);
			final projection = renderer.getMatrix(event.objectMatrix);
			if (projection == null) throw "The native shader has no viewport projection.";
			final matrix:Array<Float> = [for (index in 0...16) projection[index]];
			renderer.applyMatrix(matrix);
			renderer.updateShader();
			#if harness_capture
			// The stock renderer applies its queued texture on the next GL flush.
			renderer.updateShader();
			#end
			final position = shader.data.openfl_Position.index;
			final uv = shader.data.openfl_TextureCoord.index;
			if (shader.glProgram == null || position < 0 || uv < 0) throw "The shader's GL program and attributes were not available.";

			final vertices = gl.createBuffer();
			final elements = gl.createBuffer();
			final geometry:Array<Float> = [0, 0, 0, 0, 16, 0, 2, 0, 0, 12, 0, 1, 16, 12, 2, 1];
			final indices = [0, 1, 2, 2, 1, 3];
			gl.bindBuffer(gl.ARRAY_BUFFER, vertices);
			#if harness_capture
			gl.bufferData(gl.ARRAY_BUFFER, new lime.utils.Float32Array(geometry), gl.STATIC_DRAW);
			#else
			final vertexBytes = Bytes.alloc(geometry.length * 4);
			for (index in 0...geometry.length) vertexBytes.setFloat(index * 4, geometry[index]);
			gl.bufferData(gl.ARRAY_BUFFER, vertexBytes, gl.STATIC_DRAW);
			#end
			gl.vertexAttribPointer(position, 2, gl.FLOAT, false, 16, 0);
			gl.vertexAttribPointer(uv, 2, gl.FLOAT, false, 16, 8);
			gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, elements);
			#if harness_capture
			gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new lime.utils.UInt16Array(indices), gl.STATIC_DRAW);
			#else
			final indexBytes = Bytes.alloc(indices.length * 2);
			for (index in 0...indices.length) indexBytes.setUInt16(index * 2, indices[index]);
			gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, indexBytes, gl.STATIC_DRAW);
			#end
			gl.drawElements(gl.TRIANGLES, indices.length, gl.UNSIGNED_SHORT, 0);
			gl.deleteBuffer(vertices);
			gl.deleteBuffer(elements);
			#if harness_capture
			lime.graphics.opengl.GL.bindVertexArray(null);
			lime.graphics.opengl.GL.deleteVertexArray(vao);
			#else
			gl.bindVertexArray(null);
			gl.deleteVertexArray(vao);
			#end
			if (gl.getError() != gl.NO_ERROR) throw 'OpenGL shader draw failed.';
			if (++draws == 1) Sys.println("OPENFL_RENDER_EVENT_READY");
		});
		app.exec();
	}
}

private class NativeRenderTintShader extends DisplayObjectShader
{
	@:glFragmentSource("#pragma header
		uniform vec3 tint;
		void main() {
			#pragma body
			gl_FragColor.rgb *= tint;
		}")
	public function new()
	{
		super();
	}
}
