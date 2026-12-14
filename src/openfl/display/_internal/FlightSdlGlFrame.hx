package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flight.FlightNode;
import flight.HostSdl.beginGlRenderPass;
import flight.HostSdl.createGlRenderState;
import flight.HostSdl.createGlScene2dRenderProxies;
import flight.HostSdl.createGlScreenRenderTarget;
import flight.HostSdl.endGlRenderPass;
import flight.HostSdl.freeGlRenderPass;
import flight.HostSdl.freeGlScene2dRenderProxies;
import flight.HostSdl.freeGlScreenRenderTarget;
import flight.HostSdl.makeSdlHostGlContextCurrent;
import flight.HostSdl.prepareGlScene2dRender;
import flight.GlContext;
import flight.SdlGlHost;
import flight.GlRenderPass;
import flight.GlRenderState;
import flight.GlRenderStateOptions;
import flight.SdlHostGlScene2DRenderProxies;
import flight.GlScreenRenderTarget;

/** Owns SDL's GL frame resources for the desktop host. **/
@:noCompletion
@:unreflective
class FlightSdlGlFrame
{
	private var host:GlContext;
	private var target:GlScreenRenderTarget;
	private var state:GlRenderState;
	private var proxies:SdlHostGlScene2DRenderProxies;
	#if openfl_flight_desktop_render_events
	private final customDraw = new FlightDesktopRenderEvents();
	#end
	#if openfl_flight_desktop_filters
	private final filters = new FlightDesktopFilters();
	#end
	#if openfl_flight_desktop_window
	private var width:Int;
	private var height:Int;
	#end

	private function new() {}

	public static function create(sdlHost:SdlGlHost, width:Int, height:Int):FlightSdlGlFrame
	{
		// Flight's SDL GL host handle is its GL context handle (flight_create_sdl_host returns FlightGlContext*).
		final host:GlContext = cast sdlHost;
		if (!makeSdlHostGlContextCurrent(host)) throw new haxe.Exception("Flight could not select the SDL GL context.");
		var options = SdlGlFrameAbi.scene2DPreset();
		var state = createGlRenderState(host, options);
		SdlGlFrameAbi.freeOptions(options);
		if (state == null) throw new haxe.Exception("Flight could not create the SDL GL render state.");
		#if openfl_flight_desktop_text_canvas
		openfl.text._internal.FlightDesktopText.installGl(state);
		#end
		#if openfl_flight_desktop_tiles
		FlightDesktopTiles.install(state);
		#end
		#if openfl_flight_desktop_render_events
		FlightDesktopRenderEvents.install(state);
		#end
		var proxies = createGlScene2dRenderProxies(host);
		if (proxies == null)
		{
			SdlGlFrameAbi.freeState(state);
			throw new haxe.Exception("Flight could not create the SDL GL scene render proxies.");
		}
		var target = createGlScreenRenderTarget(host, width, height);
		if (target == null)
		{
			freeGlScene2dRenderProxies(proxies);
			SdlGlFrameAbi.freeState(state);
			throw new haxe.Exception("Flight could not create the SDL GL screen target.");
		}
		var frame = new FlightSdlGlFrame();
		frame.host = host;
		frame.target = target;
		frame.state = state;
		frame.proxies = proxies;
		#if openfl_flight_desktop_window
		frame.width = width;
		frame.height = height;
		#end
		return frame;
	}

	#if openfl_flight_desktop_window
	public function resize(width:Int, height:Int):Bool
	{
		if (width == this.width && height == this.height) return true;
		if (!makeSdlHostGlContextCurrent(host)) return false;
		var resized = createGlScreenRenderTarget(host, width, height);
		if (resized == null) return false;
		freeGlScreenRenderTarget(target);
		target = resized;
		this.width = width;
		this.height = height;
		return true;
	}
	#end

	/** Runs the optional Stage3D pass before drawing the 2D scene. The caller presents the frame. **/
	public function render(root:FlightNode, ?beforeDisplayList:Void->Void, ?transform:flight.Matrix, ?background:Int,
		?displayRoot:openfl.display.DisplayObject, ?renderEvents:haxe.ds.IntMap<openfl.display.DisplayObject>):Bool
	{
		if (state == null || target == null || root == null || !makeSdlHostGlContextCurrent(host)) return false;
		final hasRenderEvents = renderEvents != null && renderEvents.iterator().hasNext();
		#if openfl_flight_desktop_filters
		if (!filters.prepareGl(state, proxies, displayRoot, hasRenderEvents)) return false;
		#end
		if (!prepareGlScene2dRender(state, cast proxies, root)) return false;
		final clear = #if openfl_flight_desktop_scene FlightDesktopScene.createClear(background) #else null #end;
		var pass = beginGlRenderPass(state, cast target, cast clear);
		#if openfl_flight_desktop_scene
		FlightDesktopScene.freeClear(clear);
		#end
		if (pass == null) return false;
		var rendered = true;
		try
		{
			if (beforeDisplayList != null) beforeDisplayList();
			#if openfl_flight_desktop_render_events
			if (hasRenderEvents)
				rendered = customDraw.draw(state, proxies, pass, root, transform, displayRoot.stage, renderEvents
					#if openfl_flight_desktop_cached_render_events , filters.renderEventCacheHandle() #end);
			else
			#end
			SdlGlFrameAbi.drawScene(state, proxies, pass, root, transform);
		}
		catch (error:Dynamic)
		{
			endGlRenderPass(state, pass);
			freeGlRenderPass(pass);
			throw error;
		}
		var ended = endGlRenderPass(state, pass);
		freeGlRenderPass(pass);
		return ended && rendered;
	}

	public function close(contextLost:Bool = false):Void
	{
		if (state == null) return;
		final current = makeSdlHostGlContextCurrent(host);
		if (!current && !contextLost) throw new haxe.Exception("Flight could not select the SDL GL context for cleanup.");
		#if openfl_flight_desktop_filters
		filters.closeGl(current ? state : null);
		#end
		freeGlScreenRenderTarget(target);
		if (current) SdlGlFrameAbi.destroyState(state, proxies);
		freeGlScene2dRenderProxies(proxies);
		SdlGlFrameAbi.freeState(state);
		proxies = null;
		target = null;
		state = null;
		host = null;
	}
}

// The pinned Flight desktop library exports these functions through its native
// ABI. The generated Haxe HostSdl module only exposes the pass and proxy setup.
#if cpp
@:include("flight_ffi.h")
#end
private extern class SdlGlFrameAbi
{
	#if hl @:hlNative("flight", "flight_gl_scene2d_render_preset") #else @:native("flight_gl_scene2d_render_preset") #end
	static function scene2DPreset():GlRenderStateOptions;

	#if hl @:hlNative("flight", "flight_free_gl_render_state_options") #else @:native("flight_free_gl_render_state_options") #end
	static function freeOptions(options:GlRenderStateOptions):Void;

	#if hl @:hlNative("flight", "flight_render_gl_scene2d") #else @:native("flight_render_gl_scene2d") #end
	static function drawScene(state:GlRenderState, proxies:SdlHostGlScene2DRenderProxies, pass:GlRenderPass, root:FlightNode,
		transform:flight.Matrix):Void;

	#if hl @:hlNative("flight", "flight_destroy_gl_render_state") #else @:native("flight_destroy_gl_render_state") #end
	static function destroyState(state:GlRenderState, proxies:SdlHostGlScene2DRenderProxies):Void;

	#if hl @:hlNative("flight", "flight_free_gl_render_state") #else @:native("flight_free_gl_render_state") #end
	static function freeState(state:GlRenderState):Void;
}
#end
