import flight.esm.RenderGl;
import openfl.display3D._internal.Stage3DBuffers;
import openfl.display3D._internal.Stage3DGL.GLContext2;
import openfl.display3D._internal.Stage3DGL.UInt8Array;

class Stage3DBufferProbe {
	static function main():Void {
		try {
			testBuffers();
			js.Browser.document.body.setAttribute("data-stage3d-buffers", "pass");
		} catch (error:Dynamic) {
			js.Browser.document.body.setAttribute("data-stage3d-buffers", Std.string(error));
			throw error;
		}
	}

	private static function testBuffers():Void {
		var canvas = js.Browser.document.createCanvasElement();
		canvas.width = canvas.height = 16;
		var gl:GLContext2 = canvas.getContextWebGL2();
		if (gl == null) throw "WebGL2 is required";
		var state = RenderGl.createGlRenderState(cast gl);
		var buffers = new Stage3DBuffers(state, gl, gl, 16, 16, 4, true);
		if (buffers.front != null) throw "Back buffer became visible before present";

		buffers.draw(function() {
			gl.clearColor(1, 0, 0, 1);
			gl.clear(gl.COLOR_BUFFER_BIT);
		});
		buffers.readBack(function() expectPixel(gl, 255, 0));
		buffers.present();
		var front = buffers.front;
		if (front == null || front.resolveFramebuffer == null || front.sampleCount < 2) throw "Expected a resolved multisample front buffer";

		buffers.draw(function() {
			gl.clearColor(0, 1, 0, 1);
			gl.clear(gl.COLOR_BUFFER_BIT);
		});
		buffers.readBack(function() expectPixel(gl, 0, 255));
		if (buffers.front != front) throw "Drawing changed the presented front buffer";
		gl.bindFramebuffer(gl.FRAMEBUFFER, front.resolveFramebuffer);
		expectPixel(gl, 255, 0);
		gl.bindFramebuffer(gl.FRAMEBUFFER, null);

		buffers.present();
		if (buffers.front == front) throw "Present did not swap the front buffer";
		gl.bindFramebuffer(gl.FRAMEBUFFER, buffers.front.resolveFramebuffer);
		expectPixel(gl, 0, 255);
		gl.bindFramebuffer(gl.FRAMEBUFFER, null);
		buffers.dispose();
		RenderGl.destroyGlRenderState(state);
	}

	private static function expectPixel(gl:GLContext2, red:Int, green:Int):Void {
		var pixel = new UInt8Array(4);
		gl.readPixels(8, 8, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] != red || pixel[1] != green || pixel[2] != 0 || pixel[3] != 255) {
			throw 'Expected [$red, $green, 0, 255], got [${pixel[0]}, ${pixel[1]}, ${pixel[2]}, ${pixel[3]}]';
		}
	}
}
