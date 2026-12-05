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
			root:FlightNode, transform:flight.Matrix, stage:Stage, targets:IntMap<DisplayObject>):Void
	{
		if (renderer == null || renderer.__stage != stage)
		{
			renderer = new OpenGLRenderer(null);
			renderer.__stage = stage;
			renderer.gl = stage.window.__openDesktopGl();
			#if openfl_flight_desktop_render_shaders
			renderer.__desktopShaders = new FlightDesktopOpenGLShaders(renderer.gl);
			#end
		}
		renderer.__allowSmoothing = stage.quality != StageQuality.LOW;
		this.targets = targets;
		failure = null;
		#if hl
		DesktopRenderEventAbi.draw(state, proxies, pass, root, transform, dispatch);
		#else
		final previous = current;
		current = this;
		DesktopRenderEventAbi.draw(state, proxies, pass, root, transform, cpp.Callable.fromStaticFunction(receive), null);
		current = previous;
		#end
		this.targets = null;
		final error = failure;
		failure = null;
		if (error != null) throw error;
	}

	#if cpp
	private static function receive(_context:cpp.RawPointer<cpp.Void>, id:Int, values:MatrixRecord):Void
	{
		if (current != null) current.dispatch(id, values);
	}
	#end

	private function dispatch(id:Int, values:MatrixRecord):Void
	{
		if (failure != null) return;
		try
		{
			final object = targets.get(id);
			if (object == null || object.stage != renderer.__stage) return;
			#if hl
			final matrix = new Matrix(values.getF64(0), values.getF64(8), values.getF64(16),
				values.getF64(24), values.getF64(32), values.getF64(40));
			#else
			final matrix = new Matrix(values[0], values[1], values[2], values[3], values[4], values[5]);
			#end
			#if openfl_flight_desktop_render_shaders
			renderer.__desktopShaders.begin(renderer.__stage.window.scale);
			renderer.setShader(object.__worldShader);
			#end
			renderer.__renderEvent(object, matrix);
		}
		catch (error:haxe.Exception)
		{
			// Unwind only after Flight restores the GL state and returns to Haxe.
			failure = error;
		}
		#if openfl_flight_desktop_render_shaders
		renderer.__desktopShaders.end();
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
}
#end
