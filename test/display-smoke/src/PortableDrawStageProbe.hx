import flight.esm.Signals;
import js.Browser;
import js.html.webgl.RenderingContext;
import js.lib.Uint8Array;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Sprite;
import openfl.geom.Matrix;

/**
	Renders every PortableDrawProbe tree on one browser WebGL Stage and prints
	each case's presented pixels in the same format, so on-screen rendering
	can be compared with BitmapData.draw of the same tree.
**/
@:access(PortableDrawProbe)
class PortableDrawStageProbe
{
	// Cases sit side by side. The gap keeps filter edges out of the neighboring cell.
	static final PITCH = PortableDrawProbe.WIDTH + 16;

	static function main():Void
	{
		final cases = PortableDrawProbe.cases();
		final width = PortableDrawProbe.WIDTH;
		final height = PortableDrawProbe.HEIGHT;
		final app = new Application();
		final host = Browser.document.createDivElement();
		Browser.document.body.appendChild(host);
		final window = app.createWindow({width: PITCH * cases.length, height: height, element: host, renderer: "webgl",
			context: {background: PortableDrawProbe.BACKGROUND & 0xFFFFFF}});
		final gl:RenderingContext = (@:privateAccess window.__webWindow).frame.context;
		if (gl == null) throw "The Stage did not create a WebGL context.";
		for (index in 0...cases.length)
		{
			final holder = new Sprite();
			final matrix:Matrix = cases[index].matrix.clone();
			matrix.translate(index * PITCH, 0);
			holder.transform.matrix = matrix;
			holder.addChild(cases[index].source());
			Lib.current.addChild(holder);
		}
		var done = false;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			if (done) return;
			done = true;
			final stride = PITCH * cases.length;
			final sample = new Uint8Array(stride * height * 4);
			gl.readPixels(0, gl.drawingBufferHeight - height, stride, height, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, sample);
			for (index in 0...cases.length)
			{
				final pixels = new StringBuf();
				for (y in 0...height)
					for (x in 0...width)
					{
						// WebGL rows start at the bottom of the buffer.
						final offset = ((height - 1 - y) * stride + index * PITCH + x) * 4;
						pixels.add(StringTools.hex((0xFF << 24) | (sample[offset] << 16) | (sample[offset + 1] << 8) | sample[offset + 2], 8));
					}
				PortableDrawProbe.log('DRAW ${cases[index].name} ${pixels.toString()}');
			}
			PortableDrawProbe.log("DONE PortableDrawStageProbe");
		});
	}
}
