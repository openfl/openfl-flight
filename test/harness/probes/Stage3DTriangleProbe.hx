import lime.graphics.WebGLRenderContext;
import lime.utils.UInt8Array;
import openfl.Vector;
import openfl.display3D.Context3D;
import openfl.geom.Matrix3D;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;

class Stage3DTriangleProbe #if !js extends lime.app.Application #end {
	#if js
	static function main():Void {
		var canvas = js.Browser.document.createCanvasElement();
		canvas.width = canvas.height = 64;
		js.Browser.document.body.appendChild(canvas);
		try {
			draw(cast canvas.getContextWebGL());
			js.Browser.document.body.setAttribute("data-result", "pass");
		} catch (error:Dynamic) {
			js.Browser.document.body.setAttribute("data-result", Std.string(error));
			throw error;
		}
	}
	#else
	public override function render(context:lime.graphics.RenderContext):Void {
		draw(context.webgl);
		Sys.exit(0);
	}
	#end

	public static function draw(gl:WebGLRenderContext):Void {
		if (gl == null) throw "GL context unavailable";
		var context = @:privateAccess new Context3D(null);
		@:privateAccess context.__attachGL(gl);
		context.configureBackBuffer(64, 64, 0, false);
		context.setColorMask(false, false, false, false);
		context.clear(0, 0, 0, 1);
		var writeMask:Array<Bool> = gl.getParameter(gl.COLOR_WRITEMASK);
		if (writeMask[0] || writeMask[1] || writeMask[2] || writeMask[3]) throw "Clear changed the write mask";
		context.setColorMask(true, true, true, true);
		context.setBlendFactors(ONE, ZERO);
		context.setDepthTest(false, ALWAYS);
		context.setCulling(BACK);
		context.setScissorRectangle(new Rectangle(16, 16, 32, 32));

		var assembler = new AGALMiniAssembler();
		var program = assembler.assemble2(context, 1, "m44 op, va0, vc0\nmov v0, va1", "mul oc, v0, fc0");
		context.setProgramConstantsFromMatrix(VERTEX, 0, new Matrix3D());
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1.0, 0.0, 0.0, 1.0]));
		context.setProgram(program);
		var vertices = context.createVertexBuffer(3, 8);
		vertices.uploadFromVector(Vector.ofArray([
			-0.7, -0.7, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0,
			0.7, -0.7, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0,
			0.0, 0.7, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0
		]), 0, 3);
		context.setVertexBufferAt(0, vertices, 0);
		context.setVertexBufferAt(1, vertices, 4);
		var indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		context.drawTriangles(indices);
		context.present();

		var pixel = new UInt8Array(4);
		gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if (pixel[0] < 250 || pixel[1] > 5 || pixel[2] > 5 || pixel[3] < 250)
			throw 'Expected a red triangle, read [${pixel[0]}, ${pixel[1]}, ${pixel[2]}, ${pixel[3]}]';
		gl.readPixels(1, 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		if ((pixel[0] | pixel[1] | pixel[2]) > 5)
			throw "Expected a black pixel outside the triangle";
		if (gl.getError() != gl.NO_ERROR) throw "Context3D reported a GL error";

		context.setScissorRectangle(null);
		context.setCulling(NONE);
		context.setVertexBufferAt(0, null);
		context.setVertexBufferAt(1, null);
		context.setProgram(null);
		indices.dispose();
		vertices.dispose();
		program.dispose();
		context.dispose();
		trace("AGAL Context3D triangle rendered");
	}
}
