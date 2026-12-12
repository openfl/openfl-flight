import lime._internal.backend.flight.ApplicationBootstrap;
import lime.utils.BytePointer;

class SharedLimeBootstrapSmoke
{
	static function main():Void
	{
		final app = new openfl.display.Application();
		final attributes:Dynamic = {width: 64, height: 40};
		#if html5
		final canvas = js.Browser.document.createCanvasElement();
		js.Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		#else
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final metadata = ["company" => "Flight bootstrap probe"];
		app.meta = metadata;
		final window = app.createWindow(attributes);
		final autoBound = lime.app.Application.current;
		if (autoBound == null || autoBound.window == null || autoBound.meta != metadata)
			throw "OpenFL startup did not publish its window and metadata to Lime.";
		final limeApp = ApplicationBootstrap.bind(metadata #if html5, canvas #end);
		final shared = limeApp.window;
		if (autoBound != limeApp || shared.application != limeApp || limeApp.meta != metadata || shared.context != window.context)
			throw "The Lime facade did not bind the existing window and metadata.";
		if (shared.width != 64 || shared.height != 40) throw "The Lime facade returned different window dimensions.";
		if (ApplicationBootstrap.bind(metadata #if html5, canvas #end).window != shared || limeApp.windows.length != 1)
			throw "Binding the same host created a duplicate window.";

		var closeCount = 0;
		var exitCount = 0;
		shared.onClose.add(() -> closeCount++);
		limeApp.onExit.add(code -> {
			if (code != 0 || limeApp.window != null) throw "Lime onExit observed an active window or an unexpected code.";
			exitCount++;
		});

		final bytes = haxe.io.Bytes.ofHex("01030507");
		final pointer:BytePointer = bytes;
		final view:lime.utils.UInt8Array = pointer;
		if (pointer[1] != 3 || view[2] != 5) throw "BytePointer did not read its shared bytes.";

		#if lime_flight
		final promise = new lime.app.Promise<Int>();
		final future:openfl.utils.Future<Int> = promise.future;
		var completed = 0;
		future.then(value -> lime.app.Future.withValue(value * 2)).onComplete(value -> completed = value);
		promise.complete(21);
		if (completed != 42) throw "The two facades did not share the same Future contract.";
		#if (lime_threads && !html5 && target.threaded)
		final job = new lime.app.Future(() -> 42, true);
		if (job.result(2000) != 42) throw "The threaded Lime Future did not deliver on the caller's event loop.";
		#end
		#end

		#if html5
		final keyOrder:Array<String> = [];
		window.onKeyDown.add((code, _) -> {
			if (code != lime.ui.KeyCode.A) throw 'Expected the Lime code for A, got $code';
			keyOrder.push("openfl");
		});
		window.onKeyDown.add((_, _) -> { keyOrder.push("priority"); }, false, 1000);
		shared.onKeyDown.add((code, _) -> {
			if (code != lime.ui.KeyCode.A) throw 'Expected A in the second facade, got $code';
			keyOrder.push("lime");
		});
		canvas.dispatchEvent(new js.html.KeyboardEvent("keydown", {key: "a", code: "KeyA", keyCode: 65}));
		if (keyOrder.join(",") != "priority,openfl,lime") throw 'Unexpected key listener order $keyOrder';

		final mouseActions:Array<String> = [];
		var openflMouseDown = 0;
		window.stage.addEventListener(openfl.events.MouseEvent.MOUSE_DOWN, _ -> openflMouseDown++);
		shared.onEnter.add(() -> {
			mouseActions.push("enter");
			shared.onEnter.cancel();
		});
		shared.onLeave.add(() -> mouseActions.push("leave"));
		shared.onMouseDown.add((x, y, button) -> {
			if (x != 5 || y != 6 || button != lime.ui.MouseButton.LEFT) throw "Unexpected mouse press.";
			mouseActions.push("down");
			shared.onMouseDown.cancel();
		});
		shared.onMouseMove.add((x, y) -> {
			if (x != 17 || y != 22) throw "Unexpected absolute mouse coordinates.";
			mouseActions.push("move");
		});
		shared.onMouseMoveRelative.add((x, y) -> {
			if (x != 12 || y != 16) throw "Unexpected relative mouse coordinates.";
			mouseActions.push("relative");
		});
		shared.onMouseUp.add((x, y, button) -> {
			if (x != 17 || y != 22 || button != 0) throw "Unexpected mouse release.";
			mouseActions.push("up");
		});
		shared.onMouseWheel.add((x, y, mode) -> {
			if (x != 2 || y != 3 || mode != lime.ui.MouseWheelMode.LINES) throw "Unexpected wheel delta or units.";
			mouseActions.push("wheel");
			shared.onMouseWheel.cancel();
		});
		final bounds = canvas.getBoundingClientRect();
		function pointer(type:String, x:Int, y:Int, buttons:Int):Bool
		{
			return canvas.dispatchEvent(new js.html.PointerEvent(type, {pointerType: "mouse", pointerId: 1, clientX: Std.int(bounds.left) + x,
				clientY: Std.int(bounds.top) + y, button: 0, buttons: buttons, cancelable: true}));
		}
		if (canvas.dispatchEvent(new js.html.MouseEvent("mouseenter", {cancelable: true})))
			throw "Lime did not cancel the browser mouse-enter default.";
		if (pointer("pointerdown", 5, 6, 1)) throw "Lime did not cancel the browser mouse default.";
		pointer("pointermove", 17, 22, 1);
		pointer("pointermove", 17, 22, 1);
		pointer("pointerup", 17, 22, 0);
		if (canvas.dispatchEvent(new js.html.WheelEvent("wheel", {deltaX: 2, deltaY: -3, deltaMode: 1, cancelable: true})))
			throw "Lime did not cancel the browser wheel default.";
		canvas.dispatchEvent(new js.html.MouseEvent("mouseleave"));
		if (mouseActions.join(",") != "enter,down,move,relative,up,wheel,leave" || openflMouseDown != 1)
			throw 'Unexpected mouse delivery through the shared window $mouseActions and $openflMouseDown';

		var fileDrops = 0;
		shared.onDropFile.add(value -> {
			final files:js.html.FileList = cast value;
			if (files.length != 1 || files.item(0).name != "é東京.txt") throw "The dropped file changed.";
			fileDrops++;
		});
		final transfer = new js.html.DataTransfer();
		transfer.items.add(new js.html.File(["drop payload"], "é東京.txt"));
		if (canvas.dispatchEvent(new js.html.DragEvent("drop", {dataTransfer: transfer, cancelable: true})) || fileDrops != 1)
			throw "Lime did not handle the browser file drop.";

		final stageText:Array<String> = [];
		final limeText:Array<String> = [];
		window.stage.addEventListener(openfl.events.TextEvent.TEXT_INPUT, event -> stageText.push(event.text));
		shared.onTextInput.add(text -> limeText.push(text));
		canvas.focus();
		final textBounds = new lime.math.Rectangle(5, 9, 12, 14);
		if (shared.setTextInputRect(textBounds) != textBounds) throw "Setting text input bounds changed the Lime rectangle.";
		shared.textInputEnabled = true;
		final editor:js.html.InputElement = cast canvas.ownerDocument.activeElement;
		if (editor.tagName != "INPUT" || editor.style.width != "12px") throw "Text input did not use the requested browser bounds.";
		editor.dispatchEvent(new js.html.InputEvent("beforeinput", cast {inputType: "insertText", data: "é", bubbles: true}));
		if (stageText.join(",") != "é" || limeText.join(",") != "é") throw 'Unexpected committed text $stageText and $limeText';
		shared.textInputEnabled = false;
		if (canvas.ownerDocument.activeElement != canvas || editor.parentNode != null) throw "Text input did not return focus to the canvas.";
		#end

		var clipboardUpdates = 0;
		lime.system.Clipboard.onUpdate.add(() -> clipboardUpdates++);
		final clipboard = openfl.desktop.Clipboard.generalClipboard;
		lime.system.Clipboard.text = "lime clipboard";
		if (clipboard.getData(TEXT_FORMAT) != "lime clipboard") throw "OpenFL did not read the Lime clipboard write.";
		clipboard.setData(TEXT_FORMAT, "openfl clipboard");
		if (lime.system.Clipboard.text != "openfl clipboard" || clipboardUpdates != 2)
			throw "Lime did not observe the shared clipboard changes.";

		shared.close();
		if (app.window != null || closeCount != 1 || exitCount != 1 || limeApp.windows.length != 0)
			throw "Closing the shared window did not reach both facades.";
		#if html5
		canvas.dispatchEvent(new js.html.MouseEvent("mouseleave"));
		if (mouseActions.length != 7) throw "Closing the shared window did not detach its mouse listeners.";
		if (!canvas.dispatchEvent(new js.html.DragEvent("drop", {dataTransfer: transfer, cancelable: true})) || fileDrops != 1)
			throw "Closing the shared window did not detach its file drop listener.";
		js.Browser.document.body.setAttribute("data-flight-app", "pass");
		#else
		Sys.println("PASS Lime application and window bound to the OpenFL Flight host.");
		#end
	}
}
