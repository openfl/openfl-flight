import flight.esm.Bitmap;
import flight.esm.Node;
import flight.esm.Scene2D;
import flight.esm.Shape;
import flight.esm.Signals;
import flight.esm.Texture;
import js.Browser;
import js.html.webgl.WebGL2RenderingContext as GL;
import js.lib.Uint8Array;
import openfl.display._internal.FlightWebWindow;
import openfl.geom.Point;
import openfl.utils.ByteArray;

class BrowserFlightSmoke
{
	static function main():Void
	{
		ByteArray.loadFromFile("./assets/message.txt")
			.onComplete(bytes -> {
				final result = bytes.readUTFBytes(bytes.length);
				if (result != "OpenFL on Flight\n" || new Point(3, 4).length != 5) throw "Unexpected app result";
				final canvas = Browser.document.createCanvasElement();
				Browser.document.body.appendChild(canvas);
				final host = new FlightWebWindow(canvas, 96, 64, 1);
				host.start(_ -> {
					if (Browser.document.body.hasAttribute("data-flight-app")) return;
					checkBrowserFrame(host);
					Browser.document.body.appendChild(Browser.document.createTextNode(result));
					checkBrowserPointer(host);
				}, 60);
			})
			.onError(error -> {
				Browser.document.body.textContent = Std.string(error);
			});
	}

	static function checkBrowserFrame(host:FlightWebWindow):Void
	{
		final frame = host.frame;
		final gl = frame.context;
		final scene = Scene2D.createScene2D();
		final shape = Shape.createShape();
		Shape.appendShapeBeginFill(shape, 0x18D040FF, 1.0);
		Shape.appendShapeRectangle(shape, 8, 8, 28, 24);
		Shape.appendShapeEndFill(shape);
		Node.addNodeChild(cast scene.root, cast shape);
		final sprite = Scene2D.createSprite();
		sprite.x = 52;
		sprite.y = 40;
		sprite.data.texture = Texture.createTexture2D({source: Bitmap.createBitmap(12, 12, 0x3060F0FF)});
		Node.addNodeChild(cast scene.root, cast sprite);

		frame.render(scene.root, 0x102030, () -> {
			gl.enable(GL.SCISSOR_TEST);
			gl.scissor(24, 32, 32, 24);
			gl.clearColor(0.75, 0.25, 0.5, 1.0);
			gl.clear(GL.COLOR_BUFFER_BIT);
			gl.disable(GL.SCISSOR_TEST);
		});
		checkPixel(gl, 12, 12, 0x18D040);
		checkPixel(gl, 28, 12, 0x18D040);
		checkPixel(gl, 44, 12, 0xBF4080);
		checkPixel(gl, 58, 46, 0x3060F0);
		checkPixel(gl, 75, 49, 0x102030);

		host.resize(120, 80);
		frame.render(scene.root, 0x102030);
		checkPixel(gl, 28, 12, 0x18D040);
		checkPixel(gl, 44, 12, 0x102030);
		checkPixel(gl, 58, 46, 0x3060F0);
		checkPixel(gl, 115, 75, 0x102030);
	}

	static function checkPixel(gl:GL, x:Int, y:Int, color:Int):Void
	{
		final pixels = new Uint8Array(4);
		gl.readPixels(x, gl.drawingBufferHeight - 1 - y, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, pixels);
		final actual = (pixels[0] << 16) | (pixels[1] << 8) | pixels[2];
		if (Math.abs(pixels[0] - ((color >> 16) & 255)) > 1 || Math.abs(pixels[1] - ((color >> 8) & 255)) > 1
			|| Math.abs(pixels[2] - (color & 255)) > 1 || pixels[3] != 255)
		{
			throw 'Pixel ($x, $y) was ${StringTools.hex(actual, 6)}, expected ${StringTools.hex(color, 6)}';
		}
	}

	static function checkBrowserPointer(host:FlightWebWindow):Void
	{
		Signals.connectSignal(host.input.onPointerDown, event -> {
			final bounds = host.canvas.getBoundingClientRect();
			if (event.pointerType == "mouse" && event.button == 0 && event.x - bounds.left == 28 && event.y - bounds.top == 12)
			{
				if (!host.close() || host.frame.context != null) throw "Flight browser window did not release its frame.";
				Browser.document.body.setAttribute("data-flight-app", "pass");
			}
		});
		Browser.document.body.setAttribute("data-flight-app", "ready");
	}
}
