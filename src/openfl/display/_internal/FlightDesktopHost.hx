package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp) && !lime)
import flight.SdlGlHost;
import flight.SdlServiceHost;
import flight.WinitHost;
import openfl.utils._internal.NativeWorkerLoop;
#if openfl_flight_desktop_audio
import flight.AudioChannel;
import flight.AudioResource;
import openfl.media._internal.FlightDesktopAudio;
import openfl.media.SoundMixer;
#end
#if openfl_flight_desktop_audio_samples
import openfl.media._internal.FlightDesktopAudioSamples;
#end
#if openfl_flight_desktop_input
import openfl.display._internal.FlightDesktopPointerInput.FlightDesktopPointerEvent;
#end
#if openfl_flight_desktop_keyboard
import openfl.display._internal.FlightDesktopKeyboardInput.FlightDesktopKeyboardEvent;
#end
#if openfl_flight_desktop_window
import openfl.display._internal.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import openfl.display._internal.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
#end

enum abstract FlightDesktopBackend(String)
{
	var SDL = "sdl";
	var WINIT = "winit";
}

/**
	Owns the selected Flight window, frame resources and shared SDL services.
	Create, pump, render and close on the OS main thread.
**/
#if cpp
@:cppFileCode('#include "flight_ffi.h"')
#end
@:noCompletion
@:unreflective
class FlightDesktopHost
{
	public static var current(default, null):FlightDesktopHost;

	public var backend(default, null):FlightDesktopBackend;
	private final width:Int;
	private final height:Int;
	private var winitWindow:WinitHost;
	private var sdlWindow:SdlGlHost;
	private var services:SdlServiceHost;
	#if openfl_flight_desktop_audio
	private var audioDevice:Int = 0;
	#end
	private var wgpuFrame:FlightDesktopFrame;
	private var glFrame:FlightSdlGlFrame;
	#if openfl_flight_desktop_dialog
	private var dialogs:Array<FlightDesktopFileDialog> = [];
	#end
	#if openfl_flight_desktop_window
	private var windowGeometry:FlightDesktopWindowGeometry;
	#end
	#if openfl_flight_desktop_input
	private var pointerInput:FlightDesktopPointerInput;
	private var pointerListener:FlightDesktopPointerEvent->Void;
	#end
	#if openfl_flight_desktop_gamepad
	private var gamepads:FlightDesktopGamepad;
	#end
	#if openfl_flight_desktop_keyboard
	private var keyboardInput:FlightDesktopKeyboardInput;
	private var keyboardListener:FlightDesktopKeyboardEvent->Void;
	#end

	public var wgpuDevice(default, null):flight.WinitHostWgpuDevice;
	public var renderTarget(default, null):flight.WinitHostRenderTarget;
	public var inputSource(default, null):flight.WinitHostInputSource;
	public var inputIngress(default, null):flight.WinitHostInputIngressCapability;
	public var lifecycle(default, null):flight.WinitHostLifecycleCapability;
	public var appLoop(default, null):flight.WinitHostAppLoopCapability;
	/** Available when the SDL host supplies filesystem services. */
	public var fileSystem(default, null):flight.SdlServicesHostSdlServiceHostFileSystem;
	/** Available when the SDL host supplies preferences services. */
	public var preferences(default, null):flight.SdlServicesHostSdlServiceHostPreferences;

	public function new(title:String, width:Int, height:Int, visible:Bool, storageRoot:String, preferencesNamespace:String,
			?backend:FlightDesktopBackend)
	{
		if (current != null) throw new haxe.Exception("A Flight desktop host is already open.");
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		this.backend = backend ?? #if openfl_flight_winit FlightDesktopBackend.WINIT #else FlightDesktopBackend.SDL #end;
		this.width = width;
		this.height = height;

		// Check services before creating an OS window or consuming Winit's event loop.
		services = flight.HostSdlServices.createSdlServiceHost(storageRoot, preferencesNamespace);
		if (services == null) throw new haxe.Exception("Flight could not create the SDL service host.");

		try
		{
			fileSystem = flight.HostSdlServices.getSdlServiceHostFileSystem(services);
			preferences = flight.HostSdlServices.getSdlServiceHostPreferences(services);
			switch (this.backend)
			{
				case SDL: openSdl(title, visible);
				case WINIT: openWinit(title, visible);
			}
			#if openfl_flight_desktop_window
			windowGeometry = FlightDesktopWindowGeometry.attach(sdlWindow, winitWindow);
			#end
			#if openfl_flight_desktop_gamepad
			gamepads = FlightDesktopGamepad.attach();
			#end
			current = this;
			NativeWorkerLoop.openDesktopLoop();
			#if openfl_flight_desktop_gamepad
			if (gamepads != null) gamepads.pump();
			#end
		}
		catch (error:haxe.Exception)
		{
			try
			{
				close();
			}
			catch (cleanupError:Dynamic)
			{
				throw new haxe.Exception(Std.string(cleanupError), error);
			}
			throw error;
		}
	}

	/** Pumps one OS turn and pending services. Returns false when the window requests exit or has closed. **/
	public function pump():Bool
	{
		if (!isOpen() || services == null) return false;
		var status = switch (backend)
		{
			case SDL: flight.HostSdl.pumpSdlHost(sdlWindow, null);
			case WINIT: flight.HostWinit.pumpWinitHost(winitWindow, null);
		};
		if (status != 0 && status != 1) throw new haxe.Exception('The Flight $backend event pump is unavailable.');

		// Services can still have completions to deliver on the final window turn.
		if (!flight.HostSdlServices.pumpSdlServiceHost(services)) throw new haxe.Exception("The SDL service pump failed.");
		NativeWorkerLoop.pumpDesktopLoop();
		#if openfl_flight_desktop_audio
		if (audioDevice != 0) SoundMixer.__pollDesktopAudio();
		#end
		#if openfl_flight_desktop_dialog
		for (dialog in dialogs.copy())
		{
			if (dialog.poll()) dialogs.remove(dialog);
		}
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null) gamepads.pump();
		#end
		#if openfl_flight_desktop_input
		if (pointerInput != null) pointerInput.drain(event -> pointerListener(event));
		#end
		#if openfl_flight_desktop_keyboard
		if (keyboardInput != null) keyboardInput.drain(event -> keyboardListener(event));
		#end
		return status == 0 && isOpen();
	}

	#if openfl_flight_desktop_audio
	@:allow(openfl.media.Sound)
	private function playAudio(resource:AudioResource, position:Float, gain:Float, pan:Float, loops:Int):AudioChannel
	{
		final device = getAudioDevice();
		return device == 0 ? null : FlightDesktopAudio.play(services, device, resource, position, gain, pan, loops);
	}

	private function getAudioDevice():Int
	{
		if (services != null && audioDevice == 0) audioDevice = FlightDesktopAudio.open(services);
		return audioDevice;
	}
	#end

	#if openfl_flight_desktop_audio_samples
	@:allow(openfl.media.SoundChannel)
	private function openAudioSamples():FlightDesktopAudioSamples
	{
		final device = getAudioDevice();
		return device == 0 ? null : FlightDesktopAudioSamples.open(services, device);
	}
	#end

	#if openfl_flight_desktop_keyboard
	public function setKeyboardListener(listener:FlightDesktopKeyboardEvent->Void):Void
	{
		if (listener == null)
		{
			if (keyboardInput != null) keyboardInput.close();
			keyboardInput = null;
		}
		else if (keyboardInput == null)
		{
			if (!isOpen()) throw new haxe.Exception("The Flight desktop window is closed.");
			keyboardInput = FlightDesktopKeyboardInput.attach(sdlWindow, winitWindow);
		}
		keyboardListener = listener;
	}
	#end

	#if openfl_flight_desktop_input
	/** Delivers mouse events after each host pump, outside Flight's native window borrow. **/
	public function setPointerListener(listener:FlightDesktopPointerEvent->Void):Void
	{
		if (listener == null)
		{
			if (pointerInput != null) pointerInput.close();
			pointerInput = null;
		}
		else if (pointerInput == null)
		{
			if (!isOpen()) throw new haxe.Exception("The Flight desktop window is closed.");
			pointerInput = FlightDesktopPointerInput.attach(sdlWindow, winitWindow);
		}
		pointerListener = listener;
	}
	#end

	#if openfl_flight_desktop_window
	public function getBounds():FlightDesktopWindowBounds
	{
		if (windowGeometry == null) throw new haxe.Exception("The Flight desktop window is closed.");
		return windowGeometry.getBounds();
	}

	public function resize(width:Int, height:Int):Void
	{
		if (windowGeometry == null) throw new haxe.Exception("The Flight desktop window is closed.");
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		windowGeometry.resize(width, height);
	}

	public inline function isActive():Bool return windowGeometry != null && windowGeometry.isActive();
	public inline function isFullscreen():Bool return windowGeometry != null && windowGeometry.isFullscreen();

	public inline function setTitle(title:String):Bool return windowGeometry != null && windowGeometry.title(title);

	public inline function windowCommand(command:FlightDesktopWindowCommand, first:Int = 0, second:Int = 0):Bool
		return windowGeometry != null && windowGeometry.command(command, first, second);
	#end

	/** Selects the SDL context used by both native Context3D and the display-list pass. **/
	public function makeGlContextCurrent():Bool
		return sdlWindow != null && flight.HostSdl.makeSdlHostGlContextCurrent(sdlWindow);

	/** Advances the frame callback after each native event pump until the window or callback exits. **/
	public function run(onFrame:Int->Bool, getFrameRate:Void->Float):Void
	{
		final events = sys.thread.Thread.current().events;
		var previous = haxe.Timer.stamp();
		while (pump())
		{
			events.progress();
			if (!isOpen()) return;
			var frameTime = haxe.Timer.stamp();
			if (!onFrame(Std.int((frameTime - previous) * 1000)) || !isOpen()) return;
			previous = frameTime;
			var frameRate = getFrameRate();
			if (frameRate > 0)
			{
				var remaining = frameTime + 1 / frameRate - haxe.Timer.stamp();
				if (remaining > 0) Sys.sleep(remaining);
			}
		}
	}

	/** Draws and presents an existing Flight scene. SDL can compose a Stage3D layer before 2D. **/
	public function renderScene(root:DisplayNode, ?beforeDisplayList:Void->Void, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject):Bool
	{
		if (!isOpen() || root == null) return false;
		switch (backend)
		{
			case SDL:
				return drawGlScene(root, beforeDisplayList, transform, background, displayRoot) && flight.HostSdl.presentSdlHostGl(sdlWindow);
			case WINIT:
				if (beforeDisplayList != null) throw new haxe.Exception("Flight Winit does not expose a Stage3D composition context.");
				if (wgpuFrame == null) wgpuFrame = new FlightDesktopFrame(this);
				return wgpuFrame.render(renderTarget, root, transform, background, displayRoot);
		}
	}

	private function drawGlScene(root:DisplayNode, ?beforeDisplayList:Void->Void, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject):Bool
	{
		#if openfl_flight_desktop_window
		var bounds = getBounds();
		if (bounds.width > 0 && bounds.height > 0)
		{
			if (glFrame == null) glFrame = FlightSdlGlFrame.create(sdlWindow, bounds.width, bounds.height);
			else if (!glFrame.resize(bounds.width, bounds.height)) return false;
		}
		#end
		if (glFrame == null) glFrame = FlightSdlGlFrame.create(sdlWindow, width, height);
		return glFrame.render(root, beforeDisplayList, transform, background, displayRoot);
	}

	/**
		Releases both owners and invalidates all borrowed capabilities. Call outside the native pump.
		If a future native pump callback calls System.exit, the host can reject teardown while borrowed.
		System.exit reports the failure and still exits with the requested code.
	**/
	public function close():Void
	{
		#if openfl_flight_desktop_audio
		if (audioDevice != 0)
		{
			SoundMixer.stopAll();
			FlightDesktopAudio.close(services, audioDevice);
			audioDevice = 0;
		}
		#end
		#if openfl_flight_desktop_keyboard
		setKeyboardListener(null);
		#end
		#if openfl_flight_desktop_dialog
		for (dialog in dialogs) dialog.close();
		dialogs = [];
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null)
		{
			gamepads.close();
			gamepads = null;
		}
		#end
		#if openfl_flight_desktop_input
		setPointerListener(null);
		#end
		if (glFrame != null)
		{
			glFrame.close();
			glFrame = null;
		}
		if (wgpuFrame != null)
		{
			wgpuFrame.close();
			wgpuFrame = null;
		}
		#if openfl_flight_desktop_window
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
		var windowClosed = winitWindow == null || flight.HostWinit.destroyWinitHost(winitWindow);
		var servicesClosed = services == null || flight.HostSdlServices.destroySdlServiceHost(services);

		if (windowClosed)
		{
			winitWindow = null;
			wgpuDevice = null;
			// Winit owns the borrowed render target and capability handles.
			renderTarget = null;
			inputSource = null;
			inputIngress = null;
			lifecycle = null;
			appLoop = null;
		}
		if (servicesClosed)
		{
			services = null;
			fileSystem = null;
			preferences = null;
		}
		if (!windowClosed || !servicesClosed) throw new haxe.Exception("Flight could not release the desktop host.");
		if (current == this)
		{
			NativeWorkerLoop.closeDesktopLoop();
			current = null;
		}
	}

	private inline function isOpen():Bool
	{
		return sdlWindow != null || winitWindow != null;
	}

	private function openSdl(title:String, visible:Bool):Void
	{
		var options = flight.HostSdl.createSdlHostOptions(title, width, height, visible);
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
		throw new haxe.Exception(reason == null ? "Flight could not create the SDL window." : 'Flight could not create the SDL window: $reason');
	}

	private function openWinit(title:String, visible:Bool):Void
	{
		winitWindow = flight.HostWinit.createWinitHost(title, width, height, visible);
		if (winitWindow == null) throw new haxe.Exception("Flight could not create the Winit window.");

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
