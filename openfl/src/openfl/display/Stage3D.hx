package openfl.display;

#if !flash
import haxe.Timer;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DProfile;
import openfl.display3D.Context3DRenderMode;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.VertexBuffer3D;
#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.errors.ArgumentError;
#end
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.geom.Matrix3D;
import openfl.Vector;
#if lime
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
	#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
	private var __requestedMode:Context3DRenderMode = AUTO;
	private var __requestedProfiles:Array<Context3DProfile>;
	#end
	@:noCompletion private var __height:Int;
	@:noCompletion private var __indexBuffer:IndexBuffer3D;
	@:noCompletion private var __projectionTransform:Matrix3D;
	@:noCompletion private var __renderTransform:Matrix3D;
	@:noCompletion private var __stage:Stage;
	@:noCompletion private var __vertexBuffer:VertexBuffer3D;
	@:noCompletion private var __width:Int;
	@:noCompletion private var __pixelRatio:Float = 0;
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
		#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
		if (__stage.window?.__desktopHost?.backend == FlightDesktopBackend.WINIT)
		{
			__requestWgpu(context3DRenderMode, [profile]);
			return;
		}
		#end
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
		#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
		if (__stage.window?.__desktopHost?.backend == FlightDesktopBackend.WINIT)
		{
			if (profiles == null || profiles.length == 0) throw new ArgumentError("Context3D requires at least one profile.");
			final candidates = [for (profile in profiles) switch (profile)
			{
				case BASELINE, BASELINE_CONSTRAINED, BASELINE_EXTENDED, STANDARD, STANDARD_CONSTRAINED, STANDARD_EXTENDED: profile;
				default: throw new ArgumentError("Invalid Context3D profile.");
			}];
			__requestWgpu(AUTO, candidates);
			return;
		}
		#end
		requestContext3D();
	}

	#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
	private function __requestWgpu(mode:Context3DRenderMode, profiles:Array<Context3DProfile>):Void
	{
		if (__contextRequested && !__contextLost)
		{
			if (mode != __requestedMode) throw new ArgumentError("A different Context3D render mode is already pending.");
			return;
		}
		__requestedMode = mode;
		__requestedProfiles = profiles;
		__contextRequested = true;
		if (!__contextLost) Timer.delay(__createContext, 1);
	}

	private function __createWgpuContext(window:Window):Void
	{
		if (__requestedMode != AUTO)
		{
			__dispatchError();
			return;
		}
		if (context3D != null)
		{
			if (__requestedProfiles.contains(context3D.profile)) __dispatchCreate();
			else __dispatchError();
			return;
		}
		final frame = window.__desktopHost.stage3DFrame();
		if (frame != null)
		{
			final next = new Context3D(__stage, null, this);
			if (next.__chooseProfile(__requestedProfiles, openfl.display3D._internal.Stage3DWgpuLayer.maxSize(frame)))
			{
				next.__attachWgpu(frame);
				context3D = next;
				__dispatchCreate();
				return;
			}
		}
		__dispatchError();
	}
	#end

	@:noCompletion private function __createContext():Void
	{
		if (__contextLost || !__contextRequested) return;
		#if openfl_flight_web
		var window = __stage.window;
		var frame = window == null ? null : window.__openWebStage3DFrame();
		if (frame != null && frame.context != null && !frame.context.isContextLost())
		{
			final next = new Context3D(__stage, null, this);
			next.__attachGL(frame.context, frame.context);
			next.__stageRenderState = frame.state;
			context3D = next;
			__dispatchCreate();
			return;
		}
		#elseif openfl_flight_native_host
		final window = __stage.window;
		#if openfl_flight_stage3d_wgpu_preview
		if (window?.__desktopHost?.backend == FlightDesktopBackend.WINIT)
		{
			__createWgpuContext(window);
			return;
		}
		#end
		// As stock: the GL of the window's Lime render context, when it is an OpenGL one
		final renderContext:RenderContext = window == null ? null : window.context;
		final isGL = renderContext != null && (renderContext.type == OPENGL || renderContext.type == OPENGLES || renderContext.type == WEBGL);
		var gl:openfl.display3D._internal.NativeStage3DGL = isGL ? cast renderContext.gl : null;
		// Lime's context holds the GL it had when the window made it; the window's own is current
		if (isGL && gl == null) gl = window.__openDesktopGl();
		if (gl != null)
		{
			final next = new Context3D(__stage, null, this);
			next.__attachGL(gl, gl);
			window.__desktopStage3DRender = window.__renderStage3D;
			context3D = next;
			__dispatchCreate();
			return;
		}
		#elseif lime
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
					final next = new Context3D(__stage, null, this);
					next.__attachGL(gl, gl2);
					if (window != null)
					{
						window.__createFlightRenderState();
						next.__stageRenderState = window.__flightRenderState;
					}
					context3D = next;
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
			#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
			if (__stage.window?.__desktopHost?.backend == FlightDesktopBackend.WINIT)
			{
				__requestedMode = AUTO;
				__requestedProfiles = [context3D.profile];
			}
			#end
			__contextRequested = true;
			context3D.__dispose(true);
		}
	}

	@:noCompletion private function __resize(width:Int, height:Int):Void
	{
		// OpenFL 9.5.3: a window scale change alone also refreshes the render transform
		var pixelRatio = __stage.window == null ? 1.0 : __stage.window.scale;
		if (width == __width && height == __height && pixelRatio == __pixelRatio) return;
		__pixelRatio = pixelRatio;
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
		// Stock's identity, appendTranslation and append(projection), in Float: Matrix3D's arithmetic goes through
		// Flight's Matrix4, which is Float32 in the browser (agents/flight-gaps.md, "Stage3D render transform"). The
		// projection is a scale and a translation, so the product's other terms are the projection's own.
		final projection = __projectionTransform.rawData;
		final tx = __x * pixelRatio;
		final ty = __y * pixelRatio;
		final raw = __renderTransform.rawData;
		for (index in 0...16) raw[index] = projection[index];
		raw[12] = projection[0] * tx + projection[4] * ty + projection[12];
		raw[13] = projection[1] * tx + projection[5] * ty + projection[13];
		raw[14] = projection[2] * tx + projection[6] * ty + projection[14];
		raw[15] = projection[3] * tx + projection[7] * ty + projection[15];
	}
}
#else
typedef Stage3D = flash.display.Stage3D;
#end
