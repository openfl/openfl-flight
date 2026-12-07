package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flight.SdlServiceHost;
import flighthost.DesktopWindow;
import flighthost.DesktopInput;
import flighthost.RenderContext;
import flighthost.RenderContextAttributes;
import flighthost.RenderContextType;
import openfl.utils._internal.NativeWorkerLoop;
#if openfl_flight_desktop_gamepad
import flighthost.DesktopGamepadInput;
import flighthost.GamepadHost;
import openfl.ui.GameInput;
#end
#if openfl_flight_desktop_audio
import flight.AudioChannel;
import flight.AudioResource;
import flighthost.AudioDevice;
import openfl.media.SoundMixer;
#end
#if openfl_flight_desktop_audio_samples
import flighthost.FlightDesktopAudioSamples;
#end
#if openfl_flight_desktop_window
import flighthost.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import flighthost.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
#end

typedef FlightDesktopBackend = flighthost.DesktopWindow.FlightDesktopBackend;

/**
	Owns the selected Flight window, frame resources and shared SDL services.
	Create, pump, render and close on the OS main thread.
**/
@:noCompletion
#if openfl_flight_desktop_gamepad
@:access(openfl.ui.GameInput)
#end
@:unreflective
class FlightDesktopHost
{
	public static var current(default, null):FlightDesktopHost;
	private static final hosts:Array<FlightDesktopHost> = [];
	private static var serviceOwner:FlightDesktopHost;

	public var backend(default, null):FlightDesktopBackend;
	public var input(default, null):DesktopInput;
	public final renderContext:RenderContext;
	private var cairoFrame:FlightCairoStageFrame;
	private final width:Int;
	private final height:Int;
	private var window:DesktopWindow;
	private var services:SdlServiceHost;
	#if openfl_flight_desktop_audio
	private var audio:AudioDevice;
	#end
	private var wgpuFrame:FlightDesktopFrame;
	private var glFrame:FlightSdlGlFrame;
	#if openfl_flight_desktop_dialog
	private var dialogs:Array<FlightDesktopFileDialog> = [];
	#end
	#if openfl_flight_desktop_gamepad
	private var gamepads:DesktopGamepadInput;
	private var releaseGamepads:Void->Void;
	#end

	public var wgpuDevice(get, never):flight.WinitHostWgpuDevice;
	public var renderTarget(get, never):flight.WinitHostRenderTarget;
	public var inputSource(get, never):flight.WinitHostInputSource;
	public var inputIngress(get, never):flight.WinitHostInputIngressCapability;
	public var lifecycle(get, never):flight.WinitHostLifecycleCapability;
	public var appLoop(get, never):flight.WinitHostAppLoopCapability;
	private inline function get_wgpuDevice() return window?.wgpuDevice;
	private inline function get_renderTarget() return window?.renderTarget;
	private inline function get_inputSource() return window?.inputSource;
	private inline function get_inputIngress() return window?.inputIngress;
	private inline function get_lifecycle() return window?.lifecycle;
	private inline function get_appLoop() return window?.appLoop;
	/** Available when the SDL host supplies filesystem services. */
	public var fileSystem(default, null):flight.SdlServicesHostSdlServiceHostFileSystem;
	/** Available when the SDL host supplies preferences services. */
	public var preferences(default, null):flight.SdlServicesHostSdlServiceHostPreferences;

	public function new(title:String, width:Int, height:Int, visible:Bool, storageRoot:String, preferencesNamespace:String,
			?backend:FlightDesktopBackend, ?contextAttributes:RenderContextAttributes)
	{
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		this.width = width;
		this.height = height;

		// Check services before creating an OS window or consuming Winit's event loop.
		final first = serviceOwner == null;
		services = first ? flight.HostSdlServices.createSdlServiceHost(storageRoot, preferencesNamespace) : serviceOwner.services;
		if (services == null) throw new haxe.Exception("Flight could not create the SDL service host.");
		if (first) serviceOwner = this;

		try
		{
			fileSystem = flight.HostSdlServices.getSdlServiceHostFileSystem(services);
			preferences = flight.HostSdlServices.getSdlServiceHostPreferences(services);
			window = new DesktopWindow(title, width, height, visible, backend);
			this.backend = window.backend;
			input = window.input;
			if (contextAttributes != null && (contextAttributes.hardware == false || contextAttributes.type == RenderContextType.CAIRO))
			{
				var context:flighthost.CairoImageContext = null;
				try context = new flighthost.CairoImageContext(width, height) catch (_:haxe.Exception) {}
				if (context != null) cairoFrame = new FlightCairoStageFrame(context, contextAttributes);
			}
			renderContext = cairoFrame == null
				? new RenderContext(this.backend == SDL ? RenderContextType.OPENGL : RenderContextType.CUSTOM, contextAttributes,
					this.backend == SDL ? () -> makeGlContextCurrent() : null)
				: cairoFrame.renderContext;
			hosts.push(this);
			if (current == null) current = this;
			if (first) openServices();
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
	public function pump(visible:Bool):Bool
	{
		if (window?.isOpen() != true || services == null) return false;
		return window.pump(visible, () -> pollServices());
	}

	private function pollServices():Void
	{
		// Services can still have completions to deliver on the final window turn.
		if (current == this) serviceOwner.pumpServices();
		#if openfl_flight_desktop_dialog
		for (dialog in dialogs.copy())
		{
			if (dialog.poll()) dialogs.remove(dialog);
		}
		#end
	}

	#if openfl_flight_desktop_audio
	@:allow(openfl.media.Sound)
	private function playAudio(resource:AudioResource, position:Float, gain:Float, pan:Float, loops:Int):AudioChannel
	{
		return serviceOwner?.audio == null ? null : AudioDevice.play(resource, position, gain, pan, loops);
	}
	#end

	#if openfl_flight_desktop_audio_samples
	@:allow(openfl.media.SoundChannel)
	private function openAudioSamples():FlightDesktopAudioSamples
	{
		return serviceOwner?.audio?.openSamples();
	}
	#end

	#if openfl_flight_desktop_window
	public inline function getBounds():FlightDesktopWindowBounds return window.getBounds();
	public inline function resize(width:Int, height:Int):Void window.resize(width, height);
	public inline function isActive():Bool return window != null && window.isActive();
	public inline function isFullscreen():Bool return window != null && window.isFullscreen();
	public inline function setTitle(title:String):Bool return window != null && window.setTitle(title);
	public inline function windowCommand(command:FlightDesktopWindowCommand, first:Int = 0, second:Int = 0):Bool
		return window != null && window.windowCommand(command, first, second);
	public inline function listenForCloseRequests(canClose:Void->Bool):Void window.listenForCloseRequests(canClose);
	#end

	public inline function makeGlContextCurrent():Bool return window != null && window.makeGlContextCurrent();

	private function openServices():Void
	{
		#if openfl_flight_desktop_gamepad
		gamepads = DesktopGamepadInput.attach();
		if (gamepads != null) releaseGamepads = GamepadHost.events.subscribe(GameInput.__onHostGamepad);
		#end
		#if openfl_flight_desktop_audio
		audio = AudioDevice.attach(services);
		#end
		NativeWorkerLoop.openDesktopLoop();
		#if openfl_flight_desktop_text
		flighthost.ClipboardText.attachDesktop(services);
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null) gamepads.pump();
		#end
	}

	private function pumpServices():Void
	{
		if (!flight.HostSdlServices.pumpSdlServiceHost(services)) throw new haxe.Exception("The SDL service pump failed.");
		NativeWorkerLoop.pumpDesktopLoop();
		#if openfl_flight_desktop_audio
		SoundMixer.__pollDesktopAudio();
		if (audio != null) audio.pump();
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null) gamepads.pump();
		#end
	}

	/** Draws and presents an existing Flight scene. SDL can compose a Stage3D layer before 2D. **/
	public function renderScene(root:DisplayNode, ?beforeDisplayList:Void->Void, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject, ?renderEvents:haxe.ds.IntMap<openfl.display.DisplayObject>):Bool
	{
		if (window?.isOpen() != true || root == null) return false;
		switch (backend)
		{
			case SDL:
				if (!drawGlScene(root, beforeDisplayList, transform, background, displayRoot, renderEvents)) return false;
				notifyRender();
				return window.presentGl();
			case WINIT:
				if (beforeDisplayList != null) throw new haxe.Exception("Flight Winit does not expose a Stage3D composition context.");
				if (wgpuFrame == null) wgpuFrame = new FlightDesktopFrame(this);
				if (!wgpuFrame.render(renderTarget, root, transform, background, displayRoot)) return false;
				notifyRender();
				return true;
		}
	}

	private function notifyRender():Void
	{
		final window = input?.window;
		if (window == null || window.render.isEmpty()) return;
		final context = window.operations.context();
		if (context != null) window.render.dispatch(context);
	}

	/** Returns null when the display list needs the regular Flight scene path. **/
	public function renderCairoStage(stage:openfl.display.Stage, width:Int, height:Int, dirty:Bool):Null<Bool>
	{
		if (cairoFrame == null) return null;
		if (!FlightCairoBitmapDraw.canDrawStage(stage))
		{
			cairoFrame.invalidate();
			return null;
		}
		return renderScene(cairoFrame.draw(stage, width, height, dirty), null, null, stage.color);
	}

	private function drawGlScene(root:DisplayNode, ?beforeDisplayList:Void->Void, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject, ?renderEvents:haxe.ds.IntMap<openfl.display.DisplayObject>):Bool
	{
		#if openfl_flight_desktop_window
		var bounds = getBounds();
		if (bounds.width > 0 && bounds.height > 0)
		{
			if (glFrame == null) glFrame = FlightSdlGlFrame.create(window.sdlWindow, bounds.width, bounds.height);
			else if (!glFrame.resize(bounds.width, bounds.height)) return false;
		}
		#end
		if (glFrame == null) glFrame = FlightSdlGlFrame.create(window.sdlWindow, width, height);
		return glFrame.render(root, beforeDisplayList, transform, background, displayRoot, renderEvents);
	}

	/**
		Releases both owners and invalidates all borrowed capabilities. Call outside the native pump.
		If a future native pump callback calls System.exit, the host can reject teardown while borrowed.
		System.exit reports the failure and still exits with the requested code.
	**/
	public function close():Void
	{
		if (input != null) input.detach();
		#if openfl_flight_desktop_dialog
		for (dialog in dialogs) dialog.close();
		dialogs = [];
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
		if (cairoFrame != null)
		{
			cairoFrame.close();
			cairoFrame = null;
		}
		renderContext?.closeNativeGL();
		window?.destroy();
		hosts.remove(this);
		if (current == this) current = hosts[0];
		if (serviceOwner != this) services = null;
		fileSystem = null;
		preferences = null;
		if (hosts.length == 0 && serviceOwner != null) serviceOwner.closeServices();
		if (input != null) input.close();
	}

	public static function closeAll():Void
	{
		for (host in hosts.copy()) host.close();
	}

	private function closeServices():Void
	{
		#if openfl_flight_desktop_audio
		if (audio != null)
		{
			SoundMixer.stopAll();
			audio.close();
			audio = null;
		}
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null)
		{
			gamepads.close();
			gamepads = null;
			if (releaseGamepads != null) releaseGamepads();
			releaseGamepads = null;
		}
		#end
		if (!flight.HostSdlServices.destroySdlServiceHost(services))
			throw new haxe.Exception("Flight could not release the desktop services.");
		#if openfl_flight_desktop_text
		flighthost.ClipboardText.detachDesktop(services);
		#end
		services = null;
		NativeWorkerLoop.closeDesktopLoop();
		serviceOwner = null;
	}
}
#end
