package openfl.display._internal;

#if openfl_flight_desktop_render_events
import flight.FlightNode;
import flight.SdlHostGlRenderPass;
import flight.SdlHostGlRenderState;
import flight.SdlHostGlScene2DRenderProxies;
import haxe.ds.IntMap;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.OpenGLRenderer;
import openfl.display.Stage;
import openfl.events.RenderEvent;
import openfl.geom.Matrix;

#if hl
private typedef MatrixRecord = hl.Bytes;
#else
private typedef MatrixRecord = cpp.RawConstPointer<cpp.Float64>;
private typedef Callback = cpp.Callable<(cpp.RawPointer<cpp.Void>, Int, MatrixRecord)->Void>;
private typedef CachedCallback = cpp.Callable<(cpp.RawPointer<cpp.Void>, Int, MatrixRecord)->Bool>;
#end
#if openfl_flight_desktop_cached_render_events
private typedef DesktopRenderCacheHandle = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;
#end

typedef DesktopRenderEventMarker =
{
	final id:Int;
	final node:FlightDesktopNodeOwner;
}

/** Dispatches custom drawing at the matching node in the SDL GL pass. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.DisplayObjectRenderer)
@:access(openfl.display.Graphics)
@:access(openfl.display.OpenGLRenderer)
class FlightDesktopRenderEvents
{
	private static var nextId:Int = 0;
	#if cpp
	private static var current:FlightDesktopRenderEvents;
	#end

	private var renderer:OpenGLRenderer;
	#if openfl_flight_desktop_cached_render_events
	private final cacheRenderers = new IntMap<OpenGLRenderer>();
	#end
	private var targets:IntMap<DisplayObject>;
	private var failure:haxe.Exception;

	public function new() {}

	public static function prepare(object:DisplayObject, targets:IntMap<DisplayObject>):Void
	{
		if (!object.hasEventListener(RenderEvent.RENDER_OPENGL)) return;
		var marker = object.__desktopRenderEventMarker;
		if (marker == null)
		{
			final id = ++nextId;
			final node = DesktopRenderEventAbi.create(id);
			if (node == null) throw new haxe.Exception("Flight could not create a render event node.");
			marker = {id: id, node: FlightDesktopNodeOwner.adopt(node)};
			if (object is DisplayObjectContainer)
			{
				final graphics = object.__graphics;
				final offset = graphics == null ? 0 : graphics.__scale9Root == null ? 1 : 2;
				FlightDesktopDisplayNodes.addNodeChildAt(object.__flightNode, node, offset);
			}
			else FlightNode.freeNullable(flight.Node.addNodeChild(object.__flightNode, node));
			object.__desktopRenderEventMarker = marker;
			object.__setRenderDirty();
		}
		targets.set(marker.id, object);
	}

	public static function remove(object:DisplayObject):Void
	{
		final marker = object.__desktopRenderEventMarker;
		if (marker == null) return;
		FlightDesktopDisplayNodes.removeNodeChild(object.__flightNode, marker.node.node);
		marker.node.close();
		object.__desktopRenderEventMarker = null;
		object.__setRenderDirty();
	}

	public static function install(state:SdlHostGlRenderState):Void
	{
		if (!DesktopRenderEventAbi.install(state)) throw new haxe.Exception("Flight could not install the SDL render event renderer.");
	}

	public function draw(state:SdlHostGlRenderState, proxies:SdlHostGlScene2DRenderProxies, pass:SdlHostGlRenderPass,
			root:FlightNode, transform:flight.Matrix, stage:Stage, targets:IntMap<DisplayObject>
			#if openfl_flight_desktop_cached_render_events , filters:DesktopRenderCacheHandle #end):Bool
	{
		if (renderer == null || renderer.__stage != stage) renderer = createRenderer(stage, stage.window.__openDesktopGl());
		renderer.__allowSmoothing = stage.quality != StageQuality.LOW;
		this.targets = targets;
		failure = null;
		#if cpp
		final previous = current;
		current = this;
		#if openfl_flight_desktop_cached_render_events
		final callback = cpp.Callable.fromStaticFunction(receiveCached);
		#else
		final callback = cpp.Callable.fromStaticFunction(receive);
		#end
		#else
		final callback = #if openfl_flight_desktop_cached_render_events dispatchCached #else dispatch #end;
		#end
		#if openfl_flight_desktop_cached_render_events
		final rendered = DesktopRenderEventAbi.drawCached(filters, state, proxies, pass, root, transform, callback #if cpp , null #end);
		cacheRenderers.clear();
		#else
		DesktopRenderEventAbi.draw(state, proxies, pass, root, transform, callback #if cpp , null #end);
		final rendered = true;
		#end
		#if cpp
		current = previous;
		#end
		this.targets = null;
		final error = failure;
		failure = null;
		if (error != null) throw error;
		return rendered;
	}

	private static function createRenderer(stage:Stage, gl:openfl.display3D._internal.NativeStage3DGL):OpenGLRenderer
	{
		final renderer = new OpenGLRenderer(null);
		renderer.__stage = stage;
		renderer.gl = gl;
		#if openfl_flight_desktop_render_shaders
		renderer.__desktopShaders = new FlightDesktopOpenGLShaders(gl);
		#end
		return renderer;
	}

	#if cpp
	#if openfl_flight_desktop_cached_render_events
	private static function receiveCached(_context:cpp.RawPointer<cpp.Void>, id:Int, values:MatrixRecord):Bool
	{
		return current == null || current.dispatchCached(id, values);
	}
	#else
	private static function receive(_context:cpp.RawPointer<cpp.Void>, id:Int, values:MatrixRecord):Void
	{
		if (current != null) current.dispatch(id, values);
	}
	#end
	#end

	#if openfl_flight_desktop_cached_render_events
	private function dispatchCached(id:Int, values:MatrixRecord):Bool
	{
		dispatch(id, values);
		return failure == null;
	}
	#end

	private function dispatch(id:Int, values:MatrixRecord):Void
	{
		if (failure != null) return;
		var activeRenderer = renderer;
		try
		{
			final object = targets.get(id);
			if (object == null || object.stage != renderer.__stage) return;
			final matrix = readMatrix(values, 0);
			var scale = renderer.__stage.window.scale;
			var projection:Matrix = null;
			#if openfl_flight_desktop_cached_render_events
			final cache = Std.int(#if hl values.getF64(96) #else values[12] #end);
			if (cache != 0)
			{
				activeRenderer = cacheRenderers.get(cache);
				if (activeRenderer == null)
				{
					activeRenderer = createRenderer(renderer.__stage, renderer.gl);
					cacheRenderers.set(cache, activeRenderer);
				}
				projection = readMatrix(values, 6);
				scale = 1;
			}
			#end
			activeRenderer.__allowSmoothing = renderer.__allowSmoothing;
			#if openfl_flight_desktop_render_shaders
			activeRenderer.__desktopShaders.begin(scale, projection);
			activeRenderer.setShader(object.__worldShader);
			#end
			activeRenderer.__renderEvent(object, matrix);
		}
		catch (error:haxe.Exception)
		{
			// Unwind only after Flight restores the GL state and returns to Haxe.
			failure = error;
		}
		#if openfl_flight_desktop_render_shaders
		if (activeRenderer != null) activeRenderer.__desktopShaders.end();
		#end
	}

	private static function readMatrix(values:MatrixRecord, offset:Int):Matrix
	{
		#if hl
		final byte = offset * 8;
		return new Matrix(values.getF64(byte), values.getF64(byte + 8), values.getF64(byte + 16),
			values.getF64(byte + 24), values.getF64(byte + 32), values.getF64(byte + 40));
		#else
		return new Matrix(values[offset], values[offset + 1], values[offset + 2], values[offset + 3], values[offset + 4], values[offset + 5]);
		#end
	}
}

#if cpp
@:include("openfl_desktop_scene.h")
#end
private extern class DesktopRenderEventAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_render_event_create") #else @:native("openfl_desktop_render_event_create") #end
	static function create(id:Int):FlightNode;

	#if hl @:hlNative("flight", "openfl_desktop_render_event_install") #else @:native("openfl_desktop_render_event_install") #end
	static function install(state:SdlHostGlRenderState):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_render_event_draw") #else @:native("openfl_desktop_render_event_draw") #end
	static function draw(state:SdlHostGlRenderState, proxies:SdlHostGlScene2DRenderProxies, pass:SdlHostGlRenderPass, root:FlightNode,
		transform:flight.Matrix, #if hl callback:(Int, MatrixRecord)->Void #else callback:Callback, context:cpp.RawPointer<cpp.Void> #end):Void;

	#if openfl_flight_desktop_cached_render_events
	#if hl @:hlNative("flight", "openfl_desktop_render_event_draw_cached") #else @:native("openfl_desktop_render_event_draw_cached") #end
	static function drawCached(filters:DesktopRenderCacheHandle, state:SdlHostGlRenderState, proxies:SdlHostGlScene2DRenderProxies,
		pass:SdlHostGlRenderPass, root:FlightNode, transform:flight.Matrix,
		#if hl callback:(Int, MatrixRecord)->Bool #else callback:CachedCallback, context:cpp.RawPointer<cpp.Void> #end):Bool;
	#end
}
#end
