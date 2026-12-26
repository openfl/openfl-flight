package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
#if openfl_flight_desktop_input
import lime._internal.flight.FlightDesktopPointerInput.FlightDesktopPointerEvent;
import lime._internal.flight.WindowHost.WindowMouseAction;
import lime._internal.flight.WindowHost.WindowTouchAction;
#end
#if openfl_flight_desktop_keyboard
import lime._internal.flight.FlightDesktopKeyboardInput.FlightDesktopKeyboardEvent;
#end

/** Owns the record queues for one Flight desktop window. **/
#if cpp
@:cppFileCode('#include "flight_ffi.h"')
#end
@:noCompletion
@:unreflective
class DesktopInput
{
	public static var current(get, never):DesktopInput;
	private static final attached:Array<DesktopInput> = [];

	private static inline function get_current():DesktopInput return attached[0];

	public final events = new WindowEvents();
	public var window(default, set):WindowHost;
	private var sdl:flight.SdlGlHost;
	private var winit:flight.WinitHost;
	#if openfl_flight_desktop_input
	private var pointerInput:FlightDesktopPointerInput;
	private final pointer = new HostSignal<FlightDesktopPointerEvent>();
	private var releaseWindowPointer:Void->Void;
	#end
	#if openfl_flight_desktop_keyboard
	private var keyboardInput:FlightDesktopKeyboardInput;
	private final keyboard = new HostSignal<FlightDesktopKeyboardEvent>();
	#end

	public static function attach(sdl:flight.SdlGlHost, winit:flight.WinitHost):DesktopInput
	{
		final input = new DesktopInput();
		input.sdl = sdl;
		input.winit = winit;
		attached.push(input);
		return input;
	}

	private function new() {}

	private function set_window(value:WindowHost):WindowHost
	{
		if (window == value) return value;
		#if openfl_flight_desktop_input
		final release = value == null ? null : subscribePointer(event -> publishWindowPointer(value, event));
		if (releaseWindowPointer != null) releaseWindowPointer();
		releaseWindowPointer = release;
		#end
		return window = value;
	}

	#if openfl_flight_desktop_input
	private function publishWindowPointer(target:WindowHost, event:FlightDesktopPointerEvent):Void
	{
		final contact = event.contact;
		if (contact != null)
		{
			if (target.touch.isEmpty()) return;
			final metrics = target.operations.measure();
			if (metrics.width == 0 || metrics.height == 0) return;
			final action:WindowTouchAction = switch (event.action)
			{
				case DOWN: START;
				case MOVE: WindowTouchAction.MOVE;
				case UP: END;
				case CANCEL: WindowTouchAction.CANCEL;
				default: return;
			};
			target.touch.dispatch({action: action, id: contact.fingerId, device: contact.deviceId,
				x: event.x / metrics.width, y: event.y / metrics.height, pressure: contact.pressure,
				dx: winit == null ? contact.dx / metrics.width : null, dy: winit == null ? contact.dy / metrics.height : null});
			return;
		}
		if (target.mouse.isEmpty()) return;
		final action:WindowMouseAction = switch (event.action)
		{
			case ENTER, LEAVE: Boundary(event.action == ENTER);
			case DOWN, UP: Button(event.action == DOWN, event.button, event.x, event.y);
			case MOVE: Move(event.x, event.y);
			case RELATIVE_MOVE: MoveRelative(event.deltaX, event.deltaY);
			case WHEEL:
				final sign = winit == null ? 1 : -1;
				Wheel(event.deltaX * sign, event.deltaY * sign, UNKNOWN);
			case CANCEL: null;
		};
		if (action != null) target.mouse.dispatch({action: action, preventDefault: null});
	}

	public function subscribePointer(listener:FlightDesktopPointerEvent->Void):Void->Void
	{
		events.checkOpen();
		if (pointerInput == null) pointerInput = FlightDesktopPointerInput.attach(sdl, winit);
		final unsubscribe = pointer.subscribe(listener);
		return () -> {
			unsubscribe();
			if (pointer.isEmpty()) detachPointer();
		};
	}

	private function detachPointer():Void
	{
		if (pointerInput == null) return;
		pointerInput.close();
		pointerInput = null;
	}
	#end

	#if openfl_flight_desktop_keyboard
	public function subscribeKeyboard(listener:FlightDesktopKeyboardEvent->Void):Void->Void
	{
		events.checkOpen();
		if (keyboardInput == null)
		{
			keyboardInput = FlightDesktopKeyboardInput.attach(sdl, winit);
			#if openfl_flight_desktop_keyboard_text_input
			if (!textInput) keyboardInput.setTextInput(false);
			#end
		}
		final unsubscribe = keyboard.subscribe(listener);
		return () -> {
			unsubscribe();
			if (keyboard.isEmpty()) detachKeyboard();
		};
	}

	#if openfl_flight_desktop_keyboard_text_input
	private var textInput = true;

	/**
		Whether the window takes text and compositions, which the host gives (and starts its text input or IME for)
		only while it does. On by default; a frontend that turns text input on and off, as Lime's does, sets it.
	**/
	public function setTextInput(enabled:Bool):Void
	{
		textInput = enabled;
		if (keyboardInput != null) keyboardInput.setTextInput(enabled);
	}
	#end

	private function detachKeyboard():Void
	{
		if (keyboardInput == null) return;
		keyboardInput.close();
		keyboardInput = null;
	}
	#end

	/** Drains a single native queue per lane after the host pump returns its window borrow. **/
	public function drain():Void
	{
		#if openfl_flight_desktop_input
		if (pointerInput != null) pointerInput.drain(pointer.dispatch);
		#end
		#if openfl_flight_desktop_keyboard
		if (keyboardInput != null) keyboardInput.drain(keyboard.dispatch);
		#end
	}

	public function detach():Void
	{
		#if openfl_flight_desktop_input
		pointer.clear();
		detachPointer();
		#end
		#if openfl_flight_desktop_keyboard
		keyboard.clear();
		detachKeyboard();
		#end
	}

	public function close():Void
	{
		window = null;
		detach();
		sdl = null;
		winit = null;
		attached.remove(this);
		events.close();
	}
}
#end
