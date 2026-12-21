package lime._internal.backend.flight;

#if (lime >= "8.4.0-rc.1")
import lime.app.Future;
import lime.app.Promise;
import lime.graphics.Image;
import lime.system.Clipboard;
import lime.system.ClipboardFormat;
import lime.ui.DragData;
import lime.ui.DropAction;
import lime.ui.Window;
#if (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
import lime._internal.backend.native.NativeWindow;
#end
#if (js && html5)
import js.Browser;
import js.html.CanvasElement;
import js.html.DragEvent;
import js.html.Element;
#end

/**
	A window's drags, behind `Window.dropTarget` and `Window.doDragDrop`: Lime 8.4's drag and drop backends
	(`HTML5Window` and `NativeWindow` with native-desktop), on Flight's hosts.

	In the browser the window's DOM drag events reach it from the shared host's `WebInput`, which leaves them to it
	while the window is a drop target or a drag out is waiting to start, and otherwise handles drops as before.

	On native targets drags are dispatched through `NativeApplication.handleDragEvent`, as Lime's are. On X11 they
	come from the shared host's `DesktopDragDrop` (native-desktop's XDND, carried), which the desktop loop polls with
	`pump`; a drag's data is read from it while its event runs, in the clipboard's formats. Elsewhere
	`DragData.isSupported` is `false`, a window stays no drop target, and drags out give `NONE`, as Lime does where
	native-desktop has no drag and drop.

	Carried from Lime 8.4.0-rc.1 (MIT): the HTML5 window's drag handling, and `NativeWindow`'s drag out. Recorded in
	agents/flight-gaps.md.
**/
@:noCompletion
@:access(lime.ui.DragData)
@:access(lime.ui.Window)
#if (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
@:access(lime.app.Application)
@:access(lime._internal.backend.native.NativeApplication)
@:access(lime._internal.backend.native.NativeWindow)
#end
class WindowDragDrop
{
	public static function isSupported():Bool
	{
		#if (js && html5)
		return true;
		#elseif (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
		return flighthost.DesktopDragDrop.isSupported();
		#else
		return false;
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
	/**
		Dispatches the drags the window system gave since it was last called, through
		`NativeApplication.handleDragEvent`, and answers each with the action its listeners chose
	**/
	public static function pump(application:lime.app.Application):Void
	{
		final backend = application.__backend;
		if (backend == null) return;
		var event = flighthost.DesktopDragDrop.next();
		while (event != null)
		{
			final info = backend.dragEventInfo;
			info.type = cast event.type;
			info.windowID = event.type == 5 ? event.drag : event.window;
			info.x = event.x;
			info.y = event.y;
			info.allowedActions = event.allowed;
			info.action = event.action;
			final answered = event.type == 1 || event.type == 2 || event.type == 4;
			backend.dragSource = answered ? X11DragSource.instance : null;
			try
			{
				backend.handleDragEvent();
			}
			catch (error:Dynamic)
			{
				backend.dragSource = null;
				if (answered) flighthost.DesktopDragDrop.respond(0);
				throw error;
			}
			backend.dragSource = null;
			if (answered) flighthost.DesktopDragDrop.respond(info.action);
			event = flighthost.DesktopDragDrop.next();
		}
	}

	// The window's X11 window and display, or null where it is not an X11 window
	private function x11Handle():{window:Float, display:Float}
	{
		final host = parent.host;
		if (host == null || host.events.closed || host.operations.nativeHandle == null) return null;
		final handle = host.operations.nativeHandle();
		if (handle == null || handle.kind != 3 || handle.handle == 0) return null;
		return {window: handle.handle, display: handle.display};
	}

	private var closeListened = false;
	#end

	private final parent:Window;
	private var dropTarget = false;
	#if (js && html5)
	private var dragDepth = 0;
	private var dragOut:{data:DragData, image:Image, offsetX:Int, offsetY:Int, actions:DropAction, promise:Promise<DropAction>, started:Bool};
	#end

	public function new(parent:Window)
	{
		this.parent = parent;
		#if (js && html5)
		final host = parent.host;
		if (host != null) host.webDragHandler = handleDragEvent;
		#end
	}

	public function getDropTarget():Bool
	{
		return dropTarget;
	}

	public function setDropTarget(value:Bool):Bool
	{
		#if (js && html5)
		dropTarget = value;
		dragDepth = 0;
		#elseif (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
		final handle = x11Handle();
		if (handle != null && value != dropTarget && flighthost.DesktopDragDrop.setTarget(handle.window, parent.id, value))
		{
			dropTarget = value;
			if (value && !closeListened)
			{
				closeListened = true;
				// The system keeps a drop target registered until it is given back
				parent.onClose.add(() -> if (dropTarget) setDropTarget(false), false, 10000);
			}
		}
		#end
		return dropTarget;
	}

	public function doDragDrop(data:DragData, image:Image, offsetX:Int, offsetY:Int, actions:DropAction):Future<DropAction>
	{
		#if (js && html5)
		final element = dragElement();
		if (element == null) return Future.withValue(DropAction.NONE);
		if (dragOut != null) finishDragOut(NONE);

		var promise = new Promise<DropAction>();
		dragOut = {data: data, image: image, offsetX: offsetX, offsetY: offsetY, actions: actions, promise: promise, started: false};
		element.draggable = true;
		return promise.future;
		#elseif (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
		final handle = x11Handle();
		if (handle != null)
		{
			final id = NativeWindow.nextDragID++;
			final promise = new Promise<DropAction>();
			NativeWindow.dragPromises.set(id, promise);

			final result = flighthost.DesktopDragDrop.start(handle.window, handle.display, X11DragSource.encode(data.__items), actions, id);

			// -1 when the drag ends later, with a complete event carrying id
			if (result >= 0)
			{
				NativeWindow.dragPromises.remove(id);
				promise.complete(result);
			}

			return promise.future;
		}
		return Future.withValue(DropAction.NONE);
		#else
		return Future.withValue(DropAction.NONE);
		#end
	}

	#if (js && html5)
	// Whether the event is the window's drag: otherwise the host handles it as it did before drag and drop
	private function handleDragEvent(event:DragEvent):Bool
	{
		switch (event.type)
		{
			case "dragstart":
				if (dragOut != null && !dragOut.started && event.dataTransfer != null)
				{
					startDragOut(event);
					return true;
				}

			case "dragend":
				if (dragOut != null && dragOut.started)
				{
					var action = getDropAction(event.dataTransfer != null ? event.dataTransfer.dropEffect : "none");
					finishDragOut(action);

					// The browser takes the button's release for the drag
					var position = getWindowPosition(event.clientX, event.clientY);
					parent.onMouseUp.dispatch(position[0], position[1], 0);
					return true;
				}

			case "dragenter" if (dropTarget):
				dragDepth++;

				// Entering the element's children is entering it again
				if (dragDepth == 1)
				{
					parent.dropAction = NONE;

					var position = getWindowPosition(event.clientX, event.clientY);
					var data = DragData.__fromTransfer(event.dataTransfer, getAllowedActions(event.dataTransfer));
					parent.onDragEnter.dispatch(data, position[0], position[1]);
					data.__active = false;
				}

				acceptDrag(event);
				return true;

			case "dragleave" if (dropTarget):
				dragDepth--;

				if (dragDepth <= 0)
				{
					dragDepth = 0;
					parent.onDragLeave.dispatch();
				}
				return true;

			case "dragover" if (dropTarget):
				var position = getWindowPosition(event.clientX, event.clientY);
				parent.onDragOver.dispatch(position[0], position[1]);
				acceptDrag(event);
				return true;

			case "drop" if (dropTarget):
				dragDepth = 0;
				if (event.dataTransfer == null) return true;

				var allowedActions = getAllowedActions(event.dataTransfer);
				var position = getWindowPosition(event.clientX, event.clientY);

				// A drag the window refused is dropped nowhere: not into the application, and not
				// into the browser, which would open a dropped file in place of the page (#2563)
				event.preventDefault();

				if ((parent.dropAction : Int) & (allowedActions : Int) == 0)
				{
					parent.onDragLeave.dispatch();
					return true;
				}

				var data = DragData.__fromTransfer(event.dataTransfer, allowedActions);
				parent.onDrop.dispatch(data, position[0], position[1]);
				data.__active = false;

				if ((parent.dropAction : Int) & (allowedActions : Int) != 0)
				{
					dispatchDrop(event);
				}
				return true;

			default:
		}

		return false;
	}

	// Lets the drop go ahead, with the window's action, when one of the source's
	private function acceptDrag(event:DragEvent):Void
	{
		var action:Int = (parent.dropAction : Int) & (getAllowedActions(event.dataTransfer) : Int);

		if (event.dataTransfer != null)
		{
			event.dataTransfer.dropEffect = action & DropAction.COPY != 0 ? "copy" : action & DropAction.MOVE != 0 ? "move" : action & DropAction.LINK != 0 ? "link" : "none";
		}

		// Refused, the drag is still the window's, with the "none" effect, for which the browser gives
		// no drop: left to it, the browser would open a dropped file in place of the page (#2563)
		event.preventDefault();
	}

	private function dispatchDrop(event:DragEvent):Void
	{
		var hasFiles = event.dataTransfer.files.length > 0;
		var text = hasFiles ? "" : event.dataTransfer.getData("text/plain");

		if (hasFiles || (text != null && text != ""))
		{
			parent.onDropStart.dispatch();
			// Stock HTML5 Lime sends a FileList through its String event
			if (hasFiles) parent.onDropFile.dispatch(cast event.dataTransfer.files);
			else parent.onDropText.dispatch(text);
			parent.onDropEnd.dispatch();
		}
	}

	private function finishDragOut(action:DropAction):Void
	{
		if (dragOut == null) return;

		var promise = dragOut.promise;
		dragOut = null;
		final element = dragElement();
		if (element != null) element.draggable = false;
		promise.complete(action);
	}

	private static function getAllowedActions(transfer:js.html.DataTransfer):DropAction
	{
		if (transfer == null) return COPY | MOVE | LINK;

		return switch (transfer.effectAllowed)
		{
			case "none": NONE;
			case "copy": COPY;
			case "move": MOVE;
			case "link": LINK;
			case "copyMove": COPY | MOVE;
			case "copyLink": COPY | LINK;
			case "linkMove": MOVE | LINK;
			default: COPY | MOVE | LINK;
		}
	}

	private static function getDropAction(effect:String):DropAction
	{
		return switch (effect)
		{
			case "copy": COPY;
			case "move": MOVE;
			case "link": LINK;
			default: NONE;
		}
	}

	// The canvas whose input reaches the window, or the one its element is or holds
	public static function canvasOf(window:Window):CanvasElement
	{
		final canvas = window.host?.webCanvas;
		if (canvas != null) return canvas;
		final element:Element = window.element;
		if (element == null) return null;
		if (Std.isOfType(element, CanvasElement)) return cast element;
		return cast element.querySelector("canvas");
	}

	// The element a drag out starts from: the window's, or its canvas
	private function dragElement():Element
	{
		final element:Element = parent.element;
		return element != null ? element : canvasOf(parent);
	}

	private function getWindowPosition(clientX:Float, clientY:Float):Array<Float>
	{
		var target = dragElement();
		if (target == null) return [clientX, clientY];

		var canvas = canvasOf(parent);
		if (canvas != null) target = canvas;
		var rect = target.getBoundingClientRect();
		if (canvas == null || rect.width == 0 || rect.height == 0) return [clientX - rect.left, clientY - rect.top];

		return [
			(clientX - rect.left) * (parent.width / rect.width),
			(clientY - rect.top) * (parent.height / rect.height)
		];
	}

	// The drag doDragDrop asked for, now that the browser starts it
	private function startDragOut(event:DragEvent):Void
	{
		dragOut.started = true;

		var transfer = event.dataTransfer;
		var data = dragOut.data;
		var actions:Int = dragOut.actions;

		transfer.effectAllowed = switch (actions & 7)
		{
			case 1: "copy";
			case 2: "move";
			case 4: "link";
			case 3: "copyMove";
			case 5: "copyLink";
			case 6: "linkMove";
			case 7: "all";
			default: "none";
		}

		// Pages can only give text to other applications
		var text:Dynamic = data.getData(ClipboardFormat.TEXT);
		var html:Dynamic = data.getData(ClipboardFormat.HTML);
		var url:Dynamic = data.getData(ClipboardFormat.URL);

		if (url != null)
		{
			transfer.setData("text/uri-list", Std.string(url));
			if (text == null) text = url;
		}
		if (html != null) transfer.setData("text/html", Std.string(html));
		if (text != null) transfer.setData("text/plain", Std.string(text));

		if (dragOut.image != null)
		{
			var image = dragOut.image;
			lime._internal.graphics.ImageCanvasUtil.convertToCanvas(image);
			var dragCanvas:CanvasElement = cast image.buffer.src;
			if (dragCanvas == null) return;

			// The image must be in the document while the drag starts
			var style = dragCanvas.style;
			var position = style.position, left = style.left, top = style.top;
			style.position = "absolute";
			style.left = "-10000px";
			style.top = "0px";
			Browser.document.body.appendChild(dragCanvas);
			transfer.setDragImage(dragCanvas, dragOut.offsetX, dragOut.offsetY);

			haxe.Timer.delay(function()
			{
				if (dragCanvas.parentNode == Browser.document.body) Browser.document.body.removeChild(dragCanvas);
				style.position = position;
				style.left = left;
				style.top = top;
			}, 0);
		}
	}
	#end
}

#if (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_clipboard_formats && !macro)
/**
	The data of a drag over a window on X11, which the source gives as MIME types while the drag's event runs, read in
	the clipboard's formats and types as native-desktop reads them
**/
@:noCompletion
@:access(lime.system.Clipboard)
private class X11DragSource implements DragSource
{
	public static final instance = new X11DragSource();

	private static final textTypes = ["text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "STRING"];
	private static final htmlTypes = ["text/html"];
	private static final richTextTypes = ["text/rtf", "application/rtf"];
	private static final imageTypes = ["image/png"];

	private function new() {}

	private static function typesOf(format:ClipboardFormat):Array<String>
	{
		return switch (format)
		{
			case TEXT: textTypes;
			case HTML: htmlTypes;
			case RICH_TEXT: richTextTypes;
			case IMAGE: imageTypes;
			default: [];
		}
	}

	// The lines of the drag's text/uri-list, without its comments, or null
	private static function uriList():Array<String>
	{
		final data = flighthost.DesktopDragDrop.get("text/uri-list");
		if (data == null) return null;
		final lines = [];
		for (line in data.toString().split("\n"))
		{
			if (StringTools.endsWith(line, "\r")) line = line.substr(0, line.length - 1);
			if (line != "" && !StringTools.startsWith(line, "#")) lines.push(line);
		}
		return lines;
	}

	public function hasFormat(format:ClipboardFormat):Bool
	{
		if (format == URL || format == FILE_LIST)
		{
			if (!flighthost.DesktopDragDrop.offers("text/uri-list")) return false;
			final lines = uriList();
			if (lines == null || lines.length == 0) return false;
			final files = StringTools.startsWith(lines[0], "file://");
			return format == FILE_LIST ? files : !files;
		}
		for (type in typesOf(format))
			if (flighthost.DesktopDragDrop.offers(type)) return true;
		return false;
	}

	public function getData(format:ClipboardFormat):Dynamic
	{
		switch (format)
		{
			case URL:
				final lines = uriList();
				if (lines == null || lines.length == 0 || StringTools.startsWith(lines[0], "file://")) return null;
				return lines[0];
			case FILE_LIST:
				final data = flighthost.DesktopDragDrop.get("text/uri-list");
				if (data == null) return null;
				final files = Clipboard.__readFileList("text/uri-list", data);
				return files.length == 0 ? null : files;
			case IMAGE:
				final data = flighthost.DesktopDragDrop.get("image/png");
				return data == null || data.length == 0 ? null : Clipboard.__readImage(data);
			default:
				for (type in typesOf(format))
				{
					if (!flighthost.DesktopDragDrop.offers(type)) continue;
					final data = flighthost.DesktopDragDrop.get(type);
					if (data != null) return data.toString();
				}
				return null;
		}
	}

	/** A drag's items under the types X11 applications read, as native-desktop offers them **/
	public static function encode(items:Map<Int, Dynamic>):Array<{mime:String, data:haxe.io.Bytes}>
	{
		final encoded = [];
		var uris = "";
		for (format in items.keys())
		{
			final value:Dynamic = items.get(format);
			switch ((format : ClipboardFormat))
			{
				case URL:
					uris += Std.string(value) + "\r\n";
				case FILE_LIST:
					final files:Array<String> = value;
					for (file in files) uris += "file://" + Clipboard.__escapePath(file) + "\r\n";
				case IMAGE:
					final image:Image = value;
					final png = image.encode(PNG);
					if (png != null) encoded.push({mime: "image/png", data: png});
				default:
					final data = haxe.io.Bytes.ofString(Std.string(value));
					for (type in typesOf(format)) encoded.push({mime: type, data: data});
			}
		}
		if (uris != "") encoded.push({mime: "text/uri-list", data: haxe.io.Bytes.ofString(uris)});
		return encoded;
	}
}
#end
#end
