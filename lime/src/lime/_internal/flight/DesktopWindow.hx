package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
import flight.SdlGlHost;
import flight.WinitHost;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;

enum abstract FlightDesktopBackend(String)
{
	var SDL = "sdl";
	var WINIT = "winit";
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
	/** False for a window opened without a renderer: no GL context on SDL, no WGPU surface on Winit **/
	public var hasRenderer(default, null):Bool = true;
	/**
		True for an SDL window that asked for OpenGL and was opened without it, as Lime's is where no OpenGL window can
		be made: it shows a software image through `presentPixels`
	**/
	public var software(default, null):Bool = false;
	private var antialias:Bool;
	private var softwareFallback:Bool;
	private var windowGeometry:FlightDesktopWindowGeometry;
	private var canCloseWindow:Void->Bool;

	/**
		`transparent` asks for a window that shows what is behind it where its pixels' alpha is below 1. `renderer` false
		asks for a window Flight neither draws nor presents to, for a caller that draws to it through its own graphics API
		(a Vulkan one); where the host can't open one, the window has its renderer as usual (see `hasRenderer`)
	**/
	public function new(title:String, width:Int, height:Int, visible:Bool, ?backend:FlightDesktopBackend, transparent:Bool = false,
			renderer:Bool = true, antialias:Bool = false, softwareFallback:Bool = false)
	{
		this.antialias = antialias;
		this.softwareFallback = softwareFallback;
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		this.backend = backend ?? #if openfl_flight_winit FlightDesktopBackend.WINIT #else FlightDesktopBackend.SDL #end;
		hasRenderer = renderer;
		try
		{
			switch (this.backend)
			{
				case SDL: openSdl(title, width, height, visible, transparent);
				case WINIT: openWinit(title, width, height, visible, transparent);
			}
			windowGeometry = FlightDesktopWindowGeometry.attach(sdlWindow, winitWindow);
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
			case SDL: flight.HostSdl.pumpSdlHost(sdlGlContext(), null);
			case WINIT: DesktopWindowHosts.pumpWinitHost(winitWindow);
		};
		if (status != 0 && status != 1) throw new haxe.Exception('The Flight $backend event pump is unavailable.');

		afterNativePump();
		if (!isOpen()) return false;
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
		if (!isOpen()) return false;
		input.drain();
		if (!isOpen()) return false;
		windowGeometry?.drainDrops((kind, text) -> input.window?.dispatchDrop(kind, text));
		if (!isOpen()) return false;
		if (notifications != null)
		{
			for (notification in notifications)
			{
				input.window?.notifications.dispatch(notification);
				if (!isOpen()) return false;
			}
		}
		if (status == 0 && canCloseWindow != null)
		{
			while (windowCommand(FlightDesktopWindowCommand.TAKE_CLOSE_REQUEST))
			{
				if (canCloseWindow()) return false;
			}
		}
		return status == 0 && isOpen();
	}

	public function getBounds():FlightDesktopWindowBounds
	{
		if (windowGeometry == null) throw new haxe.Exception("The Flight desktop window is closed.");
		return windowGeometry.getBounds();
	}

	public function getScreens():Array<FlightDesktopWindowGeometry.FlightDesktopScreen>
		return windowGeometry == null ? [] : windowGeometry.getScreens();

	public function resize(width:Int, height:Int):Void
	{
		if (windowGeometry == null) throw new haxe.Exception("The Flight desktop window is closed.");
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		windowGeometry.resize(width, height);
	}

	public inline function isActive():Bool return windowGeometry != null && windowGeometry.isActive();
	public inline function isFullscreen():Bool return windowGeometry != null && windowGeometry.isFullscreen();

	public inline function watchWgpuLoss(state:flight.WgpuRenderState):Void windowGeometry?.watchWgpuLoss(state);
	public inline function pollContextLoss():Bool return !software && windowGeometry != null && windowGeometry.pollContextLoss();
	public inline function restoreGl():Bool return !software && windowGeometry != null && windowGeometry.restoreGl();
	#if openfl_flight_test_context_loss
	public inline function forceContextLoss():Bool return windowGeometry != null && windowGeometry.forceContextLoss();
	#end

	public inline function displayOperations():DisplayInfo.DisplayOperations return windowGeometry?.displayOperations();

	public inline function setTitle(title:String):Bool return windowGeometry != null && windowGeometry.title(title);

	public inline function windowCommand(command:FlightDesktopWindowCommand, first:Int = 0, second:Int = 0):Bool
		return windowGeometry != null && windowGeometry.command(command, first, second);

	public inline function setIcon(pixels:haxe.io.Bytes, width:Int, height:Int):Void windowGeometry?.setIcon(pixels, width, height);

	/** The window's platform handles, which a Vulkan surface is made from (see FlightDesktopWindowGeometry), or null **/
	public inline function nativeHandles():haxe.io.Bytes return windowGeometry?.nativeHandles();

	public inline function captureOperations():WindowHost.WindowFrameCapture
		return backend == WINIT ? windowGeometry?.captureOperations() : null;

	public inline function getMouseLock():Bool return windowGeometry != null && windowGeometry.getMouseLock();
	public inline function setMouseLock(value:Bool):Void windowGeometry?.setMouseLock(value);

	public inline function alert(message:String, title:String):Void windowGeometry?.alert(message, title);
	public inline function getOpacity():Float return windowGeometry == null ? 1.0 : windowGeometry.getOpacity();
	public inline function setOpacity(value:Float):Void windowGeometry?.setOpacity(value);
	public inline function setAlwaysOnTop(value:Bool):Void windowGeometry?.setAlwaysOnTop(value);
	public inline function flash(mode:Int):Bool return windowGeometry != null && windowGeometry.flash(mode);
	public inline function order(other:DesktopWindow, above:Bool):Bool
		return windowGeometry != null && windowGeometry.order(other == null ? null : other.windowGeometry, above);
	public inline function moveResize(edges:Int):Bool return windowGeometry != null && windowGeometry.moveResize(edges);
	public inline function setMouseRect(x:Int, y:Int, width:Int, height:Int):Bool
		return windowGeometry != null && windowGeometry.setMouseRect(x, y, width, height);
	public inline function setKeyboardGrab(grab:Bool):Bool return windowGeometry != null && windowGeometry.setKeyboardGrab(grab);
	public inline function setCustomCursor(pixels:haxe.io.Bytes, offset:Int, width:Int, height:Int, stride:Int, hotX:Int, hotY:Int):Bool
		return windowGeometry != null && @:privateAccess windowGeometry.setCustomCursor(pixels, offset, width, height, stride, hotX, hotY);
	public inline function pushEvent(type:Int, start:Int, length:Int, text:String):Bool
		return windowGeometry != null && @:privateAccess windowGeometry.pushEvent(type, start, length, text);
	public inline function minimizeOnFocusLoss(value:Int):Bool return windowGeometry == null || @:privateAccess windowGeometry.minimizeOnFocusLoss(value);
	public inline function setAppearance(appearance:Int):Bool return windowGeometry != null && windowGeometry.setAppearance(appearance);
	public inline function setBypassCompositor(bypass:Bool):Bool
		return windowGeometry != null && @:privateAccess windowGeometry.setBypassCompositor(bypass);
	/** See openfl_desktop_window_query: 0 the native handle, its display and kind; 1 the system theme; 2 the display scale; 3 the appearance **/
	public inline function query(kind:Int):Array<Float> return windowGeometry == null ? null : windowGeometry.query(kind);
	public inline function setTextInputRect(bounds:TextInputRectangle):Void windowGeometry?.setTextInputRect(bounds);

	public function listenForCloseRequests(canClose:Void->Bool):Void
	{
		if (windowCommand(FlightDesktopWindowCommand.WATCH_CLOSE_REQUESTS)) canCloseWindow = canClose;
	}

	/** Flight's SDL GL host handle is also its GL context handle (flight_create_sdl_host returns FlightGlContext*). **/
	private inline function sdlGlContext():flight.GlContext
		return cast sdlWindow;

	/** Selects the SDL context used by both native Context3D and the display-list pass. **/
	public function makeGlContextCurrent():Bool
		return sdlWindow != null && !software && flight.HostSdl.makeSdlHostGlContextCurrent(sdlGlContext());

	public function presentGl():Bool
		return sdlWindow != null && !software && flight.HostSdl.presentSdlHostGl(sdlGlContext());

	/** Shows R, G, B, A pixels, top row first, in a `software` window **/
	public function presentPixels(pixels:haxe.io.Bytes, width:Int, height:Int):Bool
		return software && windowGeometry != null && windowGeometry.presentPixels(pixels, width, height);

	private static var refusedOpenGLWindows = 0;

	private static function refuseOpenGLWindowForTest():Bool
	{
		final value = Sys.getEnv("LIME_TEST_FAIL_OPENGL_WINDOWS");
		final count = value == null ? null : Std.parseInt(value);
		if (count == null || refusedOpenGLWindows >= count) return false;
		refusedOpenGLWindows++;
		return true;
	}

	/** Frees the borrowed native handles. The caller delivers the final input close event after teardown. **/
	public function destroy():Void
	{
		input?.detach();
		canCloseWindow = null;
		if (windowGeometry != null)
		{
			windowGeometry.close();
			windowGeometry = null;
		}

		if (sdlWindow != null)
		{
			DesktopWindowHosts.destroySdlHost(sdlWindow);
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

	/**
		Whether a loop can wait for this window's events with `waitForEvents`: on SDL and Winit, where the SDK has the
		wait
	**/
	public function waitsForEvents():Bool
	{
		return switch (backend)
		{
			case SDL: true;
			case WINIT: true;
			default: false;
		}
	}

	/**
		Waits up to `milliseconds` for the next OS event of this window's backend, which stays queued for the next pump,
		or for `wakeEvents`. For a loop whose windows `waitsForEvents`, after a pump; it returns at once elsewhere.
	**/
	public function waitForEvents(milliseconds:Float):Void
	{
		if (milliseconds <= 0 || !isOpen()) return;
		final timeout = Std.int(Math.min(Math.ceil(milliseconds), 0x7fffffff));
		#if cpp
		// The wait blocks the main thread, so the collector is told, as it would otherwise wait for it. HashLink's
		// natives tell it themselves.
		cpp.vm.Gc.enterGCFreeZone();
		#end
		switch (backend)
		{
			case SDL: DesktopWindowHostsAbi.waitEvents(timeout);
			case WINIT: DesktopWindowHostsAbi.waitWinitHost(cast winitWindow, timeout);
			default:
		}
		#if cpp
		cpp.vm.Gc.exitGCFreeZone();
		#end
	}

	/** Ends a wait of `waitForEvents` early, from any thread **/
	public static function wakeEvents():Void
	{
		DesktopWindowHostsAbi.wakeEvents();
	}

	/**
		As Lime's SDLWindow: an OpenGL window is tried with the pixel format asked for, then with the basic one (8-bit
		color, a 24-bit depth and 8-bit stencil buffer, no samples), and where neither can be made, without OpenGL, drawn
		in software (`software`), for a caller that can draw it (`softwareFallback`: Lime's window, through a Cairo
		image; openfl-flight's host draws only with Flight's renderer). LIME_TEST_FAIL_OPENGL_WINDOWS=<n> refuses the first n OpenGL tries of the process, as
		Lime 8.4.0 reads it, so its tests run these fallbacks
	**/
	private function openSdl(title:String, width:Int, height:Int, visible:Bool, transparent:Bool):Void
	{
		// 0 the format asked for, 1 the basic one, 2 without OpenGL; a window asked for without a renderer is tried once
		final tries = !hasRenderer ? [3] : softwareFallback ? [0, 1, 2] : [0, 1];
		for (attempt in tries)
		{
			final openGL = attempt < 2;
			if (openGL && refuseOpenGLWindowForTest()) continue;
			var options = flight.HostSdl.createSdlHostOptions(title, width, height, visible);
			if (attempt < 3) FlightDesktopWindowGeometry.requestSdlStencil(options);
			if (openGL) FlightDesktopWindowGeometry.requestSdlAntialias(options, attempt == 0 && antialias);
			if (transparent) FlightDesktopWindowGeometry.requestSdlTransparent(options);
			if (!openGL) FlightDesktopWindowGeometry.requestSdlWithoutRenderer(options);
			sdlWindow = DesktopWindowHosts.createSdlHost(options);
			flight.HostSdl.freeSdlHostOptions(options);
			if (sdlWindow == null) continue;
			if (attempt == 2)
			{
				hasRenderer = false;
				software = true;
			}
			return;
		}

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

	private function openWinit(title:String, width:Int, height:Int, visible:Bool, transparent:Bool):Void
	{
		winitWindow = DesktopWindowHosts.createWinitHost(title, width, height, visible, transparent, hasRenderer);
		if (winitWindow == null) throw new DesktopWindowCreationError("Flight could not create the Winit window.");

		// A window without a renderer, as for Vulkan, has no WGPU device or presentation surface: Flight makes neither
		// for a surface-free host, as Lime 8.4 makes no GL context for a Vulkan window
		wgpuDevice = hasRenderer ? flight.HostWinit.getWinitHostWgpuDevice(winitWindow) : null;
		renderTarget = hasRenderer ? flight.HostWinit.createWinitHostRenderTarget(winitWindow) : null;
		inputSource = flight.HostWinit.getWinitHostInputSource(winitWindow);
		inputIngress = flight.HostWinit.getWinitHostInputIngressCapability(winitWindow);
		lifecycle = flight.HostWinit.getWinitHostLifecycleCapability(winitWindow);
		appLoop = flight.HostWinit.getWinitHostAppLoopCapability(winitWindow);

		if ((hasRenderer && (wgpuDevice == null || renderTarget == null)) || inputSource == null || inputIngress == null || lifecycle == null
			|| appLoop == null)
			throw new haxe.Exception("Flight could not obtain the Winit window capabilities.");
	}
}
/** Opens every window of a backend on Flight's one shared native event loop for that backend. **/
@:noCompletion
private class DesktopWindowHosts
{
	public static function createSdlHost(options:flight.SdlHostOptions):SdlGlHost
	{
		return cast DesktopWindowHostsAbi.createSdlHost(cast options);
	}

	public static function destroySdlHost(host:SdlGlHost):Void
	{
		DesktopWindowHostsAbi.destroySdlHost(cast host);
	}

	public static function pumpWinitHost(host:WinitHost):Int
	{
		return DesktopWindowHostsAbi.pumpWinitHost(cast host);
	}

	/** `surface` false opens the window with no WGPU presentation surface (`hasRenderer` false) **/
	public static function createWinitHost(title:String, width:Int, height:Int, visible:Bool, transparent:Bool = false,
			surface:Bool = true):WinitHost
	{
		#if hl
		final name = title == null ? null : @:privateAccess title.toUtf8();
		#else
		final name = cpp.ConstCharStar.fromString(title);
		#end
		if (!surface) return cast DesktopWindowHostsAbi.createWinitHostWithoutSurface(name, width, height, visible, transparent, 0);
		return cast DesktopWindowHostsAbi.createWinitHost(name, width, height, visible, transparent, 0);
	}
}

#if cpp
@:include("openfl_desktop_window.h")
#end
private extern class DesktopWindowHostsAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_create_sdl_host") #else @:native("openfl_desktop_create_sdl_host") #end
	static function createSdlHost(options:#if hl hl.Bytes #else cpp.ConstStar<cpp.Void> #end):#if hl hl.Bytes #else cpp.Star<cpp.Void> #end;

	#if hl @:hlNative("flight", "openfl_desktop_destroy_sdl_host") #else @:native("openfl_desktop_destroy_sdl_host") #end
	static function destroySdlHost(host:#if hl hl.Bytes #else cpp.Star<cpp.Void> #end):Void;

	#if hl @:hlNative("flight", "openfl_desktop_pump_winit_host") #else @:native("openfl_desktop_pump_winit_host") #end
	static function pumpWinitHost(host:#if hl hl.Bytes #else cpp.Star<cpp.Void> #end):Int;

	#if hl @:hlNative("flight", "openfl_desktop_create_winit_host") #else @:native("openfl_desktop_create_winit_host") #end
	static function createWinitHost(title:#if hl hl.Bytes #else cpp.ConstCharStar #end, width:Int, height:Int, visible:Bool,
		transparent:Bool, powerPreference:Int):#if hl hl.Bytes #else cpp.Star<cpp.Void> #end;

	#if hl @:hlNative("flight", "openfl_desktop_wait_events") #else @:native("openfl_desktop_wait_events") #end
	static function waitEvents(milliseconds:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_wake_events") #else @:native("openfl_desktop_wake_events") #end
	static function wakeEvents():Void;

	#if hl @:hlNative("flight", "openfl_desktop_wait_winit_host") #else @:native("openfl_desktop_wait_winit_host") #end
	static function waitWinitHost(host:#if hl hl.Bytes #else cpp.Star<cpp.Void> #end, milliseconds:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_create_winit_host_without_surface") #else @:native("openfl_desktop_create_winit_host_without_surface") #end
	static function createWinitHostWithoutSurface(title:#if hl hl.Bytes #else cpp.ConstCharStar #end, width:Int, height:Int, visible:Bool,
		transparent:Bool, powerPreference:Int):#if hl hl.Bytes #else cpp.Star<cpp.Void> #end;
}
#end
