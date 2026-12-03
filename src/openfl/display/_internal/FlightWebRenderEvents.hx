package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Node;
import flight.esm.Scene2D;
import flight.esm.render.Contract as RenderContract;
import flight.esm.render_gl.Contract as GlState;
import flight.esm.scene2d_gl.Contract as Scene2DGl;
import flight.esm.scene2d_dom.Contract as Dom;
import openfl.display.CanvasRenderer;
import openfl.display.DOMRenderer;
import flight.esm.types.render_contract.Types.RenderProxy2D;
import js.lib.WeakMap;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.DisplayObjectRenderer;
import openfl.display.OpenGLRenderer;
import openfl.display.Stage;
import openfl.geom.Matrix;

/** Places custom OpenFL drawing in the Flight pass at the object's draw position. **/
@:access(openfl.display.DisplayObject)
@:access(openfl.display.DisplayObjectRenderer)
@:access(openfl.display.OpenGLRenderer)
@:access(openfl.display.CanvasRenderer)
@:access(openfl.display.DOMRenderer)
@:access(openfl.display._internal.FlightWebFrame)
@:noCompletion
class FlightWebRenderEvents
{
	private static inline var KIND = "openfl-render-event";
	private static final domRenderers = new WeakMap<DOMRenderer>();
	private static final owners = new WeakMap<DisplayObject>();

	public static function add(object:DisplayObject):DisplayNode
	{
		var marker = Scene2D.createNode2D(KIND);
		owners.set(marker, object);
		if (object is DisplayObjectContainer)
			Node.addNodeChildAt(cast object.__flightNode, cast marker, object.__graphics == null ? 0 : 1);
		else
			Node.addNodeChild(cast object.__flightNode, cast marker);
		return marker;
	}

	public static function remove(object:DisplayObject, marker:DisplayNode):Void
	{
		owners.delete(marker);
		Node.removeNodeChild(cast object.__flightNode, cast marker);
	}

	public static function clearDom(object:DisplayObject):Void
	{
		final renderer = domRenderers.get(object);
		if (renderer == null) return;
		domRenderers.delete(object);
		renderer.__renderEvent(object);
		renderer.__clearContainer(object);
	}

	public static function install(frame:FlightWebFrame, stage:Stage):Void
	{
		if (frame.alternate != null)
		{
			installAlternate(frame.alternate, stage);
			return;
		}
		var renderer:OpenGLRenderer = null;
		RenderContract.registerNodeRenderer(frame.state, KIND, {
			createData: RenderContract.noopRendererData,
			submit: (_, proxy) -> {
				var data:RenderProxy2D = cast proxy;
				var object = owners.get(data.source);
				if (object == null || object.stage != stage) return;
				if (renderer == null)
				{
					renderer = new OpenGLRenderer(null);
					renderer.__stage = stage;
					renderer.gl = frame.context;
					renderer.__webShaders = new FlightWebOpenGLShaders(frame.state);
				}
				renderer.__allowSmoothing = frame.state.allowSmoothing;
				renderer.__webShaders.begin(frame.context.drawingBufferWidth / stage.window.scale, frame.context.drawingBufferHeight / stage.window.scale);
				var t = data.transform2D;
				var matrix = new Matrix(t.a, t.b, t.c, t.d, t.tx, t.ty);
				Scene2DGl.flushGlQuadBatchWriter(frame.state);
				GlState.withGlRenderState(frame.state, () -> {
					renderer.__renderEvent(object, matrix);
					return null;
				});
			}
		});
	}
	private static function installAlternate(frame:FlightWebAlternateFrame, stage:Stage):Void
	{
		final canvas = frame.canvasState;
		final dom = frame.domState;
		final renderer:DisplayObjectRenderer = canvas != null ? new CanvasRenderer(null) : new DOMRenderer(dom.element);
		renderer.__stage = stage;
		RenderContract.registerNodeRenderer(canvas != null ? cast canvas : cast dom, KIND, {
			createData: RenderContract.noopRendererData,
			submit: (_, proxy) -> {
				final data:RenderProxy2D = cast proxy;
				final object = owners.get(data.source);
				if (object == null || object.stage != stage) return;
				final t = data.transform2D;
				final matrix = new Matrix(t.a, t.b, t.c, t.d, t.tx, t.ty);
				if (canvas != null)
				{
					final context = canvas.context;
					(cast renderer : CanvasRenderer).context = context;
					context.save();
					try renderer.__renderEvent(object, matrix) catch (error:Dynamic)
					{
						context.restore();
						throw error;
					}
					context.restore();
				}
				else
				{
					final domRenderer:DOMRenderer = cast renderer;
					final element = domRenderer.__beginRenderEvent(object, matrix);
					domRenderers.set(object, domRenderer);
					try domRenderer.__renderEvent(object, matrix) catch (error:Dynamic)
					{
						domRenderer.__endRenderEvent();
						throw error;
					}
					domRenderer.__endRenderEvent();
					Dom.setDomRendererElement(dom, element);
				}
			}
		});
	}

}
#end
