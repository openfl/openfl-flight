package openfl.display;

#if !flash
import haxe.Timer;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DProfile;
import openfl.display3D.Context3DRenderMode;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.VertexBuffer3D;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.geom.Matrix3D;
import openfl.Vector;
#if (!lime_flight && lime)
import lime.graphics.RenderContext;
import lime.graphics.RenderContextType;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(openfl.display.Stage)
@:access(openfl.display3D.Context3D)
@:access(openfl.display.Window)
class Stage3D extends EventDispatcher
{
	@:noCompletion private static var __active:Bool;

	public var context3D(default, null):Context3D;
	public var visible:Bool;
	public var x(get, set):Float;
	public var y(get, set):Float;

	@:noCompletion private var __contextLost:Bool;
	@:noCompletion private var __contextRequested:Bool;
	@:noCompletion private var __height:Int;
	@:noCompletion private var __indexBuffer:IndexBuffer3D;
	@:noCompletion private var __projectionTransform:Matrix3D;
	@:noCompletion private var __renderTransform:Matrix3D;
	@:noCompletion private var __stage:Stage;
	@:noCompletion private var __vertexBuffer:VertexBuffer3D;
	@:noCompletion private var __width:Int;
	@:noCompletion private var __x:Float;
	@:noCompletion private var __y:Float;

	@:noCompletion private function new(stage:Stage)
	{
		super();
		__stage = stage;
		__projectionTransform = new Matrix3D();
		__renderTransform = new Matrix3D();
		__x = 0;
		__y = 0;
		visible = true;
		if (stage.stageWidth > 0 && stage.stageHeight > 0) __resize(stage.stageWidth, stage.stageHeight);
	}

	public function requestContext3D(context3DRenderMode:Context3DRenderMode = AUTO, profile:Context3DProfile = BASELINE):Void
	{
		if (__contextLost)
		{
			__contextRequested = true;
			return;
		}

		if (context3D != null)
		{
			__contextRequested = true;
			Timer.delay(__dispatchCreate, 1);
		}
		else if (!__contextRequested)
		{
			__contextRequested = true;
			Timer.delay(__createContext, 1);
		}
	}

	public function requestContext3DMatchingProfiles(profiles:Vector<Context3DProfile>):Void
	{
		requestContext3D();
	}

	@:noCompletion private function __createContext():Void
	{
		if (__contextLost || !__contextRequested) return;
		#if openfl_flight_web
		var window = __stage.window;
		var frame = window == null ? null : window.__openWebStage3DFrame();
		if (frame != null && frame.context != null && !frame.context.isContextLost())
		{
			context3D = new Context3D(__stage, null, this);
			context3D.__attachGL(frame.context, frame.context);
			context3D.__stageRenderState = frame.state;
			__dispatchCreate();
			return;
		}
		#elseif openfl_flight_native_host
		final window = __stage.window;
		final gl = window == null ? null : window.__openDesktopGl();
		if (gl != null)
		{
			context3D = new Context3D(__stage, null, this);
			context3D.__attachGL(gl, gl);
			window.__desktopStage3DRender = window.__renderStage3D;
			__dispatchCreate();
			return;
		}
		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		final frame = window?.__desktopHost?.stage3DFrame();
		if (frame != null)
		{
			context3D = new Context3D(__stage, null, this);
			context3D.__attachWgpu(frame);
			__dispatchCreate();
			return;
		}
		#end
		#elseif (!lime_flight && lime)
		if (__stage.window != null)
		{
			var renderContext:RenderContext = __stage.window.context;
			if (renderContext != null && (renderContext.type == OPENGL || renderContext.type == OPENGLES || renderContext.type == WEBGL))
			{
				var gl = renderContext.webgl;
				if (gl != null)
				{
					var window = Std.downcast(__stage.window, Window);
					var gl2 = renderContext.webgl2;
					#if !js
					if (gl2 == null && renderContext.type == OPENGL) gl2 = cast gl;
					#end
					context3D = new Context3D(__stage, null, this);
					context3D.__attachGL(gl, gl2);
					if (window != null)
					{
						window.__createFlightRenderState();
						context3D.__stageRenderState = window.__flightRenderState;
					}
					__dispatchCreate();
					return;
				}
			}
		}
		#end
		__dispatchError();
	}

	@:noCompletion private function __dispatchError():Void
	{
		__contextRequested = false;
		dispatchEvent(new ErrorEvent(ErrorEvent.ERROR, false, false, "Context3D not available"));
	}

	@:noCompletion private function __dispatchCreate():Void
	{
		if (__contextLost || !__contextRequested || context3D == null) return;
		__contextRequested = false;
		dispatchEvent(new Event(Event.CONTEXT3D_CREATE));
	}

	@:noCompletion private function __lostContext():Void
	{
		__contextLost = true;
		if (context3D != null)
		{
			__contextRequested = true;
			context3D.__dispose(true);
		}
	}

	@:noCompletion private function __resize(width:Int, height:Int):Void
	{
		if (width == __width && height == __height) return;
		__projectionTransform.copyRawDataFrom(new Vector<Float>([
			2.0 / (width > 0 ? width : 1), 0.0, 0.0, 0.0,
			0.0, -2.0 / (height > 0 ? height : 1), 0.0, 0.0,
			0.0, 0.0, -2.0 / 2000, 0.0,
			-1.0, 1.0, 0.0, 1.0
		]));
		__width = width;
		__height = height;
		__updateRenderTransform();
	}

	@:noCompletion private function __restoreContext():Void
	{
		__contextLost = false;
		if (__contextRequested) __createContext();
	}

	@:noCompletion private function get_x():Float return __x;
	@:noCompletion private function set_x(value:Float):Float
	{
		if (__x == value) return value;
		__x = value;
		__updateRenderTransform();
		return value;
	}
	@:noCompletion private function get_y():Float return __y;
	@:noCompletion private function set_y(value:Float):Float
	{
		if (__y == value) return value;
		__y = value;
		__updateRenderTransform();
		return value;
	}

	@:noCompletion private function __updateRenderTransform():Void
	{
		var pixelRatio = __stage.window == null ? 1.0 : __stage.window.scale;
		__renderTransform.identity();
		__renderTransform.appendTranslation(__x * pixelRatio, __y * pixelRatio, 0);
		__renderTransform.append(__projectionTransform);
	}
}
#else
typedef Stage3D = flash.display.Stage3D;
#end
