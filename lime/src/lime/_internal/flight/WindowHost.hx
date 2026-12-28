package lime._internal.flight;

import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import lime._internal.flight.HostRenderContext as RenderContext;

typedef WindowMetrics =
{
	final width:Int;
	final height:Int;
	final scale:Float;
}

typedef WindowPosition =
{
	final x:Int;
	final y:Int;
}

typedef WindowSizeLimit =
{
	final width:Float;
	final height:Float;
}

enum WindowPlacement
{
	Normal;
	Minimized;
	Maximized;
}

enum abstract WindowNotification(Int) from Int
{
	var Activate = 1;
	var Deactivate = 2;
	var Show = 3;
	var Hide = 4;
	var Expose = 5;
	var Minimize = 6;
	var Maximize = 7;
	var Restore = 8;
	var FocusIn = 9;
	var FocusOut = 10;
}

/** A part of a drop on the window, in order: the start, the files or the text dropped, then the end. **/
enum WindowDrop
{
	Start;
	File(path:String);
	Text(text:String);
	End;
}

typedef WindowHostAttributes =
{
	@:optional var parameters:Dynamic;
	@:optional var element:Dynamic;
	@:optional var borderless:Bool;
	@:optional var resizable:Bool;
	@:optional var alwaysOnTop:Bool;
	/** "system", "light" or "dark", as the window was asked to open with **/
	@:optional var appearance:String;
}

typedef WindowKey =
{
	final down:Bool;
	final code:KeyCode;
	final modifier:KeyModifier;
	@:optional final preventDefault:Void->Void;
	/** When the platform took the input, on the clock of System.getTimer(), where it says **/
	@:optional final timestamp:Int;
}

typedef WindowTextEdit =
{
	final text:String;
	final start:Int;
	final length:Int;
}

enum WindowMouseAction
{
	Boundary(entered:Bool);
	Button(down:Bool, button:Int, x:Float, y:Float);
	Move(x:Float, y:Float);
	MoveRelative(x:Float, y:Float);
	Wheel(x:Float, y:Float, mode:WindowWheelMode);
}

enum abstract WindowWheelMode(String) from String
{
	var PIXELS = "pixels";
	var LINES = "lines";
	var PAGES = "pages";
	var UNKNOWN = "unknown";
}

typedef WindowMouse =
{
	final action:WindowMouseAction;
	final preventDefault:Void->Void;
	@:optional final clickCount:Int;
	/** For a wheel, the whole steps the platform counted from its fractions, where it counts them itself **/
	@:optional final wheelSteps:{x:Float, y:Float};
	/** When the platform took the input, on the clock of System.getTimer(), where it says **/
	@:optional final timestamp:Int;
}

enum abstract WindowTouchAction(Int)
{
	var START = 0;
	var MOVE = 1;
	var END = 2;
	var CANCEL = 3;
}

typedef WindowTouch =
{
	final action:WindowTouchAction;
	final id:Int;
	final device:Null<Int>;
	final x:Float;
	final y:Float;
	final dx:Null<Float>;
	final dy:Null<Float>;
	final pressure:Float;
	/** When the platform took the input, on the clock of System.getTimer(), where it says **/
	@:optional final timestamp:Int;
}

typedef WindowFrameCapture =
{
	final enable:Void->Void;
	final enableCopy:Void->Void;
	final size:Void->{width:Int, height:Int};
	final read:(Int, Int, Int, Int, haxe.io.Bytes)->Bool;
}

typedef WindowOperations =
{
	final measure:Void->WindowMetrics;
	final context:Void->RenderContext;
	final getFrameRate:Void->Float;
	final setFrameRate:Float->Float;
	final getTitle:Void->String;
	final setTitle:String->String;
	final getVisible:Void->Bool;
	final setVisible:Bool->Bool;
	@:optional final position:Void->WindowPosition;
	/** A software window's last shown frame, as R, G, B, A bytes the size of its image, or null before one is shown **/
	@:optional final shownPixels:Void->Null<haxe.io.Bytes>;
	@:optional final move:(Int, Int)->Void;
	@:optional final focus:Void->Void;
	@:optional final setSizeLimit:(Bool, Int, Int)->Bool;
	@:optional final setBorderless:Bool->Bool;
	@:optional final setResizable:Bool->Bool;
	@:optional final getFullscreen:Void->Bool;
	@:optional final setFullscreen:Bool->Bool;
	@:optional final getPlacement:Void->WindowPlacement;
	@:optional final setPlacement:WindowPlacement->WindowPlacement;
	@:optional final setCursor:WindowCursor->Bool;
	@:optional final setIcon:(haxe.io.Bytes, Int, Int)->Void;
	@:optional final capture:WindowFrameCapture;
	@:optional final getMouseLock:Void->Bool;
	@:optional final setMouseLock:Bool->Void;
	@:optional final displays:DisplayInfo.DisplayOperations;
	@:optional final alert:(String, String)->Void;
	@:optional final getOpacity:Void->Float;
	@:optional final setOpacity:Float->Void;
	@:optional final warpMouse:(Int, Int)->Void;
	@:optional final setAlwaysOnTop:Bool->Void;
	/** Asks for attention: 0 stops, 1 briefly, 2 until focused; whether the window could be flashed **/
	@:optional final flash:Int->Bool;
	/** The object behind the window, which `order` of another window of the same kind takes **/
	@:optional final identity:Dynamic;
	/** Puts the window just above or below another's `identity`, or behind all windows with null; whether it moved **/
	@:optional final order:(Dynamic, Bool)->Bool;
	/** Hands moving (0) or resizing from edges (1 top, 2 bottom, 4 left, 8 right) to the window manager **/
	@:optional final startMoveResize:Int->Bool;
	/** Confines the pointer to the rectangle, or frees it with a width or height of 0 **/
	@:optional final setMouseRect:(Int, Int, Int, Int)->Bool;
	@:optional final setKeyboardGrab:Bool->Bool;
	/** Shows a cursor made of RGBA bytes at an offset, with its width, height, row stride and hot spot **/
	@:optional final setCustomCursor:(haxe.io.Bytes, Int, Int, Int, Int, Int, Int)->Bool;
	/** Sets whether the window minimizes when it loses focus in exclusive fullscreen; null reads it **/
	@:optional final minimizeOnFocusLoss:Null<Bool>->Bool;
	/** Light (1) or dark (2) decorations, or the system's own (0) **/
	@:optional final setAppearance:Int->Bool;
	@:optional final getAppearance:Void->Int;
	/** The system's own window, its display and its kind (Lime's WindowHandleType numbering), or null **/
	@:optional final nativeHandle:Void->{handle:Float, display:Float, kind:Int};
	/** Loses the window's render context as a driver reset would, for tests of loss and restore; false where unsupported **/
	@:optional final forceContextLoss:Void->Bool;
	final resize:(Int, Int)->Void;
	final close:Void->Void;
	final exec:Void->Int;
	final textInputEnabled:Void->Bool;
	final setTextInputEnabled:Bool->Bool;
	@:optional final setTextInputRect:TextInputRectangle->Void;
	/** Tells a keyboard on the screen the kind of text and what its return key says (Lime 8.4); kept only elsewhere **/
	@:optional final setTextInputType:(String, String)->Void;
	final exitCode:Void->Int;
}

/** Operations and events for one already-created Flight window. **/
@:noCompletion
class WindowHost
{
	private static var opened:HostSignal<{window:WindowHost, meta:Map<String, String>}>;
	public final parameters:Dynamic;
	public final element:Dynamic;
	public var stage(default, null):Dynamic;
	public var minimumSize(default, null):WindowSizeLimit;
	public var maximumSize(default, null):WindowSizeLimit;
	public var borderless(default, null):Bool;
	public var resizable(default, null):Bool;
	/** Whether the window was asked to open above other windows, where the window system keeps that **/
	public var alwaysOnTop(default, null):Bool;
	public var appearance(default, null):String;
	public var cursor(default, null):WindowCursor = Auto;
	public final operations:WindowOperations;
	public final events:WindowEvents;
	public final resized = new HostSignal<WindowMetrics>();
	public final moved = new HostSignal<WindowPosition>();
	public final fullscreenChanged = new HostSignal<Bool>();
	public final notifications = new HostSignal<WindowNotification>();
	public final update = new HostSignal<Float>();
	public final render = new HostSignal<RenderContext>();
	/** Whether the last frame `render` gave was canceled, as `onRender.cancel()` does, so it is not shown **/
	public var renderCanceled = false;
	public final renderContextChanged = new HostSignal<RenderContext>();
	public final keyboard = new HostSignal<WindowKey>();
	public final fileDropped = new HostSignal<String>();
	/** Every part of a drop, where the host reports them; the files also go to `fileDropped` **/
	public final drops = new HostSignal<WindowDrop>();
	#if js
	/**
		A facade's own handling of the window's DOM drag events, as a drop target or a drag's source: it returns
		whether it took the event, and the host handles the events it leaves as it otherwise does
	**/
	public var webDragHandler:Null<js.html.DragEvent->Bool>;

	/**
		Keeps the given pixels above the window's content, where the host fits the window to its element, for a
		frontend's menu bar drawn in the element; null where the window is not fitted
	**/
	public var webSetTopInset:Null<Int->Void>;

	/** The canvas whose input reaches the window, set as a `WebInput` is given the window **/
	public var webCanvas(default, null):Null<js.html.CanvasElement>;
	#end
	public final mouse = new HostSignal<WindowMouse>();
	public final touch = new HostSignal<WindowTouch>();
	public final textInput = new HostSignal<String>();
	public final textEdit = new HostSignal<WindowTextEdit>();

	public static function observeOpened(listener:(WindowHost, Map<String, String>)->Void):Void->Void
	{
		if (opened == null) opened = new HostSignal();
		return opened.subscribe(entry -> listener(entry.window, entry.meta));
	}

	public function publish(meta:Map<String, String>):Void
	{
		if (opened != null) opened.dispatch({window: this, meta: meta});
	}

	/** Dispatches a part of a drop by its type, as Lime numbers them: 0 a file, 1 text, 2 the start and 3 the end **/
	public function dispatchDrop(kind:Int, text:String):Void
	{
		switch (kind)
		{
			case 0:
				fileDropped.dispatch(text);
				drops.dispatch(File(text));
			case 1: drops.dispatch(Text(text));
			case 2: drops.dispatch(Start);
			case 3: drops.dispatch(End);
			default:
		}
	}

	public function dispatchKey(down:Bool, code:Int, control:Bool, alt:Bool, shift:Bool, command:Bool, ?preventDefault:Void->Void):Void
	{
		final modifier = (control ? (KeyModifier.CTRL : Int) : 0)
			| (alt ? (KeyModifier.ALT : Int) : 0)
			| (shift ? (KeyModifier.SHIFT : Int) : 0)
			| (command ? (KeyModifier.META : Int) : 0);
		keyboard.dispatch({down: down, code: code, modifier: modifier, preventDefault: preventDefault});
	}

	public function setSizeLimit(minimum:Bool, width:Float, height:Float):Bool
	{
		if (events.closed || (operations.setSizeLimit != null && !operations.setSizeLimit(minimum, Std.int(width), Std.int(height))))
			return false;
		final size:WindowSizeLimit = {width: width, height: height};
		if (minimum) minimumSize = size else maximumSize = size;
		return true;
	}

	public function setBorderless(value:Bool):Bool
	{
		if (!events.closed && (operations.setBorderless == null || operations.setBorderless(value))) borderless = value;
		return borderless;
	}

	public function setResizable(value:Bool):Bool
	{
		if (!events.closed && (operations.setResizable == null || operations.setResizable(value))) resizable = value;
		return resizable;
	}

	public function setCursor(value:WindowCursor):WindowCursor
	{
		if (value != cursor && !events.closed && operations.setCursor != null && operations.setCursor(value)) cursor = value;
		return cursor;
	}

	public function new(events:WindowEvents, operations:WindowOperations, ?attributes:WindowHostAttributes, ?stage:Dynamic)
	{
		this.events = events;
		this.operations = operations;
		parameters = attributes?.parameters;
		element = attributes?.element;
		this.stage = stage;
		borderless = attributes?.borderless == true;
		resizable = attributes?.resizable == true;
		alwaysOnTop = attributes?.alwaysOnTop == true && operations.setAlwaysOnTop != null;
		appearance = attributes?.appearance;
		events.subscribeClose(() -> {
			this.stage = null;
			resized.clear();
			moved.clear();
			fullscreenChanged.clear();
			update.clear();
			render.clear();
			renderContextChanged.clear();
			keyboard.clear();
			mouse.clear();
			touch.clear();
			textInput.clear();
		});
	}
}
