package lime.app;

import flighthost.WindowHost;
import lime.ui.Gamepad;
import lime.ui.GamepadAxis;
import lime.ui.GamepadButton;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import lime.ui.MouseButton;
import lime.ui.MouseWheelMode;
import lime.ui.Touch;
import lime.ui.Window;

/** The application and modules associated with the active Flight window. **/
@:access(lime.ui.Window)
@:allow(lime._internal.backend.flight.ApplicationBootstrap)
class Application extends Module
{
	public static var current(default, null):Application;

	public var meta:Map<String, String>;
	public var modules(default, null):Array<IModule>;
	public var onUpdate = new Event<Int->Void>();
	public var onCreateWindow = new Event<Window->Void>();
	public var window(get, null):Window;
	public var windows(get, null):Array<Window>;

	@:noCompletion private var __window:Window;
	@:noCompletion private final __windows:Array<Window> = [];
	private var touchCallbacksAttached = false;
	private var gamepadCallbacksAttached = false;
	private final gamepadCallbacks = new Map<Gamepad, Void->Void>();

	private static function __init__():Void
	{
		WindowHost.observeOpened((host, metadata) -> bindHost(host, metadata));
	}

	private static function bindHost(host:WindowHost, metadata:Map<String, String>):Application
	{
		final application = current == null ? new Application() : current;
		if (metadata != null) application.meta = metadata;
		application.bind(host);
		return application;
	}

	public function new()
	{
		super();
		if (current == null) current = this;
		meta = new Map();
		modules = [];
		onUpdate.add(update);
		attachTouchCallbacks();
		attachGamepadCallbacks();
		onExit.add(_ -> {
			detachTouchCallbacks();
			detachGamepadCallbacks();
		}, false, -1000);
	}

	public function addModule(module:IModule):Void
	{
		module.__registerLimeModule(this);
		modules.push(module);
	}

	public function removeModule(module:IModule):Void
	{
		if (module == null) return;
		module.__unregisterLimeModule(this);
		modules.remove(module);
	}

	public function onGamepadAxisMove(gamepad:Gamepad, axis:GamepadAxis, value:Float):Void {}
	public function onGamepadButtonDown(gamepad:Gamepad, button:GamepadButton):Void {}
	public function onGamepadButtonUp(gamepad:Gamepad, button:GamepadButton):Void {}
	public function onGamepadConnect(gamepad:Gamepad):Void {}
	public function onGamepadDisconnect(gamepad:Gamepad):Void {}
	public function onKeyDown(keyCode:KeyCode, modifier:KeyModifier):Void {}
	public function onKeyUp(keyCode:KeyCode, modifier:KeyModifier):Void {}
	public function onMouseDown(x:Float, y:Float, button:MouseButton):Void {}
	public function onMouseMove(x:Float, y:Float):Void {}
	public function onMouseMoveRelative(x:Float, y:Float):Void {}
	public function onMouseUp(x:Float, y:Float, button:MouseButton):Void {}
	public function onMouseWheel(deltaX:Float, deltaY:Float, deltaMode:MouseWheelMode):Void {}
	public function onTextInput(text:String):Void {}
	public function onTouchCancel(touch:Touch):Void {}
	public function onTouchEnd(touch:Touch):Void {}
	public function onTouchMove(touch:Touch):Void {}
	public function onTouchStart(touch:Touch):Void {}
	public function onWindowClose():Void {}
	public function onWindowCreate():Void {}
	public function onWindowFocusIn():Void {}
	public function onWindowFocusOut():Void {}
	public function onWindowResize(width:Int, height:Int):Void {}
	public function update(deltaTime:Int):Void {}

	private function bind(host:WindowHost):Window
	{
		for (window in __windows) if (window.host == host) return window;
		attachTouchCallbacks();
		attachGamepadCallbacks();
		final window = new Window(this, host);
		__windows.push(window);
		final primary = __window == null;
		if (primary) bindPrimary(window);
		window.onClose.add(() -> {
			if (__window == window) onWindowClose();
		}, false, -10000);
		host.update.subscribe(deltaTime -> onUpdate.dispatch(deltaTime));
		host.events.subscribeClose(() -> {
			__windows.remove(window);
			if (__window == window) bindPrimary(__windows[0]);
			if (__windows.length == 0) onExit.dispatch(host.operations.exitCode());
		});
		if (primary) onWindowCreate();
		onCreateWindow.dispatch(window);
		Gamepad.__start();
		return window;
	}

	private function attachGamepadCallbacks():Void
	{
		if (gamepadCallbacksAttached) return;
		gamepadCallbacksAttached = true;
		Gamepad.onConnect.add(handleGamepadConnect);
		for (gamepad in Gamepad.devices) handleGamepadConnect(gamepad);
	}

	private function detachGamepadCallbacks():Void
	{
		gamepadCallbacksAttached = false;
		Gamepad.onConnect.remove(handleGamepadConnect);
		for (release in gamepadCallbacks) release();
		gamepadCallbacks.clear();
	}

	private function handleGamepadConnect(gamepad:Gamepad):Void
	{
		onGamepadConnect(gamepad);
		if (!gamepad.connected || !gamepadCallbacksAttached) return;
		final axisMove = onGamepadAxisMove.bind(gamepad);
		final buttonDown = onGamepadButtonDown.bind(gamepad);
		final buttonUp = onGamepadButtonUp.bind(gamepad);
		final releaseControls = () -> {
			gamepad.onAxisMove.remove(axisMove);
			gamepad.onButtonDown.remove(buttonDown);
			gamepad.onButtonUp.remove(buttonUp);
		};
		final disconnect = () -> {
			gamepadCallbacks.remove(gamepad);
			releaseControls();
			onGamepadDisconnect(gamepad);
		};
		gamepad.onAxisMove.add(axisMove);
		gamepad.onButtonDown.add(buttonDown);
		gamepad.onButtonUp.add(buttonUp);
		gamepad.onDisconnect.add(disconnect, true);
		gamepadCallbacks.set(gamepad, () -> {
			releaseControls();
			gamepad.onDisconnect.remove(disconnect);
		});
	}

	private function attachTouchCallbacks():Void
	{
		if (touchCallbacksAttached) return;
		touchCallbacksAttached = true;
		Touch.onCancel.add(onTouchCancel);
		Touch.onEnd.add(onTouchEnd);
		Touch.onMove.add(onTouchMove);
		Touch.onStart.add(onTouchStart);
	}

	private function detachTouchCallbacks():Void
	{
		touchCallbacksAttached = false;
		Touch.onCancel.remove(onTouchCancel);
		Touch.onEnd.remove(onTouchEnd);
		Touch.onMove.remove(onTouchMove);
		Touch.onStart.remove(onTouchStart);
	}

	private function bindPrimary(window:Window):Void
	{
		final previous = __window;
		if (previous != null)
		{
			previous.onFocusIn.remove(onWindowFocusIn);
			previous.onFocusOut.remove(onWindowFocusOut);
			previous.onKeyDown.remove(onKeyDown);
			previous.onKeyUp.remove(onKeyUp);
			previous.onMouseDown.remove(onMouseDown);
			previous.onMouseMove.remove(onMouseMove);
			previous.onMouseMoveRelative.remove(onMouseMoveRelative);
			previous.onMouseUp.remove(onMouseUp);
			previous.onMouseWheel.remove(onMouseWheel);
			previous.onResize.remove(onWindowResize);
			previous.onTextInput.remove(onTextInput);
		}
		__window = window;
		if (window == null) return;
		window.onFocusIn.add(onWindowFocusIn);
		window.onFocusOut.add(onWindowFocusOut);
		window.onKeyDown.add(onKeyDown);
		window.onKeyUp.add(onKeyUp);
		window.onMouseDown.add(onMouseDown);
		window.onMouseMove.add(onMouseMove);
		window.onMouseMoveRelative.add(onMouseMoveRelative);
		window.onMouseUp.add(onMouseUp);
		window.onMouseWheel.add(onMouseWheel);
		window.onResize.add(onWindowResize);
		window.onTextInput.add(onTextInput);
	}

	@:noCompletion private inline function get_window():Window return __window;
	@:noCompletion private inline function get_windows():Array<Window> return __windows;
}
