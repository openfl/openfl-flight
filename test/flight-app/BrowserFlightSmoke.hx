import flight.esm.Bitmap;
import flight.esm.Node;
import flight.esm.Scene2D;
import flight.esm.Shape;
import flight.esm.signals.Contract as Signals;
import lime._internal.flight.WebInput;
import flight.esm.Texture;
import js.Browser;
import js.html.KeyboardEvent;
import js.html.PointerEvent;
import js.html.WheelEvent;
import js.html.webgl.WebGL2RenderingContext as GL;
import js.lib.Uint8Array;
import openfl.display._internal.FlightWebTextInput;
import openfl.display._internal.FlightWebWindow;
import openfl.geom.Point;
import openfl.ui.Keyboard;
import openfl.ui.KeyLocation;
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
					checkBrowserKeyboard(host);
					checkSharedInput(host);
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
		Shape.appendShapeBeginFill(shape, 0x18D040FF);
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

	static function checkSharedInput(host:FlightWebWindow):Void
	{
		final input = WebInput.forCanvas(host.canvas);
		if (input != host.input) throw "The canvas did not publish its shared input source.";
		final focus:Array<Bool> = [];
		final peerFocus:Array<Bool> = [];
		final stopFocus = input.events.subscribeFocus(value -> { focus.push(value); });
		input.events.subscribeFocus(value -> { peerFocus.push(value); });
		host.canvas.tabIndex = 0;
		host.canvas.focus();
		stopFocus();
		host.canvas.blur();
		if (focus.join(",") != "true" || peerFocus.join(",") != "true,false")
			throw 'Unexpected browser focus transitions $focus and $peerFocus';

		final signal = input.manager.onPointerDown;
		final first:Array<Float> = [];
		final second:Array<Float> = [];
		final subscription = Signals.connectSignal(signal, event -> {
			first.push(event.x);
		});
		final peer = Signals.connectSignal(signal, event -> {
			second.push(event.x);
		});
		host.canvas.dispatchEvent(new PointerEvent("pointerdown", {pointerType: "mouse", clientX: 12}));
		Signals.disconnectSignal(signal, subscription);
		host.canvas.dispatchEvent(new PointerEvent("pointerdown", {pointerType: "mouse", clientX: 13}));
		Signals.disconnectSignal(signal, peer);
		// Flight gives pointer positions local to the canvas, which is at the page's offset and unscaled
		final left = host.canvas.getBoundingClientRect().left;
		if (first.join(",") != '${12 - left}' || second.join(",") != '${12 - left},${13 - left}')
			throw 'Unexpected browser pointer delivery $first and $second';

		final wheel = input.manager.onWheel;
		var delta = 0.0;
		Signals.connectSignal(wheel, _ -> input.cancelWheelDefault());
		Signals.connectSignal(wheel, event -> { delta = event.deltaY; });
		final scroll = new WheelEvent("wheel", {deltaY: 7, cancelable: true});
		if (host.canvas.dispatchEvent(scroll) || !scroll.defaultPrevented || delta != 7) throw "Shared wheel event or cancellation was lost.";
	}

	static function checkBrowserPointer(host:FlightWebWindow):Void
	{
		final closed:Array<String> = [];
		host.canvas.focus();
		host.input.events.subscribeFocus(focused -> { if (!focused) closed.push("blur"); });
		host.input.events.subscribeClose(() -> closed.push("left"));
		host.input.events.subscribeClose(() -> closed.push("right"));
		Signals.connectSignal(host.input.manager.onPointerDown, event -> {
			// Flight gives pointer positions local to the canvas
			if (event.pointerType == "mouse" && event.button == 0 && event.x == 28 && event.y == 12)
			{
				if (!host.close() || host.frame.context != null) throw "Flight browser window did not release its frame.";
				if (closed.join(",") != "blur,left,right" || WebInput.forCanvas(host.canvas) != null) throw 'Unexpected browser close callbacks $closed';
				Browser.document.body.setAttribute("data-flight-app", "pass");
			}
		});
		Browser.document.body.setAttribute("data-flight-app", "ready");
	}

	static function checkBrowserKeyboard(host:FlightWebWindow):Void
	{
		final keys:Array<{key:Int, character:Int, location:KeyLocation}> = [];
		final text:Array<String> = [];
		final peerKeys:Array<String> = [];
		final signal = host.input.manager.onKeyDown;
		final peer = Signals.connectSignal(signal, event -> { peerKeys.push(event.key); });
		final keyboard = new FlightWebTextInput(host.input, (down, character, key, location, _, _, _, _) -> {
			if (down) keys.push({key: key, character: character, location: location});
			return key == Keyboard.TAB;
		}, value -> {
			text.push(value);
		});

		host.canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "a", code: "KeyQ", keyCode: 65}));
		host.canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "4", code: "Digit4", keyCode: 52}));
		host.canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "2", code: "Numpad2", keyCode: 98, location: 3}));
		host.canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "&", code: "Digit7", keyCode: 55, shiftKey: true}));
		host.canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "F4", code: "F4", keyCode: 115}));
		final tab = new KeyboardEvent("keydown", {key: "Tab", code: "Tab", keyCode: 9, cancelable: true});
		if (host.canvas.dispatchEvent(tab) || !tab.defaultPrevented) throw "OpenFL key cancellation did not reach the browser";
		keyboard.dispose();
		host.canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "a", code: "KeyQ", keyCode: 65}));

		Signals.disconnectSignal(signal, peer);
		if (peerKeys.join(",") != "a,4,2,&,F4,Tab,a") throw 'Unexpected independent browser key delivery $peerKeys';

		final expected = [
			{key: Keyboard.A, character: "a".code, location: KeyLocation.STANDARD},
			{key: Keyboard.NUMBER_4, character: "4".code, location: KeyLocation.STANDARD},
			{key: Keyboard.NUMPAD_2, character: "2".code, location: KeyLocation.NUM_PAD},
			{key: Keyboard.NUMBER_7, character: "&".code, location: KeyLocation.STANDARD},
			{key: Keyboard.F4, character: 0, location: KeyLocation.STANDARD},
			{key: Keyboard.TAB, character: 9, location: KeyLocation.STANDARD}
		];
		if (keys.length != expected.length || text.join("") != "a42&") throw "Unexpected keyboard or text event count";
		for (i in 0...expected.length)
		{
			final event = keys[i];
			final reference = expected[i];
			if (event.key != reference.key || event.character != reference.character || event.location != reference.location)
			{
				throw 'Unexpected keyboard event at index $i';
			}
		}
	}
}
