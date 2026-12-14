package openfl.display;

#if openfl_flight_web
import flight.esm.HostWeb;
import flight.esm.types.host_web.Types.WebHost as FlightHost;
#elseif !openfl_flight_native_host
import flight.types.ApplicationWindow as FlightApplicationWindow;
import flight.types.Host as FlightHost;
import flight.types.WindowBackend as FlightWindowBackend;
import flight.types.WindowOptions as FlightWindowOptions;
#if (js && html5)
import flight.HostWeb as FlightHostWeb;
#elseif (clay && sys)
import flight.hostClay.HostClay as FlightHostClay;
#elseif ((!lime_flight && lime) && sys)
import flight.hostLime.HostLime as FlightHostLime;
#end
#end
import openfl.events.Event;
#if ((!lime_flight && lime) && !openfl_flight_native_host)
import lime.app.Application as LimeApplication;
import lime.graphics.RenderContext;
import lime.ui.WindowAttributes;
#end
#if ((sys || air) && (!flash_doc_gen || air_doc_gen))
import openfl.desktop.NativeApplication;
#end
#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
import openfl.display.NativeWindow;
import openfl.display.NativeWindowInitOptions;
import openfl.events.InvokeEvent;
#end

/**
	The Application class is a Lime Application instance that uses
	OpenFL Window by default when a new window is created.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.DisplayObject)
@:access(openfl.display.LoaderInfo)
@:access(openfl.display.Window)
#if openfl_flight_native_host
@:allow(openfl.display.NativeWindow)
@:allow(openfl.display.Window)
@:allow(openfl.desktop.NativeApplication)
#end
#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
@:access(openfl.display.NativeWindowInitOptions)
#end
@SuppressWarnings("checkstyle:FieldDocComment")
class Application #if ((!lime_flight && lime) && !openfl_flight_native_host) extends LimeApplication #end
{
	#if openfl_flight_native_host
	private var __desktopExitCode:Null<Int>;
	private var __desktopHasOpenedWindow:Bool = false;
	private final __desktopWindows:Array<Window> = [];
	#else
	@:noCompletion private static var __flightHost:FlightHost;
	#end

	#if ((!lime_flight && lime) && !openfl_flight_native_host)
	public static var current(get, never):Application;

	private static function get_current()
	{
		return cast(LimeApplication.current, Application);
	}
	#else
	public static var current:Application;

	public var meta:Map<String, String> = new Map();
	public var window:Window;
	#if (openfl_flight_web || openfl_flight_native_host)
	/** Mirrors the update event inherited from Lime when using the Flight host. **/
	@:noCompletion public var onUpdate = new flighthost.Event<Int->Void>();
	#end

	@SuppressWarnings("checkstyle:Dynamic")
	public function createWindow(attributes:Dynamic):Window
	{
		#if openfl_flight_native_host
		var created = __createDesktopWindow(attributes);
		var options = new NativeWindowInitOptions();
		options.__window = created;
		if (attributes != null && Reflect.hasField(attributes, "resizable")) options.resizable = Reflect.field(attributes, "resizable") == true;
		new NativeWindow(options);
		created.__publishSharedWindow(meta);
		return created;
		#else
		var created = new Window(this, attributes);
		if (window == null) window = created;
		#if openfl_flight_web
		created.__publishSharedWindow(meta);
		#end
		return created;
		#end
	}
	#if openfl_flight_native_host
	private function __createDesktopWindow(attributes:Dynamic):Window
	{
		final previous = current;
		current = this;
		try
		{
			final created = new Window(this, attributes);
			__desktopWindows.push(created);
			if (window == null) window = created;
			__desktopHasOpenedWindow = true;
			return created;
		}
		catch (error:Dynamic)
		{
			current = previous;
			throw error;
		}
	}

	public function exec():Int
	{
		try
		{
			return __runDesktop();
		}
		catch (error:Dynamic)
		{
			for (active in __desktopWindows.copy()) active.__closeDesktopWindow();
			throw error;
		}
	}

	private function __runDesktop():Int
	{
		final events = sys.thread.Thread.current().events;
		while (__desktopHasOpenedWindow && __desktopExitCode == null)
		{
			for (active in __desktopWindows.copy()) active.__pumpDesktop();
			final next = events.progress();
			if (__desktopExitCode != null) break;
			if (__desktopWindows.length > 0)
			{
				var nextFrame = Math.POSITIVE_INFINITY;
				for (active in __desktopWindows.copy())
					nextFrame = Math.min(nextFrame, active.__advanceDesktopFrame());
				final remaining = nextFrame - haxe.Timer.stamp();
				if (__desktopExitCode == null && __desktopWindows.length > 0 && remaining > 0 && Math.isFinite(remaining)) Sys.sleep(remaining);
				continue;
			}

			// A rejected automatic exit leaves the Haxe event loop running between windows.
			switch (next)
			{
				case Now:
				case Never | AnyTime(null): events.wait();
				case At(time) | AnyTime(time): events.wait(Math.max(0, time - Sys.time()));
			}
		}
		return __desktopExitCode ?? 0;
	}

	private function __requestDesktopExit(code:Int):Void
	{
		if (__desktopExitCode != null) return;
		__desktopExitCode = code;
		for (active in __desktopWindows.copy())
		{
			final nativeWindow = active.stage?.nativeWindow;
			if (nativeWindow != null) nativeWindow.close(); else active.close();
		}
	}

	private function __forgetDesktopWindow(closed:Window):Void
	{
		__desktopWindows.remove(closed);
		if (window == closed) window = __desktopWindows[0];
	}
	#end
	#end

	public function new()
	{
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		super();
		#else
		if (current == null) current = this;
		#end

		// TODO (Flight): connect the application to Flight's display root.
	}

	#if !openfl_flight_native_host
	@:noCompletion private static function __getFlightHost(application:Application):FlightHost
	{
		if (__flightHost != null) return __flightHost;

		#if openfl_flight_web
		__flightHost = HostWeb.webHost;
		#elseif (js && html5)
		__flightHost = cast FlightHostWeb.webHost;
		#elseif (clay && sys)
		var host = FlightHostClay.createClayHost();
		host.window = __createFallbackWindowBackend();
		__flightHost = cast host;
		#elseif ((!lime_flight && lime) && sys)
		__flightHost = cast FlightHostLime.createLimeHost(application);
		#else
		__flightHost = cast {window: __createFallbackWindowBackend()};
		#end

		return __flightHost;
	}

	#if !openfl_flight_web
	@:noCompletion private static inline function __hasFlightWindowHost():Bool
	{
		#if ((js && html5) || ((!lime_flight && lime) && sys))
		return true;
		#else
		return false;
		#end
	}

	@:noCompletion private static function __createFallbackWindowBackend():FlightWindowBackend
	{
		return {
			open: function(_window:FlightApplicationWindow, _options:FlightWindowOptions):Bool return true,
			close: function(_window:FlightApplicationWindow):Void {},
			focus: function(_window:FlightApplicationWindow):Void {},
			show: function(_window:FlightApplicationWindow):Void {},
			hide: function(_window:FlightApplicationWindow):Void {},
			setPosition: function(_window:FlightApplicationWindow, _x:Float, _y:Float):Void {},
			setSize: function(_window:FlightApplicationWindow, _width:Float, _height:Float):Void {},
			setTitle: function(_window:FlightApplicationWindow, _title:String):Void {},
			setFullscreen: function(_window:FlightApplicationWindow, _fullscreen:Bool):Void {},
			setParent: function(_window:FlightApplicationWindow, _parent:Null<FlightApplicationWindow>):Void {},
			setMinimumSize: function(_window:FlightApplicationWindow, _width:Float, _height:Float):Void {},
			setMaximumSize: function(_window:FlightApplicationWindow, _width:Float, _height:Float):Void {},
			minimize: function(_window:FlightApplicationWindow):Void {},
			maximize: function(_window:FlightApplicationWindow):Void {},
			restore: function(_window:FlightApplicationWindow):Void {}
		};
	}
	#end
	#end

	#if ((!lime_flight && lime) && !openfl_flight_native_host)
	public override function createWindow(attributes:WindowAttributes):Window
	{
		var window = new Window(this, attributes);

		__windows.push(window);
		__windowByID.set(window.id, window);

		window.onClose.add(__onWindowClose.bind(window), false, -10000);

		if (__window == null)
		{
			__window = window;

			#if (sys && !flash)
			window.__attachFlightWindow();
			#end

			window.onActivate.add(onWindowActivate);
			window.onRenderContextLost.add(onRenderContextLost);
			window.onRenderContextRestored.add(onRenderContextRestored);
			window.onDeactivate.add(onWindowDeactivate);
			window.onDropFile.add(onWindowDropFile);
			window.onEnter.add(onWindowEnter);
			window.onExpose.add(onWindowExpose);
			window.onFocusIn.add(onWindowFocusIn);
			window.onFocusOut.add(onWindowFocusOut);
			window.onFullscreen.add(onWindowFullscreen);
			window.onKeyDown.add(onKeyDown);
			window.onKeyUp.add(onKeyUp);
			window.onLeave.add(onWindowLeave);
			window.onMinimize.add(onWindowMinimize);
			window.onMouseDown.add(onMouseDown);
			window.onMouseMove.add(onMouseMove);
			window.onMouseMoveRelative.add(onMouseMoveRelative);
			window.onMouseUp.add(onMouseUp);
			window.onMouseWheel.add(onMouseWheel);
			window.onMove.add(onWindowMove);
			window.onRender.add(render);
			window.onResize.add(onWindowResize);
			window.onRestore.add(onWindowRestore);
			window.onTextEdit.add(onTextEdit);
			window.onTextInput.add(onTextInput);

			onWindowCreate();

			#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
			var initOptions = new NativeWindowInitOptions();
			initOptions.__window = cast __window;
			new NativeWindow(initOptions);
			#end
		}

		onCreateWindow.dispatch(window);

		return window;
	}

	public override function render(context:RenderContext):Void
	{
		if (__window != null) cast(__window, Window).__renderFlight(context);
	}

	@:noCompletion override public function exec():Int
	{
		#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
		// wait for the first update to dispatch invoke event
		// to ensure that the document class constructor has completed
		onUpdate.add(function(delta:Int):Void
		{
			if (NativeApplication.nativeApplication.hasEventListener(InvokeEvent.INVOKE))
			{
				var args = Sys.args();
				var cwd = new openfl.filesystem.File(Sys.getCwd());
				var invokeEvent = new openfl.events.InvokeEvent(InvokeEvent.INVOKE, false, false, cwd, args);
				NativeApplication.nativeApplication.dispatchEvent(invokeEvent);
			}
		}, true);
		#end

		return super.exec();
	}
	#end

	#if (openfl_flight_native_host || (!lime_flight && lime >= "8.1.0"))
	@:noCompletion #if !openfl_flight_native_host override #end private function __checkForAllWindowsClosed():Void
	{
		#if openfl_flight_native_host
		if (__desktopWindows.length != 0 || __desktopExitCode != null || NativeApplication.nativeApplication.openedWindows.length != 0) return;
		#else
		if (__windows.length > 0)
		{
			return;
		}
		#end
		#if ((sys || air) && (!flash_doc_gen || air_doc_gen))
		if (!NativeApplication.nativeApplication.autoExit)
		{
			return;
		}
		#end
		#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
		var exitingEvent = new Event(Event.EXITING, false, true);
		var result = NativeApplication.nativeApplication.dispatchEvent(exitingEvent);
		if (!result)
		{
			return;
		}
		#end
		#if openfl_flight_native_host
		if (__desktopWindows.length == 0) __requestDesktopExit(0);
		#else
		super.__checkForAllWindowsClosed();
		#end
	}
	#end

	#if ((!lime_flight && lime >= "8.1.0") && !openfl_flight_native_host)
	@:noCompletion override private function __onModuleExit(code:Int):Void
	{
		if (onExit.canceled)
		{
			return;
		}
		// TODO (Flight): clear the Flight application singleton.
		super.__onModuleExit(code);
	}
	#end
}
