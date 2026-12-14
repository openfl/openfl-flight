package flighthost;

#if (openfl_flight_native_host && (hl || cpp))
import flight.SdlGlHost;
import flight.WinitHost;
#if openfl_flight_desktop_window
import flighthost.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import flighthost.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
#end

enum abstract FlightDesktopBackend(String)
{
	var SDL = "sdl";
	var WINIT = "winit";
}

@:noCompletion
class DesktopWindowCreationError extends haxe.Exception
{
	public final detail:Null<String>;

	public function new(message:String, detail:Null<String> = null)
	{
		super(message);
		this.detail = detail;
	}
}

/**
	Owns one physical window and its input queues. Use on the OS main thread.
	The application owns rendering resources and closes them before destroying the window.
**/
#if cpp
@:cppFileCode('#include "flight_ffi.h"')
#end
@:noCompletion
@:unreflective
class DesktopWindow
{
	public final backend:FlightDesktopBackend;
	public var input(default, null):DesktopInput;
	public var sdlWindow(default, null):SdlGlHost;
	private var winitWindow:WinitHost;
	public var wgpuDevice(default, null):flight.WinitHostWgpuDevice;
	public var renderTarget(default, null):flight.WinitHostRenderTarget;
	public var inputSource(default, null):flight.WinitHostInputSource;
	public var inputIngress(default, null):flight.WinitHostInputIngressCapability;
	public var lifecycle(default, null):flight.WinitHostLifecycleCapability;
	public var appLoop(default, null):flight.WinitHostAppLoopCapability;
	#if openfl_flight_desktop_window
	private var windowGeometry:FlightDesktopWindowGeometry;
	private var canCloseWindow:Void->Bool;
	#end

	public function new(title:String, width:Int, height:Int, visible:Bool, ?backend:FlightDesktopBackend)
	{
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		this.backend = backend ?? #if openfl_flight_winit FlightDesktopBackend.WINIT #else FlightDesktopBackend.SDL #end;
		try
		{
			switch (this.backend)
			{
				case SDL: openSdl(title, width, height, visible);
				case WINIT: openWinit(title, width, height, visible);
			}
			#if openfl_flight_desktop_window
			windowGeometry = FlightDesktopWindowGeometry.attach(sdlWindow, winitWindow);
			#end
			input = DesktopInput.attach(sdlWindow, winitWindow);
		}
		catch (error:haxe.Exception)
		{
			try destroy() catch (cleanupError:Dynamic) throw new haxe.Exception(Std.string(cleanupError), error);
			throw error;
		}
	}

	/** Runs one OS turn, then lets the caller deliver services before dispatching window input. **/
	public function pump(visible:Bool, afterNativePump:Void->Void):Bool
	{
		if (!isOpen()) return false;
		var status = switch (backend)
		{
			case SDL: flight.HostSdl.pumpSdlHost(sdlWindow, null);
			case WINIT: flight.HostWinit.pumpWinitHost(winitWindow, null);
		};
		if (status != 0 && status != 1) throw new haxe.Exception('The Flight $backend event pump is unavailable.');

		afterNativePump();
		if (!isOpen()) return false;
		#if openfl_flight_desktop_window
		#if openfl_flight_desktop_window_notifications
		var notifications:Array<WindowHost.WindowNotification> = null;
		windowGeometry?.drainNotifications(notification -> {
			switch (notification)
			{
				case FocusIn: input.events.updateFocus(true);
				case FocusOut: input.events.updateFocus(false);
				default:
					if (notifications == null) notifications = [];
					notifications.push(notification);
			}
		});
		if (!isOpen()) return false;
		// Activation handlers can reset button state for the click that focused the window.
		input.events.updateFocus(isActive());
		#else
		input.events.updateFocus(visible && isActive());
		#end
		#end
		if (!isOpen()) return false;
		input.drain();
		if (!isOpen()) return false;
		#if openfl_flight_desktop_window
		#if openfl_flight_desktop_window_drop_files
		windowGeometry?.drainFileDrops(path -> input.window?.fileDropped.dispatch(path));
		if (!isOpen()) return false;
		#end
		#if openfl_flight_desktop_window_notifications
		if (notifications != null)
		{
			for (notification in notifications)
			{
				input.window?.notifications.dispatch(notification);
				if (!isOpen()) return false;
			}
		}
		#end
		if (status == 0 && canCloseWindow != null)
		{
			while (windowCommand(FlightDesktopWindowCommand.TAKE_CLOSE_REQUEST))
			{
				if (canCloseWindow()) return false;
			}
		}
		#end
		return status == 0 && isOpen();
	}

	#if openfl_flight_desktop_window
	public function getBounds():FlightDesktopWindowBounds
	{
		if (windowGeometry == null) throw new haxe.Exception("The Flight desktop window is closed.");
		return windowGeometry.getBounds();
	}

	#if openfl_flight_desktop_screens
	public function getScreens():Array<FlightDesktopWindowGeometry.FlightDesktopScreen>
		return windowGeometry == null ? [] : windowGeometry.getScreens();
	#end

	public function resize(width:Int, height:Int):Void
	{
		if (windowGeometry == null) throw new haxe.Exception("The Flight desktop window is closed.");
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		windowGeometry.resize(width, height);
	}

	public inline function isActive():Bool return windowGeometry != null && windowGeometry.isActive();
	public inline function isFullscreen():Bool return windowGeometry != null && windowGeometry.isFullscreen();

	#if openfl_flight_desktop_context_loss
	public inline function watchWgpuLoss(state:flight.WgpuRenderState):Void windowGeometry?.watchWgpuLoss(state);
	public inline function pollContextLoss():Bool return windowGeometry != null && windowGeometry.pollContextLoss();
	public inline function restoreGl():Bool return windowGeometry != null && windowGeometry.restoreGl();
	#if openfl_flight_test_context_loss
	public inline function forceContextLoss():Bool return windowGeometry != null && windowGeometry.forceContextLoss();
	#end
	#end

	#if openfl_flight_desktop_display_modes
	public inline function displayOperations():DisplayInfo.DisplayOperations return windowGeometry?.displayOperations();
	#end

	public inline function setTitle(title:String):Bool return windowGeometry != null && windowGeometry.title(title);

	public inline function windowCommand(command:FlightDesktopWindowCommand, first:Int = 0, second:Int = 0):Bool
		return windowGeometry != null && windowGeometry.command(command, first, second);

	#if openfl_flight_desktop_window_icon
	public inline function setIcon(pixels:haxe.io.Bytes, width:Int, height:Int):Void windowGeometry?.setIcon(pixels, width, height);
	#end

	#if openfl_flight_desktop_window_capture
	public inline function captureOperations():WindowHost.WindowFrameCapture
		return backend == WINIT ? windowGeometry?.captureOperations() : null;
	#end

	#if openfl_flight_desktop_window_mouse_lock
	public inline function getMouseLock():Bool return windowGeometry != null && windowGeometry.getMouseLock();
	public inline function setMouseLock(value:Bool):Void windowGeometry?.setMouseLock(value);
	#end

	#if openfl_flight_desktop_window_controls
	public inline function alert(message:String, title:String):Void windowGeometry?.alert(message, title);
	public inline function getOpacity():Float return windowGeometry == null ? 1.0 : windowGeometry.getOpacity();
	public inline function setOpacity(value:Float):Void windowGeometry?.setOpacity(value);
	public inline function setTextInputRect(bounds:TextInputRectangle):Void windowGeometry?.setTextInputRect(bounds);
	#end

	public function listenForCloseRequests(canClose:Void->Bool):Void
	{
		if (windowCommand(FlightDesktopWindowCommand.WATCH_CLOSE_REQUESTS)) canCloseWindow = canClose;
	}
	#end

	/** Selects the SDL context used by both native Context3D and the display-list pass. **/
	public function makeGlContextCurrent():Bool
		return sdlWindow != null && flight.HostSdl.makeSdlHostGlContextCurrent(sdlWindow);

	public function presentGl():Bool
		return sdlWindow != null && flight.HostSdl.presentSdlHostGl(sdlWindow);

	/** Frees the borrowed native handles. The caller delivers the final input close event after teardown. **/
	public function destroy():Void
	{
		input?.detach();
		#if openfl_flight_desktop_window
		canCloseWindow = null;
		if (windowGeometry != null)
		{
			windowGeometry.close();
			windowGeometry = null;
		}
		#end

		if (sdlWindow != null)
		{
			flight.HostSdl.destroySdlHost(sdlWindow);
			sdlWindow = null;
		}
		if (winitWindow != null && !flight.HostWinit.destroyWinitHost(winitWindow))
			throw new haxe.Exception("Flight could not release the desktop window.");
		winitWindow = null;
		wgpuDevice = null;
		// Winit owns the borrowed render target and capability handles.
		renderTarget = null;
		inputSource = null;
		inputIngress = null;
		lifecycle = null;
		appLoop = null;
	}

	public inline function isOpen():Bool
	{
		return sdlWindow != null || winitWindow != null;
	}

	private function openSdl(title:String, width:Int, height:Int, visible:Bool):Void
	{
		var options = flight.HostSdl.createSdlHostOptions(title, width, height, visible);
		#if openfl_flight_desktop_window
		FlightDesktopWindowGeometry.requestSdlStencil(options);
		#end
		sdlWindow = flight.HostSdl.createSdlHost(options);
		flight.HostSdl.freeSdlHostOptions(options);
		if (sdlWindow != null) return;

		#if hl
		var reason = flight.HostSdl.explainSdlHostFailure();
		#else
		// The generated hxcpp declaration returns a const pointer for an owned string.
		var message:cpp.Star<cpp.Char> = untyped __cpp__("flight_explain_sdl_host_failure()");
		var reason:String = message == null ? null : (cast message : cpp.ConstCharStar);
		if (message != null) untyped __cpp__("flight_free_string({0})", message);
		#end
		throw new DesktopWindowCreationError(reason == null ? "Flight could not create the SDL window." : 'Flight could not create the SDL window: $reason', reason);
	}

	private function openWinit(title:String, width:Int, height:Int, visible:Bool):Void
	{
		winitWindow = flight.HostWinit.createWinitHost(title, width, height, visible);
		if (winitWindow == null) throw new DesktopWindowCreationError("Flight could not create the Winit window.");

		wgpuDevice = flight.HostWinit.getWinitHostWgpuDevice(winitWindow);
		renderTarget = flight.HostWinit.createWinitHostRenderTarget(winitWindow);
		inputSource = flight.HostWinit.getWinitHostInputSource(winitWindow);
		inputIngress = flight.HostWinit.getWinitHostInputIngressCapability(winitWindow);
		lifecycle = flight.HostWinit.getWinitHostLifecycleCapability(winitWindow);
		appLoop = flight.HostWinit.getWinitHostAppLoopCapability(winitWindow);

		if (wgpuDevice == null || renderTarget == null || inputSource == null || inputIngress == null || lifecycle == null || appLoop == null)
			throw new haxe.Exception("Flight could not obtain the Winit window capabilities.");
	}
}
#end
