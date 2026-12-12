package lime.ui;

import flighthost.WindowHost;
import flighthost.WindowHost.WindowMouse;
import flighthost.WindowHost.WindowTouch;
import flighthost.WindowHost.WindowWheelMode;
import lime.app.Application;
import lime.app.Event;
import lime.graphics.RenderContext;
import lime.math.Rectangle;
#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
import lime.graphics.opengl.GL;
#end

@:allow(lime.app.Application)
class Window
{
	public var application(default, null):Application;
	public var borderless(get, set):Bool;
	public var context(default, null):RenderContext;
	public var element(default, null):#if (js && html5) js.html.Element #else Dynamic #end;
	public var frameRate(get, set):Float;
	public var fullscreen(get, set):Bool;
	public var hidden(get, null):Bool;
	public var id(default, null):Int;
	public var maxHeight(get, set):Int;
	public var maxWidth(get, set):Int;
	public var minHeight(get, set):Int;
	public var minWidth(get, set):Int;
	public var parameters:Dynamic;
	public var resizable(get, set):Bool;
	public var title(get, set):String;
	public var visible(get, set):Bool;
	public var width(get, set):Int;
	public var height(get, set):Int;
	public var x(get, set):Int;
	public var y(get, set):Int;
	public var scale(get, null):Float;
	public var textInputEnabled(get, set):Bool;
	public var onClose(default, null) = new Event<Void->Void>();
	public var onFocusIn(default, null) = new Event<Void->Void>();
	public var onFocusOut(default, null) = new Event<Void->Void>();
	public var onFullscreen(default, null) = new Event<Void->Void>();
	public var onResize(default, null) = new Event<Int->Int->Void>();
	public var onKeyDown(default, null) = new Event<KeyCode->KeyModifier->Void>();
	public var onKeyUp(default, null) = new Event<KeyCode->KeyModifier->Void>();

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
	public var onTextInput(default, null) = new Event<String->Void>();

	private final host:WindowHost;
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

	private function new(application:Application, host:WindowHost)
	{
		this.application = application;
		this.host = host;
		id = nextId++;
		parameters = host.parameters;
		element = host.element;
		context = wrapContext(host.operations.context());
		#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
		if (GL.context == null && GL.supports(context)) GL.use(context);
		#end
		host.events.subscribeFocus(focused -> {
			if (focused) onFocusIn.dispatch() else onFocusOut.dispatch();
		});
		host.resized.subscribe(metrics -> onResize.dispatch(metrics.width, metrics.height));
		host.moved.subscribe(position -> onMove.dispatch(position.x, position.y));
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
		host.events.subscribeClose(() -> {
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			updateGL(null);
			#end
			context = null;
			touches.clear();
			touchPool.resize(0);
			#if (js && html5)
			primaryTouch = null;
			#end
			if (!requestingClose) onClose.dispatch();
		});
	}

	private function wrapContext(value:flighthost.RenderContext):RenderContext
	{
		return value == null ? null : (value : RenderContext).bindWindow(this);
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
		final canceled = switch (mouse.action)
		{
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

	public function resize(width:Int, height:Int):Void
	{
		if (host.events.closed) return;
		host.operations.resize(clampSize(width, minWidth, maxWidth), clampSize(height, minHeight, maxHeight));
	}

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

	public function move(x:Int, y:Int):Void
	{
		if (host.events.closed) return;
		if (host.operations.move != null) host.operations.move(x, y);
		logicalX = x;
		logicalY = y;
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
	private inline function get_fullscreen():Bool
		return !host.events.closed && host.operations.getFullscreen != null && host.operations.getFullscreen();
	private inline function set_fullscreen(value:Bool):Bool
		return !host.events.closed && host.operations.setFullscreen != null && host.operations.setFullscreen(value);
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

	#if (js && html5)
	public function setTextInputRect(value:Rectangle):Rectangle
	{
		host.operations.setTextInputRect(value);
		return value;
	}
	#end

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
