import flight.esm.Signals;
import js.Browser;
import js.html.webgl.WebGL2RenderingContext as GL;
import js.lib.Uint8Array;
import js.lib.Float32Array;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectShader;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.OpenGLRenderer;
import openfl.display.Sprite;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;

class PublicRenderEventWebSmoke
{
	static function main():Void
	{
		final window = new Application().createWindow({width: 96, height: 64, context: {background: 0x111111}});
		final parent = new Sprite();
		parent.x = 5;
		parent.y = 4;
		parent.transform.colorTransform = new ColorTransform(1, 1, 1, 1, 20);
		Lib.current.addChild(parent);
		final object = rectangle(32, 24, 0x164BDC);
		object.x = 8;
		object.y = 4;
		parent.addChild(object);
		final child = rectangle(6, 6, 0x00FF00);
		child.x = 11;
		child.y = 10;
		object.addChild(child);
		final hidden = new Sprite();
		hidden.visible = false;
		hidden.addEventListener(RenderEvent.RENDER_OPENGL, _ -> throw "Invisible objects cannot render.");
		parent.addChild(hidden);

		var renders = 0;
		function draw(event:RenderEvent):Void
		{
			renders++;
			if (event.target != object || event.objectMatrix.tx != 13 || event.objectMatrix.ty != 8
				|| event.objectColorTransform.redOffset != 20 || !event.allowSmoothing)
				throw "Incorrect custom render event context.";
			final gl:GL = cast cast(event.renderer, OpenGLRenderer).gl;
			gl.enable(GL.SCISSOR_TEST);
			gl.scissor(20, 64 - 26, 10, 8);
			gl.clearColor(1, 0, 0, 1);
			gl.clear(GL.COLOR_BUFFER_BIT);
		}
		object.addEventListener(RenderEvent.RENDER_OPENGL, draw);

		final textured = new Sprite();
		textured.x = 55;
		textured.y = 6;
		parent.addChild(textured);
		final bitmap = new BitmapData(4, 4, false, 0x2060C0);
		final shader = new DisplayObjectShader();
		var vertices:js.html.webgl.Buffer = null;
		textured.addEventListener(RenderEvent.RENDER_OPENGL, event -> {
			final renderer = cast(event.renderer, OpenGLRenderer);
			final gl:GL = cast renderer.gl;
			renderer.setShader(shader);
			renderer.applyAlpha(1);
			renderer.applyColorTransform(event.objectColorTransform);
			renderer.applyBitmapData(bitmap, false);
			renderer.applyMatrix(cast renderer.getMatrix(event.objectMatrix));
			renderer.updateShader();
			if (vertices == null)
			{
				vertices = gl.createBuffer();
				gl.bindBuffer(GL.ARRAY_BUFFER, vertices);
				gl.bufferData(GL.ARRAY_BUFFER, new Float32Array([
					0, 0, 0, 0, 4, 0, 1, 0, 0, 4, 0, 1, 4, 4, 1, 1
				]), GL.STATIC_DRAW);
			}
			else gl.bindBuffer(GL.ARRAY_BUFFER, vertices);
			gl.vertexAttribPointer(shader.data.openfl_Position.index, 2, GL.FLOAT, false, 16, 0);
			gl.vertexAttribPointer(shader.data.openfl_TextureCoord.index, 2, GL.FLOAT, false, 16, 8);
			gl.drawArrays(GL.TRIANGLE_STRIP, 0, 4);
		});

		var frames = 0;
		window.onRender.add(_ -> {
			// lime.graphics.WebGLRenderContext, as stock; the checks read pixels through the browser context it wraps
			final gl:GL = cast window.context.webgl;
			switch (frames++)
			{
				case 0:
					final custom = pixel(gl, 21, 20);
					final over = pixel(gl, 25, 20);
					final shaderPixel = pixel(gl, 61, 11);
					if (shaderPixel[0] != 52 || shaderPixel[1] != 96 || shaderPixel[2] != 192)
						throw "DisplayObjectShader did not render the bitmap with its inherited color transform.";
					if (renders != 1 || custom[0] != 255 || custom[1] != 0 || over[1] != 255)
						throw "Custom drawing must appear above the object and below its children.";
					object.removeEventListener(RenderEvent.RENDER_OPENGL, draw);
				case 1:
					final restored = pixel(gl, 21, 20);
					if (renders != 1 || restored[2] < 200 || restored[0] >= 100 || gl.getError() != GL.NO_ERROR)
						throw "Removing the listener must restore the ordinary display pass.";
					Browser.document.body.dataset.renderEvent = "pass";
				default:
			}
		});
	}

	static function rectangle(width:Int, height:Int, color:Int):Sprite
	{
		final sprite = new Sprite();
		sprite.graphics.beginFill(color);
		sprite.graphics.drawRect(0, 0, width, height);
		sprite.graphics.endFill();
		return sprite;
	}

	static function pixel(gl:GL, x:Int, y:Int):Uint8Array
	{
		final out = new Uint8Array(4);
		gl.readPixels(x, gl.drawingBufferHeight - 1 - y, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, out);
		return out;
	}
}
