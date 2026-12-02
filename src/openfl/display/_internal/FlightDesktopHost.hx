package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp) && !lime)
import flight.SdlServiceHost;
import flight.WinitHost;
import openfl.utils._internal.NativeWorkerLoop;

/**
	Owns the native desktop window and SDL service host. Create, pump and close
	on the OS main thread. Flight supports one Winit event loop per process.
**/
@:noCompletion
class FlightDesktopHost
{
	public static var current(default, null):FlightDesktopHost;

	private var window:WinitHost;
	private var services:SdlServiceHost;
	private var frame:FlightDesktopFrame;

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

	public function new(title:String, width:Int, height:Int, visible:Bool, storageRoot:String, preferencesNamespace:String)
	{
		if (current != null) throw new haxe.Exception("A Flight desktop host is already open.");
		if (width <= 0 || height <= 0) throw new haxe.Exception("The native window requires positive dimensions.");

		// Open services first so a storage configuration error does not consume Winit's event loop.
		services = flight.HostSdlServices.createSdlServiceHost(storageRoot, preferencesNamespace);
		if (services == null) throw new haxe.Exception("Flight could not create the SDL service host.");

		try
		{
			fileSystem = flight.HostSdlServices.getSdlServiceHostFileSystem(services);
			preferences = flight.HostSdlServices.getSdlServiceHostPreferences(services);

			window = flight.HostWinit.createWinitHost(title, width, height, visible);
			if (window == null) throw new haxe.Exception("Flight could not create the Winit window.");

			wgpuDevice = flight.HostWinit.getWinitHostWgpuDevice(window);
			// Desktop flight_ffi.h:26256-26258 at Flight 6a8cec10. Destroying the host invalidates its borrowed target.
			renderTarget = flight.HostWinit.createWinitHostRenderTarget(window);
			inputSource = flight.HostWinit.getWinitHostInputSource(window);
			inputIngress = flight.HostWinit.getWinitHostInputIngressCapability(window);
			lifecycle = flight.HostWinit.getWinitHostLifecycleCapability(window);
			appLoop = flight.HostWinit.getWinitHostAppLoopCapability(window);

			if (wgpuDevice == null || renderTarget == null || inputSource == null || inputIngress == null || lifecycle == null || appLoop == null)
			{
				throw new haxe.Exception("Flight could not obtain the Winit window capabilities.");
			}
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
		current = this;
		NativeWorkerLoop.openDesktopLoop();
	}

	/** Pumps one OS turn and pending services. Returns false after Winit requests exit or the host is closed. **/
	public function pump():Bool
	{
		if (window == null || services == null) return false;
		var status = flight.HostWinit.pumpWinitHost(window, null);
		if (status != 0 && status != 1) throw new haxe.Exception("The Winit event pump is unavailable.");

		// SDL can still have completions to deliver on the final Winit turn.
		if (!flight.HostSdlServices.pumpSdlServiceHost(services)) throw new haxe.Exception("The SDL service pump failed.");
		NativeWorkerLoop.pumpDesktopLoop();
		return status == 0 && window != null;
	}

	/** Renders an existing Flight scene node on the host's window. The caller owns the node. **/
	public function renderScene(root:flight.FlightNode):Bool
	{
		if (window == null || root == null) return false;
		if (frame == null) frame = new FlightDesktopFrame(this);
		return frame.render(renderTarget, root);
	}

	/**
		Releases both owners and invalidates all borrowed capabilities. Call outside the native pump.
		If a future native pump callback calls System.exit, the host can reject teardown while borrowed.
		System.exit reports the failure and still exits with the requested code.
	**/
	public function close():Void
	{
		if (frame != null)
		{
			frame.close();
			frame = null;
		}

		var servicesClosed = services == null || flight.HostSdlServices.destroySdlServiceHost(services);
		var windowClosed = window == null || flight.HostWinit.destroyWinitHost(window);

		if (windowClosed)
		{
			window = null;
			wgpuDevice = null;
			// Desktop flight_ffi.h:26256-26258 at Flight 6a8cec10. Destroying the host invalidates its borrowed target.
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
}
#end
