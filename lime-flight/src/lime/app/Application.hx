package lime.app;

import flighthost.WindowHost;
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

	public function new()
	{
		super();
		if (current == null) current = this;
		meta = new Map();
		modules = [];
		onUpdate.add(update);
	}

	public function addModule(module:IModule):Void
	{
		if (modules.contains(module)) return;
		modules.push(module);
		module.__registerLimeModule(this);
	}

	public function removeModule(module:IModule):Void
	{
		if (modules.remove(module)) module.__unregisterLimeModule(this);
	}

	public function update(deltaTime:Int):Void {}

	private function bind(host:WindowHost):Window
	{
		for (window in __windows) if (window.host == host) return window;
		final window = new Window(this, host);
		__windows.push(window);
		if (__window == null) __window = window;
		host.update.subscribe(deltaTime -> onUpdate.dispatch(deltaTime));
		host.events.subscribeClose(() -> {
			__windows.remove(window);
			if (__window == window) __window = __windows[0];
			if (__windows.length == 0) onExit.dispatch(host.operations.exitCode());
		});
		onCreateWindow.dispatch(window);
		return window;
	}

	@:noCompletion private inline function get_window():Window return __window;
	@:noCompletion private inline function get_windows():Array<Window> return __windows;
}
