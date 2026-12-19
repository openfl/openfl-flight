package lime.ui;

import flighthost.WindowHost;
import flighthost.WindowCursor;
import flighthost.WindowHost.WindowMouse;
import flighthost.WindowHost.WindowPlacement;
import flighthost.WindowHost.WindowTouch;
import flighthost.WindowHost.WindowWheelMode;
import lime.app.Application;
import lime.app.Event;
import lime.graphics.Image;
import lime.graphics.RenderContext;
import lime.math.Rectangle;
import lime.system.Display;
import lime.system.DisplayMode;
import lime.system.System;
#if (js && html5)
import js.html.Element;
#end
#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
#end
#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
import lime.graphics.opengl.GL;
#end

#if lime_stock_openfl
import openfl.display.Stage;
#else
typedef Stage = Dynamic;
#end

@:allow(lime.app.Application)
@:access(lime.system.DisplayMode)
class Window
{
	public var application(default, null):Application;
	public var borderless(get, set):Bool;
	#if (lime >= "8.4.0-rc.1")
	/**
		Whether the window stays above other windows. It is kept on desktop
		native targets and AIR; elsewhere it stays `false`.
	**/
	public var alwaysOnTop(get, set):Bool;

	/**
		Whether the window was made transparent, where pixels drawn with alpha
		below 1 show what is behind it. It is asked for with the `transparent`
		window attribute, and the window is made opaque where that cannot be
		done: with Vulkan, without a compositing window manager on Linux, and
		on AIR. In a browser, the canvas is transparent.
	**/
	public var transparent(default, null):Bool = false;
	#end
	public var context(default, null):RenderContext;
	public var cursor(get, set):MouseCursor;
	public var display(get, null):Display;
	public var displayMode(get, set):DisplayMode;
	public var element(default, null):#if (js && html5) Element #else Dynamic #end;
	public var frameRate(get, set):Float;
	public var fullscreen(get, set):Bool;
	public var hidden(get, null):Bool;
	public var id(default, null):Int;
	public var maxHeight(get, set):Int;
	public var maximized(get, set):Bool;
	public var maxWidth(get, set):Int;
	public var minHeight(get, set):Int;
	public var minimized(get, set):Bool;
	public var minWidth(get, set):Int;
	public var mouseLock(get, set):Bool;
	public var parameters:Dynamic;
	public var resizable(get, set):Bool;
	public var title(get, set):String;
	public var visible(get, set):Bool;
	public var width(get, set):Int;
	public var height(get, set):Int;
	public var x(get, set):Int;
	public var y(get, set):Int;
	public var scale(get, null):Float;
	#if (!lime_doc_gen || flash || openfl)
	public var stage(default, null):Stage;
	#end
	public var textInputEnabled(get, set):Bool;
	public var onActivate(default, null) = new Event<Void->Void>();
	public var onClose(default, null) = new Event<Void->Void>();
	public var onDeactivate(default, null) = new Event<Void->Void>();
	public var onDropFile(default, null) = new Event<String->Void>();
	public var onEnter(default, null) = new Event<Void->Void>();
	public var onExpose(default, null) = new Event<Void->Void>();
	public var onFocusIn(default, null) = new Event<Void->Void>();
	public var onFocusOut(default, null) = new Event<Void->Void>();
	public var onFullscreen(default, null) = new Event<Void->Void>();
	public var onHide(default, null) = new Event<Void->Void>();
	public var onResize(default, null) = new Event<Int->Int->Void>();
	#if (lime >= "8.4.0-rc.1" && !lime_disable_window_scale_change)
	/**
		Fired when `scale` changes, as when the window moves to a display with
		another scale, or the display's scale is changed. It is left out with
		`lime_disable_window_scale_change`, which the tools define for projects that
		use OpenFL 9.5.2 or earlier, unless `lime_window_scale_change` is defined.
	**/
	public var onDisplayScaleChange(default, null) = new Event<Void->Void>();
	#end
	public var onKeyDown(default, null) = new Event<KeyCode->KeyModifier->Void>();
	public var onKeyUp(default, null) = new Event<KeyCode->KeyModifier->Void>();
	public var onLeave(default, null) = new Event<Void->Void>();
	public var onMaximize(default, null) = new Event<Void->Void>();
	public var onMinimize(default, null) = new Event<Void->Void>();

	/**
		Fired when the user pressed a mouse button down.
	**/
	public var onMouseDown(default, null) = new Event<Float->Float->MouseButton->Void>();

	/**
		Fired when the mouse is moved over the window.
	**/
	public var onMouseMove(default, null) = new Event<Float->Float->Void>();
	public var onMouseMoveRelative(default, null) = new Event<Float->Float->Void>();

	/**
		Fired when the user releases a mouse button that was pressed down.
	**/
	public var onMouseUp(default, null) = new Event<Float->Float->Int->Void>();

	/**
		Fired when the user interacts with the mouse wheel.
	**/
	public var onMouseWheel(default, null) = new Event<Float->Float->MouseWheelMode->Void>();

	public var onMove(default, null) = new Event<Float->Float->Void>();
	public var onRender(default, null) = new Event<RenderContext->Void>();
	public var onRenderContextLost(default, null) = new Event<Void->Void>();
	public var onRenderContextRestored(default, null) = new Event<RenderContext->Void>();
	public var onRestore(default, null) = new Event<Void->Void>();
	public var onShow(default, null) = new Event<Void->Void>();
	public var onTextEdit(default, null) = new Event<String->Int->Int->Void>();
	public var onTextInput(default, null) = new Event<String->Void>();
	public var opacity(get, set):Float;

	private final host:WindowHost;
	// Lime keeps its platform backend here, and frameworks reach it with @:privateAccess.
	@:noCompletion private var __backend(get, never):lime._internal.backend.flight.LimeWindowBackend;
	@:noCompletion private var __backendShim:lime._internal.backend.flight.LimeWindowBackend;
	#if lime_stock_openfl
	@:noCompletion private var clickCount:Int = 0;
	#end
	#if (openfl_flight_native_host && (hl || cpp))
	private final windowDisplayMode = new DisplayMode(0, 0, 0, RGBA32);
	#end
	private static var nextId = #if (js && html5) 0 #else 1 #end;
	private var requestingClose = false;
	private var logicalX = 0;
	private var logicalY = 0;
	private final touches = new Map<String, Touch>();
	private final touchPool:Array<Touch> = [];
	#if (js && html5)
	private static var nextTouchWindowId = 0;
	private final touchWindowId = nextTouchWindowId++;
	private var primaryTouch:Touch;
	#end

	private function new(application:Application, #if lime_stock_openfl attributes:WindowAttributes, ?host:WindowHost #else host:WindowHost #end)
	{
		#if lime_stock_openfl
		final createsHost = host == null;
		if (createsHost) host = lime._internal.backend.flight.LimeWebWindow.open(attributes ?? {});
		#end
		this.application = application;
		this.host = host;
		id = nextId++;
		parameters = host.parameters;
		element = host.element;
		#if (!lime_doc_gen || flash || openfl)
		stage = host.stage;
		#end
		context = wrapContext(host.operations.context());
		#if (openfl_flight_native_host && (hl || cpp))
		if (context != null && context.cairo == null) host.operations.capture?.enable();
		#end
		#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
		if (GL.context == null && GL.supports(context)) GL.use(context);
		#end
		host.events.subscribeFocus(focused -> {
			if (focused) onFocusIn.dispatch() else onFocusOut.dispatch();
		});
		host.notifications.subscribe(notification -> {
			final event = switch (notification)
			{
				case Activate: onActivate;
				case Deactivate: onDeactivate;
				case Show: onShow;
				case Hide: onHide;
				case Expose: onExpose;
				case Minimize: onMinimize;
				case Maximize: onMaximize;
				case Restore: onRestore;
				case FocusIn, FocusOut: null;
			};
			event?.dispatch();
		});
		#if (lime >= "8.4.0-rc.1" && !lime_disable_window_scale_change)
		// The scale comes with the window's metrics, which change as it moves to a display with another scale
		var lastScale = host.events.closed ? 1.0 : host.operations.measure().scale;
		function checkScale(current:Float):Void
		{
			if (current == lastScale) return;
			lastScale = current;
			onDisplayScaleChange.dispatch();
		}
		host.resized.subscribe(metrics -> {
			onResize.dispatch(metrics.width, metrics.height);
			checkScale(metrics.scale);
		});
		host.moved.subscribe(position -> {
			onMove.dispatch(position.x, position.y);
			if (!host.events.closed) checkScale(host.operations.measure().scale);
		});
		#else
		host.resized.subscribe(metrics -> onResize.dispatch(metrics.width, metrics.height));
		host.moved.subscribe(position -> onMove.dispatch(position.x, position.y));
		#end
		host.fullscreenChanged.subscribe(fullscreen -> {
			if (fullscreen) onFullscreen.dispatch();
		});
		host.keyboard.subscribe(key -> {
			final signal = key.down ? onKeyDown : onKeyUp;
			signal.dispatch(key.code, key.modifier);
			if (signal.canceled && key.preventDefault != null) key.preventDefault();
		});
		host.mouse.subscribe(dispatchMouse);
		host.touch.subscribe(dispatchTouch);
		host.fileDropped.subscribe(path -> onDropFile.dispatch(path));
		host.render.subscribe(value -> {
			final current = wrapContext(value);
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			if (GL.supports(current)) GL.use(current);
			#end
			onRender.dispatch(current);
		});
		host.renderContextChanged.subscribe(value -> {
			final current = wrapContext(value);
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			updateGL(current);
			#end
			context = current;
			if (current == null) onRenderContextLost.dispatch(); else onRenderContextRestored.dispatch(current);
		});
		host.textInput.subscribe(text -> onTextInput.dispatch(text));
		host.textEdit.subscribe(record -> onTextEdit.dispatch(record.text, record.start, record.length));
		host.events.subscribeClose(() -> {
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			updateGL(null);
			#end
			context = null;
			#if (!lime_doc_gen || flash || openfl)
			stage = null;
			#end
			touches.clear();
			touchPool.resize(0);
			#if (js && html5)
			primaryTouch = null;
			#end
			if (!requestingClose) onClose.dispatch();
		});
		#if lime_stock_openfl
		if (createsHost) application.__attachStockWindowHost(this);
		#end
	}

	private function wrapContext(value:flighthost.RenderContext):RenderContext
	{
		return RenderContext.fromHost(value, this);
	}

	#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
	private function updateGL(next:RenderContext):Void
	{
		if (GL.currentRender != null && GL.currentRender == context)
		{
			if (!GL.supports(next))
			{
				for (window in application.windows)
				{
					if (window != this && GL.supports(window.context))
					{
						next = window.context;
						break;
					}
				}
			}
			GL.use(next);
		}
		else if (GL.context == null && GL.supports(next))
		{
			GL.use(next);
		}
	}
	#end

	private function dispatchTouch(record:WindowTouch):Void
	{
		final device = record.device ?? #if (js && html5) touchWindowId #else 0 #end;
		final key = '$device:${record.id}';
		var touch = touches.get(key);
		if (record.action == START)
		{
			if (touch != null) return;
			touch = touchPool.pop() ?? new Touch(0, 0, 0, 0, 0, 0, 0);
			touch.device = device;
			touch.id = record.id;
			touches.set(key, touch);
		}
		else if (touch == null) return;
		touch.dx = record.dx ?? (record.action == START ? 0 : record.x - touch.x);
		touch.dy = record.dy ?? (record.action == START ? 0 : record.y - touch.y);
		touch.x = record.x;
		touch.y = record.y;
		touch.pressure = record.pressure;

		switch (record.action)
		{
			case START: Touch.onStart.dispatch(touch);
			case MOVE: Touch.onMove.dispatch(touch);
			case END: Touch.onEnd.dispatch(touch);
			case CANCEL: Touch.onCancel.dispatch(touch);
		}
		if (host.events.closed) return;
		#if (js && html5)
		if (record.action == START && primaryTouch == null) primaryTouch = touch;
		if (primaryTouch == touch)
		{
			final metrics = host.operations.measure();
			final x = record.x * metrics.width;
			final y = record.y * metrics.height;
			switch (record.action)
			{
				case START: onMouseDown.dispatch(x, y, 0);
				case MOVE: onMouseMove.dispatch(x, y);
				case END: onMouseUp.dispatch(x, y, 0);
				case CANCEL:
			}
			if (record.action == END || record.action == CANCEL) primaryTouch = null;
		}
		#end
		if ((record.action == END || record.action == CANCEL) && !host.events.closed)
		{
			touches.remove(key);
			touchPool.push(touch);
		}
	}

	private function dispatchMouse(mouse:WindowMouse):Void
	{
		#if lime_stock_openfl
		clickCount = mouse.clickCount ?? 0;
		#end
		final canceled = switch (mouse.action)
		{
			case Boundary(entered):
				final signal = entered ? onEnter : onLeave;
				signal.dispatch();
				signal.canceled;
			case Button(true, button, x, y):
				onMouseDown.dispatch(x, y, button);
				onMouseDown.canceled;
			case Button(false, button, x, y):
				onMouseUp.dispatch(x, y, button);
				onMouseUp.canceled;
			case Move(x, y):
				onMouseMove.dispatch(x, y);
				onMouseMove.canceled;
			case MoveRelative(x, y):
				onMouseMoveRelative.dispatch(x, y);
				onMouseMoveRelative.canceled;
			case Wheel(x, y, mode):
				final wheelMode:MouseWheelMode = switch (mode)
				{
					case WindowWheelMode.PIXELS: PIXELS;
					case WindowWheelMode.LINES: LINES;
					case WindowWheelMode.PAGES: PAGES;
					default: UNKNOWN;
				};
				onMouseWheel.dispatch(x, y, wheelMode);
				onMouseWheel.canceled;
		}
		if (canceled && mouse.preventDefault != null) mouse.preventDefault();
	}

	public function close():Void
	{
		if (host.events.closed || requestingClose) return;
		requestingClose = true;
		try
		{
			onClose.dispatch();
			if (!onClose.canceled) host.operations.close();
		}
		catch (error:haxe.Exception)
		{
			requestingClose = false;
			throw error;
		}
		requestingClose = false;
	}

	public function alert(message:String = null, title:String = null):Void
	{
		if (!host.events.closed && host.operations.alert != null) host.operations.alert(message, title);
	}

	public function warpMouse(x:Int, y:Int):Void
	{
		if (!host.events.closed && host.operations.warpMouse != null) host.operations.warpMouse(x, y);
	}

	public function setIcon(image:Image):Void
	{
		if (image?.buffer == null) return;
		#if (js && html5)
		lime._internal.graphics.ImageCanvasUtil.convertToCanvas(image);
		final canvas:js.html.CanvasElement = cast image.buffer.src;
		if (canvas == null) return;
		final document = js.Browser.document;
		final link:js.html.LinkElement = cast (document.querySelector("link[rel*='icon']") ?? document.createLinkElement());
		link.type = "image/x-icon";
		link.rel = "shortcut icon";
		link.href = canvas.toDataURL("image/x-icon");
		document.head.appendChild(link);
		#elseif openfl_flight_desktop_window_icon
		if (host.events.closed || host.operations.setIcon == null) return;
		// Lime gives the window the full backing image, including pixels outside a view.
		final source = new Image(image.buffer);
		if (source.width <= 0 || source.height <= 0 || source.width > Std.int(0x1FFFFFFF / source.height)) return;
		if (source.buffer.data == null || source.buffer.data.length < source.width * source.height * 4) return;
		host.operations.setIcon(source.getPixels(source.rect, RGBA32), source.width, source.height);
		#end
	}

	public function resize(width:Int, height:Int):Void
	{
		if (host.events.closed) return;
		host.operations.resize(clampSize(width, minWidth, maxWidth), clampSize(height, minHeight, maxHeight));
	}

	public function readPixels(rect:Rectangle = null):Image
	{
		if (context == null) return null;
		#if (js && html5)
		final webgl:js.html.webgl.RenderingContext = cast context.webgl;
		final canvas:js.html.CanvasElement = cast (context.canvas2D?.canvas ?? webgl?.canvas);
		if (canvas == null) return null;
		final bounds = new Rectangle(0, 0, canvas.width, canvas.height);
		rect = rect == null ? bounds : rect.intersection(bounds, rect);
		if (Std.int(rect.width) <= 0 || Std.int(rect.height) <= 0) return null;
		final copy = canvas.ownerDocument.createCanvasElement();
		copy.width = Std.int(rect.width);
		copy.height = Std.int(rect.height);
		copy.getContext2d().drawImage(canvas, -rect.x, -rect.y);
		return Image.fromCanvas(copy);
		#elseif (openfl_flight_native_host && (hl || cpp))
		final cairo = host.operations.context()?.cairo;
		final gl = cairo == null ? context.gl : null;
		if (cairo == null && gl == null) return readCapturedPixels(rect);
		final fullWidth = cairo?.width ?? Std.int(width * scale);
		final fullHeight = cairo?.height ?? Std.int(height * scale);
		final bounds = new Rectangle(0, 0, fullWidth, fullHeight);
		if (cairo != null && rect != null) rect = rect.intersection(bounds);
		final view = rect ?? bounds;
		final columns = Std.int(view.width);
		final rows = Std.int(view.height);
		if (columns <= 0 || rows <= 0 || 4.0 * columns * rows > 0x7FFFFFFF) return null;
		final pixels = Bytes.alloc(columns * rows * 4);
		if (cairo != null)
		{
			if (4.0 * fullWidth * fullHeight > 0x7FFFFFFF) return null;
			final source = Bytes.alloc(fullWidth * fullHeight * 4);
			cairo.copyPixels(source);
			for (row in 0...rows)
			{
				final offset = ((Std.int(view.y) + row) * fullWidth + Std.int(view.x)) * 4;
				pixels.blit(row * columns * 4, source, offset, columns * 4);
			}
		}
		else
		{
			if (!readGL(gl, Std.int(view.x), Std.int(fullHeight - view.y - view.height), columns, rows, pixels)) return null;
		}
		final buffer = new ImageBuffer(UInt8Array.fromBytes(pixels), columns, rows, 32, RGBA32);
		buffer.premultiplied = cairo != null;
		return new Image(buffer);
		#else
		return null;
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp))
	private function readCapturedPixels(rect:Rectangle):Image
	{
		final capture = host.operations.capture;
		final size = capture?.size();
		if (size == null) return null;
		final width = rect == null ? size.width : Std.int(rect.width);
		final height = rect == null ? size.height : Std.int(rect.height);
		if (width <= 0 || height <= 0 || 4.0 * width * height > 0x7FFFFFFF) return null;
		final x = rect == null ? 0 : Std.int(rect.x);
		final y = rect == null ? 0 : size.height - Std.int(size.height - rect.y - rect.height) - height;
		final view = new Rectangle(x, y, width, height).intersection(new Rectangle(0, 0, size.width, size.height));
		final pixels = Bytes.alloc(width * height * 4);
		if (!view.isEmpty())
		{
			final columns = Std.int(view.width);
			final rows = Std.int(view.height);
			final crop = columns == width && rows == height ? pixels : Bytes.alloc(columns * rows * 4);
			if (!capture.read(Std.int(view.x), Std.int(view.y), columns, rows, crop)) return null;
			if (crop != pixels)
			{
				final left = Std.int(view.x) - x;
				final top = Std.int(view.y) - y;
				for (row in 0...rows)
					pixels.blit(((top + row) * width + left) * 4, crop, row * columns * 4, columns * 4);
			}
		}
		final buffer = new ImageBuffer(UInt8Array.fromBytes(pixels), width, height, 32, RGBA32);
		buffer.premultiplied = true;
		return new Image(buffer);
	}

	private static function readGL(gl:flighthost.NativeGLCommands, x:Int, y:Int, columns:Int, rows:Int, output:Bytes):Bool
	{
		final pixelBytes = columns * 4;
		final alignment = gl.getInteger(0x0D05); // GL_PACK_ALIGNMENT
		final rowLength = gl.getInteger(0x0D02); // GL_PACK_ROW_LENGTH
		final skipRows = gl.getInteger(0x0D03); // GL_PACK_SKIP_ROWS
		final skipPixels = gl.getInteger(0x0D04); // GL_PACK_SKIP_PIXELS
		final packBuffer = gl.getInteger(0x88ED); // GL_PIXEL_PACK_BUFFER_BINDING
		if (alignment <= 0 || rowLength < 0 || skipRows < 0 || skipPixels < 0) return false;
		final stride = Math.fceil(4.0 * (rowLength == 0 ? columns : rowLength) / alignment) * alignment;
		final offset = skipRows * stride + 4.0 * skipPixels;
		final singleRow = stride < pixelBytes;
		final size = offset + (singleRow ? 0 : (rows - 1) * stride) + pixelBytes;
		if (size > 0x7FFFFFFF) return false;
		final source = Bytes.alloc(Std.int(size));
		if (packBuffer != 0) gl.bindBuffer(0x88EB, null); // GL_PIXEL_PACK_BUFFER
		try
		{
			if (!singleRow) gl.readPixels(x, y, columns, rows, gl.RGBA, gl.UNSIGNED_BYTE, source);
			for (row in 0...rows)
			{
				if (singleRow) gl.readPixels(x, y + row, columns, 1, gl.RGBA, gl.UNSIGNED_BYTE, source);
				final start = Std.int(offset + (singleRow ? 0 : row * stride));
				output.blit((rows - row - 1) * pixelBytes, source, start, pixelBytes);
			}
		}
		catch (error:Dynamic)
		{
			if (packBuffer != 0) gl.bindBuffer(0x88EB, packBuffer);
			throw error;
		}
		if (packBuffer != 0) gl.bindBuffer(0x88EB, packBuffer);
		return true;
	}
	#end

	public function setMinSize(width:Int, height:Int):Void
	{
		if (host.setSizeLimit(true, width, height))
		{
			final size = host.operations.measure();
			if (size.width < width || size.height < height) resize(size.width, size.height);
		}
	}

	public function setMaxSize(width:Int, height:Int):Void
	{
		if (host.setSizeLimit(false, width, height))
		{
			final size = host.operations.measure();
			if (size.width > width || size.height > height) resize(size.width, size.height);
		}
	}

	private static function clampSize(value:Int, minimum:Int, maximum:Int):Int
	{
		if (value < minimum) return minimum;
		if (value > maximum) return maximum;
		return value;
	}

	public function toString():String return "[object Window]";

	public function focus():Void
	{
		if (!host.events.closed && host.operations.focus != null) host.operations.focus();
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Asks for the user's attention, by flashing the window's taskbar button or
		bouncing its Dock icon. Where the window is already in front, this does
		nothing.

		Supported on native desktop targets and AIR.

		@param mode How long to flash, or `CANCEL` to stop.
		@return Whether the window could be flashed.
	**/
	public function flash(mode:WindowFlashMode = BRIEFLY):Bool
	{
		return !host.events.closed && host.operations.flash != null && host.operations.flash(mode);
	}
	#end

	public function move(x:Int, y:Int):Void
	{
		if (host.events.closed) return;
		if (host.operations.move != null) host.operations.move(x, y);
		logicalX = x;
		logicalY = y;
	}

	private function get_cursor():MouseCursor
	{
		return switch (host.cursor)
		{
			case Auto: DEFAULT;
			case Arrow: ARROW;
			case Hidden: null;
			case Text: TEXT;
			case Wait: WAIT;
			case Crosshair: CROSSHAIR;
			case Progress, WaitArrow: WAIT_ARROW;
			case ResizeNorthWestSouthEast: RESIZE_NWSE;
			case ResizeNorthEastSouthWest: RESIZE_NESW;
			case ResizeHorizontal: RESIZE_WE;
			case ResizeVertical: RESIZE_NS;
			case Move: MOVE;
			case Pointer: POINTER;
			case Custom: CUSTOM;
		};
	}

	private function set_cursor(value:MouseCursor):MouseCursor
	{
		final style:WindowCursor = switch (value)
		{
			case DEFAULT: Auto;
			case ARROW: Arrow;
			case null: Hidden;
			case TEXT: Text;
			case WAIT: Wait;
			case CROSSHAIR: Crosshair;
			case WAIT_ARROW: WaitArrow;
			case RESIZE_NWSE: ResizeNorthWestSouthEast;
			case RESIZE_NESW: ResizeNorthEastSouthWest;
			case RESIZE_WE: ResizeHorizontal;
			case RESIZE_NS: ResizeVertical;
			case MOVE: Move;
			case POINTER: Pointer;
			case CUSTOM: Custom;
		};
		host.setCursor(style);
		return cursor;
	}

	private function get_x():Int
	{
		return host.operations.position == null ? logicalX : host.operations.position().x;
	}

	private function set_x(value:Int):Int
	{
		move(value, y);
		return x;
	}

	private function get_y():Int
	{
		return host.operations.position == null ? logicalY : host.operations.position().y;
	}

	private function set_y(value:Int):Int
	{
		move(x, value);
		return y;
	}

	private function get_frameRate():Float
	{
		#if (js && html5)
		final active = application.window ?? this;
		final rate = active.host.operations.getFrameRate();
		if (rate <= 0) return 60;
		return rate == 1 ? 0 : Math.min(rate, 60);
		#else
		return host.operations.getFrameRate();
		#end
	}

	private function set_frameRate(value:Float):Float
	{
		#if (js && html5)
		if (application.window == this) host.operations.setFrameRate(browserHostFrameRate(value));
		return value;
		#else
		return host.operations.setFrameRate(value);
		#end
	}

	#if (js && html5)
	@:allow(lime._internal.backend.flight.LimeWebWindow)
	private static function browserHostFrameRate(rate:Float):Float
	{
		// Lime uses the browser cadence at 60 and one update per second at zero.
		if (rate >= 60) return 0;
		return rate > 0 ? rate : 1;
	}
	#end

	private inline function get_hidden():Bool return !host.operations.getVisible();
	private function get_display():Display
	{
		#if (js && html5)
		return System.getDisplay(0);
		#elseif (openfl_flight_desktop_display_modes && (hl || cpp))
		return host.events.closed ? null : @:privateAccess System.makeDisplay(host.operations.displays?.get(-1));
		#else
		return null;
		#end
	}

	private function get_displayMode():DisplayMode
	{
		#if (js && html5)
		return System.getDisplay(0)?.currentMode;
		#elseif (openfl_flight_native_host && (hl || cpp))
		if (!host.events.closed) updateDisplayMode(windowDisplayMode, host.operations.displays?.getMode());
		return windowDisplayMode;
		#else
		return null;
		#end
	}

	private function set_displayMode(value:DisplayMode):DisplayMode
	{
		#if (openfl_flight_native_host && (hl || cpp))
		final displays = host.operations.displays;
		if (!host.events.closed && displays != null && value != null && displays.setMode({
			width: value.width,
			height: value.height,
			refreshRate: value.refreshRate,
			pixelFormat: cast value.pixelFormat
		}))
		{
			final mode = displays.getMode();
			updateDisplayMode(windowDisplayMode, mode);
			#if hl
			updateDisplayMode(value, mode);
			#end
		}
		return windowDisplayMode;
		#else
		return value;
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp))
	private function updateDisplayMode(target:DisplayMode, mode:flighthost.DisplayInfo.DisplayModeInfo):Void
	{
		if (mode == null) return;
		target.width = mode.width;
		target.height = mode.height;
		target.refreshRate = mode.refreshRate;
		target.pixelFormat = cast mode.pixelFormat;
	}
	#end

	private function get_mouseLock():Bool
		return !host.events.closed && host.operations.getMouseLock != null && host.operations.getMouseLock();

	private function set_mouseLock(value:Bool):Bool
	{
		if (!host.events.closed && host.operations.setMouseLock != null) host.operations.setMouseLock(value);
		return value;
	}

	#if (lime >= "8.4.0-rc.1")
	private var __alwaysOnTop:Null<Bool> = null;

	private inline function get_alwaysOnTop():Bool return __alwaysOnTop ?? host.alwaysOnTop;

	private function set_alwaysOnTop(value:Bool):Bool
	{
		// Kept where the window system can keep it; elsewhere it stays false, as Lime's does
		if (host.events.closed || host.operations.setAlwaysOnTop == null) return __alwaysOnTop = false;
		host.operations.setAlwaysOnTop(value);
		return __alwaysOnTop = value;
	}
	#end

	private inline function get_opacity():Float return host.operations.getOpacity == null ? 1.0 : host.operations.getOpacity();
	private function set_opacity(value:Float):Float
	{
		if (!host.events.closed && host.operations.setOpacity != null) host.operations.setOpacity(value);
		return value;
	}
	private inline function get_fullscreen():Bool
		return !host.events.closed && host.operations.getFullscreen != null && host.operations.getFullscreen();
	private inline function set_fullscreen(value:Bool):Bool
		return !host.events.closed && host.operations.setFullscreen != null && host.operations.setFullscreen(value);
	private inline function get_maximized():Bool return host.operations.getPlacement != null && host.operations.getPlacement() == Maximized;
	private inline function get_minimized():Bool return host.operations.getPlacement != null && host.operations.getPlacement() == Minimized;
	private inline function set_maximized(value:Bool):Bool
		return !host.events.closed && host.operations.setPlacement != null && host.operations.setPlacement(value ? Maximized : Normal) == Maximized;
	private inline function set_minimized(value:Bool):Bool
		return !host.events.closed && host.operations.setPlacement != null && host.operations.setPlacement(value ? Minimized : Normal) == Minimized;
	private inline function get_borderless():Bool return host.borderless;
	private inline function set_borderless(value:Bool):Bool return host.setBorderless(value);
	private inline function get_resizable():Bool return host.resizable;
	private inline function set_resizable(value:Bool):Bool return host.setResizable(value);
	private inline function get_minWidth():Int return Std.int(host.minimumSize?.width ?? 0);
	private inline function get_minHeight():Int return Std.int(host.minimumSize?.height ?? 0);
	private inline function get_maxWidth():Int return Std.int(host.maximumSize?.width ?? 0x7FFFFFFF);
	private inline function get_maxHeight():Int return Std.int(host.maximumSize?.height ?? 0x7FFFFFFF);
	private inline function get_title():String return host.operations.getTitle();
	private inline function set_title(value:String):String return host.operations.setTitle(value);
	private inline function get_visible():Bool return host.operations.getVisible();
	private inline function set_visible(value:Bool):Bool return host.operations.setVisible(value);
	private inline function get_width():Int return host.operations.measure().width;
	private inline function get_height():Int return host.operations.measure().height;
	private inline function get_scale():Float return host.operations.measure().scale;
	@:noCompletion private function get___backend():lime._internal.backend.flight.LimeWindowBackend
	{
		if (__backendShim == null) __backendShim = new lime._internal.backend.flight.LimeWindowBackend(this);
		return __backendShim;
	}

	private inline function get_textInputEnabled():Bool return host.operations.textInputEnabled();
	private inline function set_textInputEnabled(value:Bool):Bool return host.operations.setTextInputEnabled(value);

	private function set_minWidth(value:Int):Int
	{
		setMinSize(value, minHeight);
		return minWidth;
	}

	private function set_minHeight(value:Int):Int
	{
		setMinSize(minWidth, value);
		return minHeight;
	}

	private function set_maxWidth(value:Int):Int
	{
		setMaxSize(value, maxHeight);
		return maxWidth;
	}

	private function set_maxHeight(value:Int):Int
	{
		setMaxSize(maxWidth, value);
		return maxHeight;
	}

	public function setTextInputRect(value:Rectangle):Rectangle
	{
		if (!host.events.closed && host.operations.setTextInputRect != null) host.operations.setTextInputRect(value);
		return value;
	}

	private function set_width(value:Int):Int
	{
		resize(value, height);
		return width;
	}

	private function set_height(value:Int):Int
	{
		resize(width, value);
		return height;
	}
}
