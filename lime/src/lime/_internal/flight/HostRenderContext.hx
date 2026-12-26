package lime._internal.flight;

import lime.graphics.RenderContextAttributes;
import lime.graphics.RenderContextType;

class HostRenderContext
{
	@:allow(lime.graphics.RenderContext)
	private var limeView:Dynamic;
	public var type(default, null):RenderContextType;
	public var attributes(default, null):RenderContextAttributes;
	public var version(get, null):String;
	#if openfl_flight_native_host
	public var cairo(default, null):CairoImageContext;
	public var gl(get, never):NativeGLCommands;
	private final selectNativeGL:Void->Bool;
	private var commands:NativeGLCommands;
	private var nativeGLVersion:String;
	private var nativeGLClosed = false;
	#end
	#if js
	public var webgl(default, null):js.html.webgl.WebGL2RenderingContext;
	public var canvas2D(default, null):js.html.CanvasRenderingContext2D;
	public var dom(default, null):js.html.Element;
	public var webgl2(default, null):js.html.webgl.WebGL2RenderingContext;
	#end

	public function new(type:RenderContextType, ?attributes:RenderContextAttributes #if js, ?webgl:js.html.webgl.WebGL2RenderingContext,
			?canvas2D:js.html.CanvasRenderingContext2D, ?dom:js.html.Element #end
			#if openfl_flight_native_host, ?selectNativeGL:Void->Bool #end)
	{
		this.type = type;
		this.attributes = attributes == null ? {} : attributes;
		#if js
		this.webgl = webgl;
		this.canvas2D = canvas2D;
		this.dom = dom;
		if (webgl != null && Reflect.isFunction(Reflect.field(webgl, "texStorage2D"))) this.webgl2 = webgl;
		#end
		#if openfl_flight_native_host
		this.selectNativeGL = selectNativeGL;
		#end
	}

	@:allow(openfl.display.Window)
	private function publicView():WindowRenderContext
	{
		if (limeView != null) return new WindowRenderContext(limeView);
		return new WindowRenderContext(this);
	}

	#if openfl_flight_native_host
	private function get_gl():NativeGLCommands
	{
		if (nativeGLClosed || selectNativeGL == null || !selectNativeGL()) return null;
		if (commands == null) commands = new NativeGLCommands(selectNativeGL);
		return commands;
	}

	@:noCompletion public function closeNativeGL():Void
	{
		nativeGLClosed = true;
		if (commands != null) commands.close();
	}
	#end

	private function get_version():String
	{
		#if js
		if (webgl2 != null) return "2";
		if (webgl != null) return "1";
		#elseif openfl_flight_native_host
		if (nativeGLVersion != null) return nativeGLVersion;
		final gl = this.gl;
		if (gl != null)
		{
			final reported:String = gl.getParameter(gl.VERSION);
			final match = ~/^(?:OpenGL ES(?:-CM)? )?(\d+\.\d+)/;
			if (match.match(reported)) return nativeGLVersion = match.matched(1);
		}
		#end
		return "";
	}
}

/** Exposes a window's render context without changing the identity of its host or Lime view. **/
abstract WindowRenderContext(Dynamic) to Dynamic
{
	public var attributes(get, never):RenderContextAttributes;
	public var type(get, never):RenderContextType;
	public var version(get, never):String;
	@:allow(lime._internal.flight.HostRenderContext)
	private inline function new(view:Dynamic) this = view;

	private inline function get_attributes():RenderContextAttributes return this.attributes;
	private inline function get_type():RenderContextType return this.type;
	private inline function get_version():String
	{
		final host = Std.downcast(this, HostRenderContext);
		return host == null ? this.version : host.version;
	}

	@:op(A.B) private inline function field(name:String):Dynamic return Reflect.getProperty(this, name);
}
