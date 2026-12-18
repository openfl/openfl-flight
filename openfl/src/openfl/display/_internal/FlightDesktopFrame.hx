package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flight.FlightNode;
import flight.WgpuRenderState;
import flight.WinitHostRenderTarget;
import flight.WinitHostWgpuDevice;
import openfl.display.Stage;

#if hl
private typedef OpaqueHandle = hl.Bytes;
typedef FlightDesktopRenderPassHandle = hl.Bytes;
#else
private typedef OpaqueHandle = cpp.Star<cpp.Void>;

@:include("flight_ffi.h")
@:native("FlightWgpuRenderPassHandle")
private extern class RenderPassHandle {}
typedef FlightDesktopRenderPassHandle = cpp.Star<RenderPassHandle>;
#end

/** Lends a pass to the layer compositor only for the duration of the frame callback. **/
@:noCompletion
@:unreflective
@:allow(openfl.display._internal.FlightDesktopFrame)
@:allow(openfl.display3D._internal.Stage3DWgpuLayer)
@:allow(openfl.display3D._internal.Stage3DWgpuBatch)
class FlightDesktopRenderPass
{
	private final owner:FlightDesktopFrame;
	private var handle:FlightDesktopRenderPassHandle;

	private function new(owner:FlightDesktopFrame)
	{
		this.owner = owner;
	}
}

/** Owns the renderer and per-scene proxies for a live Winit host. */
@:noCompletion
@:unreflective
class FlightDesktopFrame
{
	private var state:WgpuRenderState;
	private var proxies:OpaqueHandle;
	private var previousSceneHadContent = false;
	#if openfl_flight_desktop_filters
	private final filters = new FlightDesktopFilters();
	#end

	public function new(host:FlightDesktopHost)
	{
		state = DesktopFrameAbi.createState(host.wgpuDevice, null);
		if (state == null) throw new haxe.Exception("Flight could not create the desktop render state.");
		#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
		openfl.display3D._internal.Stage3DWgpuStock.registerDevice(state, host.wgpuDevice);
		#end
		proxies = DesktopFrameAbi.createProxies();
		if (proxies == null)
		{
			DesktopFrameAbi.freeState(state);
			state = null;
			throw new haxe.Exception("Flight could not create the desktop scene render proxies.");
		}
		#if openfl_flight_desktop_context_loss
		host.watchWgpuLoss(state);
		#end
		flight.Scene2dWgpu.registerWgpuScene2dRenderPreset(state);
		flight.Scene2dWgpu.registerWgpuColorAdjustmentMaterialFeature(state);
		flight.Scene2dWgpu.enableWgpuClipSupport(state);
		DesktopFrameAbi.registerTextureResolvers(state);
		#if openfl_flight_desktop_tiles
		FlightDesktopTiles.installWgpu(state);
		#end
		#if openfl_flight_desktop_text_canvas
		openfl.text._internal.FlightDesktopText.installWgpu(state);
		#end
	}

	public function render(target:WinitHostRenderTarget, root:FlightNode, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject, ?beforeScene:FlightDesktopRenderPass->Bool):Bool
	{
		if (state == null || target == null || root == null) return false;

		final stage = Std.downcast(displayRoot, Stage);
		final sceneHasContent = stage == null || stage.numChildren != 0;
		// Keep one traversal after the last child is removed so the scene can retire its proxies.
		final drawScene = sceneHasContent || previousSceneHadContent;
		if (drawScene)
		{
			#if openfl_flight_desktop_filters
			if (!filters.prepareWgpu(state, proxies, displayRoot)) return false;
			#end
			DesktopFrameAbi.prepareScene(state, proxies, root);
		}

		// The outermost pass opens and submits its frame. The C ABI keeps
		// the state borrowed between begin and end and owns the pass token.
		final clear = #if openfl_flight_desktop_scene FlightDesktopScene.createClear(background) #else null #end;
		var pass = DesktopFrameAbi.beginPass(state, target, clear);
		#if openfl_flight_desktop_scene
		FlightDesktopScene.freeClear(clear);
		#end
		if (pass == null) return false;
		final borrowed = beforeScene == null ? null : new FlightDesktopRenderPass(this);
		var drawn:Bool;
		try
		{
			var underlayDrawn = true;
			if (borrowed != null)
			{
				borrowed.handle = pass;
				underlayDrawn = beforeScene(borrowed);
				borrowed.handle = null;
			}
			drawn = underlayDrawn && (!drawScene || DesktopFrameAbi.drawScene(pass, proxies, root, transform));
		}
		catch (error:Dynamic)
		{
			if (borrowed != null) borrowed.handle = null;
			DesktopFrameAbi.freePass(pass);
			throw error;
		}
		var ended = DesktopFrameAbi.endPass(pass);
		DesktopFrameAbi.freePass(pass);
		if (drawn && ended) previousSceneHadContent = sceneHasContent;
		return drawn && ended;
	}

	public function close():Void
	{
		if (state == null) return;
		#if openfl_flight_desktop_filters
		filters.closeWgpu(state);
		#end
		DesktopFrameAbi.destroyState(state, proxies);
		DesktopFrameAbi.freeProxies(proxies);
		DesktopFrameAbi.freeState(state);
		proxies = null;
		state = null;
	}
}

// flight-hx b3a8d979 ships these primitives in flight.hdll and the native
// library. The generated Haxe facade omits the render-pass bracket.
#if cpp
@:include("flight_ffi.h")
#end
private extern class DesktopFrameAbi
{
	#if hl @:hlNative("flight", "flight_create_wgpu_render_state") #else @:native("flight_create_wgpu_render_state") #end
	static function createState(device:WinitHostWgpuDevice, options:flight.WgpuRenderStateOptions):WgpuRenderState;

	#if hl @:hlNative("flight", "flight_create_wgpu_scene_2d_render_proxies") #else @:native("flight_create_wgpu_scene_2d_render_proxies") #end
	static function createProxies():OpaqueHandle;

	#if hl @:hlNative("flight", "flight_register_standard_wgpu_texture_resolvers") #else @:native("flight_register_standard_wgpu_texture_resolvers") #end
	static function registerTextureResolvers(state:WgpuRenderState):Void;

	#if hl @:hlNative("flight", "flight_prepare_wgpu_scene_2d_render") #else @:native("flight_prepare_wgpu_scene_2d_render") #end
	static function prepareScene(state:WgpuRenderState, proxies:OpaqueHandle, root:FlightNode):Bool;

	#if hl @:hlNative("flight", "flight_begin_wgpu_render_pass") #else @:native("flight_begin_wgpu_render_pass") #end
	static function beginPass(state:WgpuRenderState, target:WinitHostRenderTarget, clear:OpaqueHandle):FlightDesktopRenderPassHandle;

	#if hl @:hlNative("flight", "flight_render_wgpu_scene2d") #else @:native("flight_render_wgpu_scene2d") #end
	static function drawScene(pass:FlightDesktopRenderPassHandle, proxies:OpaqueHandle, root:FlightNode, transform:flight.Matrix):Bool;

	#if hl @:hlNative("flight", "flight_end_wgpu_render_pass") #else @:native("flight_end_wgpu_render_pass") #end
	static function endPass(pass:FlightDesktopRenderPassHandle):Bool;

	#if hl @:hlNative("flight", "flight_free_wgpu_render_pass_handle") #else @:native("flight_free_wgpu_render_pass_handle") #end
	static function freePass(pass:FlightDesktopRenderPassHandle):Void;

	#if hl @:hlNative("flight", "flight_destroy_wgpu_render_state") #else @:native("flight_destroy_wgpu_render_state") #end
	static function destroyState(state:WgpuRenderState, proxies:OpaqueHandle):Void;

	#if hl @:hlNative("flight", "flight_free_wgpu_scene_2d_render_proxies") #else @:native("flight_free_wgpu_scene_2d_render_proxies") #end
	static function freeProxies(proxies:OpaqueHandle):Void;

	#if hl @:hlNative("flight", "flight_free_wgpu_render_state") #else @:native("flight_free_wgpu_render_state") #end
	static function freeState(state:WgpuRenderState):Void;
}
#end
