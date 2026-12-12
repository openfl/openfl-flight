import js.Browser;
import js.html.InputElement;
import js.html.InputEvent;
import js.html.KeyboardEvent;
import js.html.PointerEvent;
import lime.app.Application;
import lime.graphics.opengl.GL;
import lime.math.Rectangle;

class LimeStandaloneWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final document = Browser.document;
		final container = document.createDivElement();
		document.body.appendChild(container);
		final window = app.createWindow({element: container, width: 160, height: 100, context: {hardware: false}, title: "Lime standalone"});
		final canvas:js.html.CanvasElement = cast container.firstElementChild;
		if (canvas == null || canvas.width != 160 || canvas.height != 100 || app.window != window || document.title != "Lime standalone")
			throw "The standalone Lime window did not attach its canvas.";
		if (window.element != container || window.x != 0 || window.y != 0) throw "The Lime window did not retain its element and initial position.";
		if (window.stage != null) throw "A standalone Lime window acquired a Stage.";
		window.cursor = CROSSHAIR;
		if (container.style.cursor != "crosshair" || window.cursor != CROSSHAIR) throw "Lime did not apply the browser crosshair.";
		window.cursor = null;
		if (container.style.cursor != "none" || window.cursor != null) throw "Lime did not hide the browser cursor.";
		window.cursor = WAIT_ARROW;
		if (container.style.cursor != "wait" || window.cursor != WAIT_ARROW) throw "Lime did not apply the browser wait cursor.";
		window.opacity = 0.5;
		if (window.opacity != 1.0) throw "The browser window opacity differs from Lime's default.";
		var alertMessage:String = null;
		final browserAlert = Browser.window.alert;
		untyped Browser.window.alert = (message:String) -> alertMessage = message;
		window.alert("Browser alert", "Ignored by browser");
		window.alert();
		untyped Browser.window.alert = browserAlert;
		if (alertMessage != "Browser alert") throw "Lime did not deliver the browser alert.";
		window.move(12, 34);
		window.x = 23;
		window.y = 45;
		if (window.x != 23 || window.y != 45 || canvas.style.left != "" || canvas.style.top != "")
			throw "Lime's browser position did not remain logical.";
		if (window.context.type != CANVAS || window.context.canvas2D == null || window.context.window != window)
			throw "The standalone window has no owned Canvas2D context.";

		final borrowedCanvas = document.createCanvasElement();
		document.body.appendChild(borrowedCanvas);
		final borrowed = app.createWindow({element: borrowedCanvas, width: 40, height: 20, context: {type: WEBGL}});
		if (borrowed.id == window.id || borrowed.context.type != WEBGL || borrowed.context.webgl == null || borrowed.context.window != borrowed)
			throw "The second standalone window did not obtain a distinct WebGL context.";
		var duplicateCanvasRejected = false;
		try app.createWindow({element: borrowedCanvas}) catch (_:haxe.Exception) duplicateCanvasRejected = true;
		if (!duplicateCanvasRejected) throw "Two Flight input sources attached to one canvas.";
		final webgl1 = app.createWindow({width: 40, height: 20, context: {type: WEBGL, version: "1"}});
		if (GL.version != 2 || webgl1.context.webgl == null || webgl1.context.webgl2 != null || webgl1.context.version != "1")
			throw "Lime did not distinguish WebGL 1 and WebGL 2 contexts.";
		borrowed.close();
		if (GL.version != 1 || GL.getParameter(GL.MAX_TEXTURE_SIZE) < 2048)
			throw "Lime GL did not select the remaining WebGL 1 context.";
		webgl1.close();
		if (GL.context != null) throw "Lime GL retained a closed WebGL context.";
		if (borrowedCanvas.parentNode != document.body || app.windows.length != 1)
			throw "Closing the second window removed the caller's canvas or the primary window.";

		window.resize(128, 80);
		if (canvas.width != 128 || canvas.height != 80) throw "Lime did not resize the canvas.";
		window.borderless = true;
		window.resizable = true;
		window.setMinSize(120, 70);
		window.setMaxSize(132, 84);
		window.maxWidth = 130;
		window.resize(150, 100);
		if (canvas.width != 130 || canvas.height != 84 || window.minWidth != 120 || !window.borderless || !window.resizable)
			throw "Lime did not apply the browser maximum without changing the minimum.";
		window.resize(50, 50);
		if (canvas.width != 120 || canvas.height != 70) throw "Lime did not apply the browser minimum.";
		window.resize(128, 80);
		var keys = 0;
		window.onKeyDown.add((key, modifier) -> {
			if (key != A || modifier & lime.ui.KeyModifier.CTRL == 0) throw "Unexpected normalized Lime keyboard event.";
			keys++;
			window.onKeyDown.cancel();
		});
		if (canvas.dispatchEvent(new KeyboardEvent("keydown", {key: "a", code: "KeyA", keyCode: 65, ctrlKey: true, cancelable: true})))
			throw "The standalone window did not cancel the browser key default.";
		var pointerEvents = 0;
		window.onMouseDown.add((x, y, button) -> {
			if (x != 15 || y != 20 || button != LEFT) throw "Unexpected standalone pointer position.";
			pointerEvents++;
		});
		final bounds = canvas.getBoundingClientRect();
		canvas.dispatchEvent(new PointerEvent("pointerdown", {pointerType: "mouse", pointerId: 1, clientX: Std.int(bounds.left) + 15,
			clientY: Std.int(bounds.top) + 20, button: 0, buttons: 1}));
		var committed = "";
		window.onTextInput.add(text -> committed += text);
		canvas.focus();
		window.setTextInputRect(new Rectangle(5, 9, 12, 14));
		window.textInputEnabled = true;
		final editor:InputElement = cast document.activeElement;
		if (editor.tagName != "INPUT" || editor.style.width != "12px") throw "Lime did not attach its shared text editor.";
		editor.dispatchEvent(new InputEvent("beforeinput", cast {inputType: "insertText", data: "é", bubbles: true}));
		window.textInputEnabled = false;

		var updates = 0;
		var renders = 0;
		app.onUpdate.add(_ -> updates++);
		window.onRender.add(context -> {
			if (context != window.context) throw "The standalone render callback received a different context.";
			final ctx = context.canvas2D;
			ctx.fillStyle = "#204060";
			ctx.fillRect(0, 0, 16, 16);
			final pixel = ctx.getImageData(2, 2, 1, 1).data;
			if (pixel[0] != 32 || pixel[1] != 64 || pixel[2] != 96 || pixel[3] != 255)
				throw "The standalone render callback did not draw to the visible context.";
			final capture = window.readPixels(new Rectangle(-2, 1, 8, 5));
			if (capture == null || capture.width != 6 || capture.height != 5 || capture.getPixel32(2, 2, RGBA32) != 0x204060FF)
				throw "Lime did not capture the clipped browser framebuffer.";
			renders++;
			window.close();
		});
		app.onExit.add(code -> {
			if (code != 0 || updates != 1 || renders != 1 || keys != 1 || pointerEvents != 1 || committed != "é")
				throw "Unexpected standalone window lifecycle or input.";
			if (app.window != null || canvas.parentNode != null || editor.parentNode != null)
				throw "The standalone window leaked resources when closed from onRender.";
			document.body.dataset.flightApp = "pass";
		});
		if (renders != 0 || app.exec() != 0 || app.exec() != 0) throw "Unexpected standalone application startup.";
	}
}
