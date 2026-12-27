package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.DesktopWindow;
import lime._internal.flight.DesktopInput;
import lime._internal.flight.DesktopServices;
import lime._internal.flight.HostRenderContext as RenderContext;
import lime.graphics.RenderContextAttributes;
import lime.graphics.RenderContextType;
#if openfl_flight_desktop_gamepad
import lime._internal.flight.GamepadHost;
import openfl.ui.GameInput;
#end
#if openfl_flight_desktop_audio
import flight.AudioChannel;
import flight.AudioResource;
import lime._internal.flight.AudioDevice;
import openfl.media.SoundMixer;
#end
#if openfl_flight_desktop_audio_samples
#if !openfl_flight_desktop_audio
import lime._internal.flight.AudioDevice;
#end
import lime._internal.flight.FlightDesktopAudioSamples;
#end
#if openfl_flight_desktop_window
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
#end

typedef FlightDesktopBackend = lime._internal.flight.DesktopWindow.FlightDesktopBackend;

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

	public var backend(default, null):FlightDesktopBackend;
	public var input(default, null):DesktopInput;
	public var renderContext(default, null):RenderContext;
	private var cairoFrame:FlightCairoStageFrame;
	private final width:Int;
	private final height:Int;
	private var window:DesktopWindow;
	private var services:DesktopServices;
	private var wgpuFrame:FlightDesktopFrame;
	private var glFrame:FlightSdlGlFrame;
	#if openfl_flight_desktop_dialog
	private var dialogs:Array<lime._internal.flight.DesktopFileDialog> = [];
	#end
	#if openfl_flight_desktop_gamepad
	private static var releaseGamepads:Void->Void;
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
	/** Available when the SDL host supplies preferences services. */
	public var preferences(default, null):flight.SdlServicesHostSdlServiceHostPreferences;

	public function new(title:String, width:Int, height:Int, visible:Bool, storageRoot:String, preferencesNamespace:String,
			?backend:FlightDesktopBackend, ?contextAttributes:RenderContextAttributes)
	{
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");
		this.width = width;
		this.height = height;

		// Check services before creating an OS window or consuming Winit's event loop.
		final first = current == null;
		services = DesktopServices.acquire(storageRoot, preferencesNamespace);

		try
		{
			preferences = flight.HostSdlServices.getSdlServiceHostPreferences(services.handle);
			window = new DesktopWindow(title, width, height, visible, backend);
			this.backend = window.backend;
			input = window.input;
			if (contextAttributes != null && (contextAttributes.hardware == false || contextAttributes.type == RenderContextType.CAIRO))
			{
				var context:lime._internal.flight.CairoImageContext = null;
				try context = new lime._internal.flight.CairoImageContext(width, height) catch (_:haxe.Exception) {}
				if (context != null) cairoFrame = new FlightCairoStageFrame(context, contextAttributes);
			}
			renderContext = createRenderContext(contextAttributes);
			hosts.push(this);
			if (current == null) current = this;
			#if openfl_flight_desktop_gamepad
			if (first)
			{
				releaseGamepads = GamepadHost.events.subscribe(GameInput.__onHostGamepad);
				for (device in GamepadHost.snapshot()) GameInput.__onHostGamepad(Connect(device));
			}
			#end
			if (services != null) services.start();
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

	private function createRenderContext(attributes:RenderContextAttributes):RenderContext
		return cairoFrame == null ? new RenderContext(backend == SDL ? RenderContextType.OPENGL : RenderContextType.CUSTOM,
			attributes, backend == SDL ? () -> makeGlContextCurrent() : null) : cairoFrame.renderContext;

	#if openfl_flight_desktop_context_loss
	public inline function watchWgpuLoss(state:flight.WgpuRenderState):Void window?.watchWgpuLoss(state);
	public inline function pollContextLoss():Bool return renderContext != null && window?.pollContextLoss() == true;

	public function retireRenderContext():Void
	{
		final previous = renderContext;
		renderContext = null;
		previous?.closeNativeGL();
		if (glFrame != null)
		{
			glFrame.close(true);
			glFrame = null;
		}
		if (wgpuFrame != null)
		{
			wgpuFrame.close();
			wgpuFrame = null;
		}
	}

	public function restoreGl(attributes:RenderContextAttributes):Bool
	{
		if (backend != SDL || window?.restoreGl() != true) return false;
		cairoFrame?.invalidate();
		renderContext = createRenderContext(attributes);
		return true;
	}

	#if openfl_flight_test_context_loss
	public inline function forceContextLoss():Bool return window?.forceContextLoss() == true;
	#end
	#end

	/** Pumps one OS turn and pending services. Returns false when the window requests exit or has closed. **/
	public function pump(visible:Bool):Bool
	{
		if (window?.isOpen() != true || services == null) return false;
		return window.pump(visible, () -> pollServices());
	}

	/** Whether lime's loop can wait for this window's events (`DesktopWindow.waitsForEvents`) **/
	public function waitsForEvents():Bool return window != null && window.waitsForEvents();

	/** Waits up to `milliseconds` for this window's next event (`DesktopWindow.waitForEvents`) **/
	public function waitForEvents(milliseconds:Float):Void if (window?.isOpen() == true) window.waitForEvents(milliseconds);

	private function pollServices():Void
	{
		// Services can still have completions to deliver on the final window turn.
		if (current == this)
		{
			#if openfl_flight_desktop_audio
			services.pump(() -> SoundMixer.__pollDesktopAudio());
			#else
			services.pump();
			#end
		}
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
		return AudioDevice.desktop == null ? null : AudioDevice.play(resource, position, gain, pan, loops);
	}
	#end

	#if openfl_flight_desktop_audio_samples
	@:allow(openfl.media.SoundChannel)
	private function openAudioSamples():FlightDesktopAudioSamples
	{
		return AudioDevice.desktop?.openSamples();
	}
	#end

	#if openfl_flight_desktop_window
	public inline function getBounds():FlightDesktopWindowBounds return window.getBounds();
	public inline function resize(width:Int, height:Int):Void window.resize(width, height);

	#if openfl_flight_desktop_screens
	public inline function getScreens():Array<lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopScreen> return window.getScreens();
	#end
	public inline function isActive():Bool return window != null && window.isActive();
	public inline function isFullscreen():Bool return window != null && window.isFullscreen();
	#if openfl_flight_desktop_display_modes
	public inline function displayOperations():lime._internal.flight.DisplayInfo.DisplayOperations return window?.displayOperations();
	#end
	public inline function setTitle(title:String):Bool return window != null && window.setTitle(title);
	public inline function windowCommand(command:FlightDesktopWindowCommand, first:Int = 0, second:Int = 0):Bool
		return window != null && window.windowCommand(command, first, second);
	#if openfl_flight_desktop_window_icon
	public inline function setIcon(pixels:haxe.io.Bytes, width:Int, height:Int):Void window?.setIcon(pixels, width, height);
	#end
	#if openfl_flight_desktop_window_capture
	public inline function captureOperations():lime._internal.flight.WindowHost.WindowFrameCapture return window?.captureOperations();
	#end

	#if openfl_flight_desktop_window_mouse_lock
	public inline function getMouseLock():Bool return window != null && window.getMouseLock();
	public inline function setMouseLock(value:Bool):Void window?.setMouseLock(value);
	#end
	#if openfl_flight_desktop_window_controls
	public inline function alert(message:String, title:String):Void window?.alert(message, title);
	public inline function getOpacity():Float return window == null ? 1.0 : window.getOpacity();
	public inline function setOpacity(value:Float):Void window?.setOpacity(value);
	public inline function setTextInputRect(bounds:lime._internal.flight.TextInputRectangle):Void window?.setTextInputRect(bounds);
	#end
	public inline function listenForCloseRequests(canClose:Void->Bool):Void window.listenForCloseRequests(canClose);
	#end

	public inline function makeGlContextCurrent():Bool return window != null && window.makeGlContextCurrent();

	#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
	public function stage3DFrame():FlightDesktopFrame
	{
		if (backend != WINIT || renderContext?.type != CUSTOM || wgpuDevice == null || renderTarget == null) return null;
		if (wgpuFrame == null) wgpuFrame = new FlightDesktopFrame(this);
		return wgpuFrame;
	}
	#end

	/** Draws and presents an existing Flight scene. **/
	public function renderScene(root:DisplayNode, ?beforeDisplayList:Void->Void, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject, ?renderEvents:haxe.ds.IntMap<openfl.display.DisplayObject>
		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		, ?beforeWgpuScene:FlightDesktopFrame.FlightDesktopRenderPass->Bool
		#end
	):Bool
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
				if (!wgpuFrame.render(renderTarget, root, transform, background, displayRoot
					#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
					, beforeWgpuScene
					#end
				)) return false;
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
		final acquired = services;
		services = null;
		preferences = null;
		if (acquired != null && hosts.length == 0)
		{
			#if openfl_flight_desktop_audio
			SoundMixer.stopAll();
			#end
			#if openfl_flight_desktop_gamepad
			if (releaseGamepads != null)
			{
				releaseGamepads();
				releaseGamepads = null;
				GameInput.__onHostGamepad(Reset);
			}
			#end
		}
		if (acquired != null) acquired.release();
		if (input != null) input.close();
	}

	public static function closeAll():Void
	{
		for (host in hosts.copy()) host.close();
	}

}
#end
